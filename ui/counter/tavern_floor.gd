extends Control
## A scalable, clickable floor. Visual state is supplied by the controller.
signal table_selected(slot: int)
var tables: Array = []
var assign_slot := -1
var selected_slot := 1
var attention_slot := -1
var portraits: Dictionary = {}
var font: Font = ThemeDB.fallback_font
const GOLD := Color("ddb36b")
const MUTED := Color("b3a18a")

func _ready() -> void:
	custom_minimum_size = Vector2(540, 418)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	resized.connect(queue_redraw)

func center_for(slot: int) -> Vector2:
	return Vector2(size.x * (0.19 + ((slot - 1) % 3) * 0.31), size.y * (0.30 + int((slot - 1) / 3) * 0.49))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for slot in range(1, 7):
			if Rect2(center_for(slot) - Vector2(82, 67), Vector2(164, 134)).has_point(event.position):
				table_selected.emit(slot)
				accept_event()

func word(at: Vector2, text: String, color: Color = MUTED, font_size: int = 14) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("211c1b"))
	for y in range(0, int(size.y), 24):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("322724"), 1)
		for x in range((y % 48) * 4, int(size.x), 160):
			draw_line(Vector2(x, y), Vector2(x, y + 24), Color("161515"), 1)
	# Tall windows and lamplight establish the room without hiding gameplay.
	for x in [size.x * 0.25, size.x * 0.75]:
		draw_style_box(_box(Color("39322b")), Rect2(x - 48, 5, 96, 40))
		draw_rect(Rect2(x - 39, 10, 78, 28), Color("253941"))
		draw_line(Vector2(x, 10), Vector2(x, 38), GOLD.darkened(0.55), 3)
		draw_circle(Vector2(x, 49), 5, GOLD)
	word(Vector2(14, 25), "THE FLOOR", GOLD, 13)
	draw_rect(Rect2(0,bar().y-46,14,54),Color("a47b4a"))
	draw_rect(Rect2(size.x-23,bar().y-54,23,66),Color("865539"))
	word(bar()+Vector2(-6,25),"BAR",GOLD,12)
	draw_people(false)
	for slot in range(1, 7):
		var c := center_for(slot)
		var table: Dictionary = {}
		for t in tables:
			if t["id"] == slot:
				table = t
		var active := not table.is_empty()
		for seat in range(6):
			draw_circle(seat_at(c,seat)+Vector2(0,6),7, Color("594134"))
		var rect := Rect2(c - Vector2(60, 34), Vector2(120, 68))
		draw_style_box(_box(Color("674936") if active else Color("3a302a")), rect)
		if slot == selected_slot or slot == attention_slot:
			var outline := _box(Color.TRANSPARENT)
			outline.border_color = Color("e99764") if slot == attention_slot else GOLD
			outline.set_border_width_all(2)
			draw_style_box(outline, rect.grow(4))
		word(c + Vector2(-49, -12), "%02d" % slot, GOLD, 17)
		if active:
			var server: String = table.get("active_wench", "")
			if portraits.has(server):
				draw_texture_rect(portraits[server], Rect2(c + Vector2(17, -27), Vector2(36, 48)), false)
			word(c + Vector2(-49, 8), "%d guests" % table.group_size, Color("eee0c9"), 13)
			word(c + Vector2(-49, 25), "%+d mood" % table["satisfaction"], Color("90b8a0") if table["satisfaction"] >= 0 else Color("ef997e"), 12)
			var level := clampf(float(table["rowdiness"]) / 15.0, 0, 1)
			draw_rect(Rect2(c + Vector2(-49, 32), Vector2(98, 4)), Color("121719"))
			draw_rect(Rect2(c + Vector2(-49, 32), Vector2(98 * level, 4)), Color("dc8766") if level >= 0.66 else Color("91a99a"))
		else:
			word(c + Vector2(-26, 12), "EMPTY", MUTED, 12)

	draw_people(true)
	draw_staff()
	if assign_slot > 0:
		var c := center_for(assign_slot)
		var pulse := sin(elapsed * 5.0)
		var border := _box(Color.TRANSPARENT)
		border.border_color = Color("ffda74")
		border.set_border_width_all(3)
		draw_style_box(border, Rect2(c-Vector2(68,42),Vector2(136,84)).grow(2*pulse))
		draw_style_box(_box(Color("ffda74")),Rect2(c-Vector2(65,15),Vector2(130,30)))
		word(c+Vector2(-54,5),"NEW  ·  TABLE %02d" % assign_slot,Color("392015"),13)

func departures_pending() -> bool:
	if fast: return false
	for group in visitors.values():
		if group.exit >= 0 and elapsed - group.exit < 1.0 + (group.count - 1)*.08:
			return true
	return false

func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(14)
	return box

const Folk = preload("res://ui/counter/folk.gd")
signal arrived
var actors := {}
var visitors := {}
var elapsed := 0.0
var fast := false
var courier := ""
var destination := 0
var trip := ""
var travel := 0.0
var duration := 0.0
var waypoint := Vector2.ZERO
var waiting := ""

func reset_people() -> void:
	actors.clear()
	visitors.clear()
	trip = ""
	waiting = ""
	courier = ""

func sync_people(roster: Array) -> void:
	for i in roster.size():
		var w: Dictionary = roster[i]
		var id: String = w.name
		if not actors.has(id):
			actors[id] = {"look": Folk.look(i,true), "index": i}
		actors[id].slots = w.assigned_tables.duplicate()
		actors[id].rest = w.current_state == "exhausted"
	var present := {}
	for t in tables:
		var id: int = t.visit_id
		present[id] = true
		if not visitors.has(id):
			visitors[id] = {"slot": t.id, "count": t.group_size, "start": elapsed, "exit": -1.0}
	for id in visitors:
		if not present.has(id) and visitors[id].exit < 0:
			visitors[id].exit = elapsed

func post(slot: int) -> Vector2:
	return Vector2(center_for(slot).x, size.y * (.565 if slot <= 3 else .636))

func bar() -> Vector2:
	return Vector2(size.x - 37, size.y * .565)

func home(a: Dictionary) -> Vector2:
	if a.slots.is_empty() or a.rest:
		return Vector2(size.x * (.41 + .09 * a.index), 57)
	return post(a.slots[0])

func walk(server: String, slot: int, kind: String) -> void:
	courier = server
	destination = slot
	trip = kind
	waiting = ""
	travel = 0
	waypoint = actors[server].get("pos", home(actors[server])) if kind == "collect" else bar()
	duration = .08 if fast else .68 + absf(bar().x - post(slot).x) / 950.0

func finish_walk() -> void:
	if trip.is_empty(): return
	waiting = courier if trip in ["collect","neighbor"] else ""
	actors[courier].pos = bar() if trip in ["collect","neighbor"] else post(destination)
	trip = ""
	arrived.emit()

func _process(delta: float) -> void:
	elapsed += delta
	if trip != "":
		travel += delta
		if travel >= duration: finish_walk()
	for id in visitors.keys():
		if visitors[id].exit >= 0 and elapsed - visitors[id].exit > 1.55:
			visitors.erase(id)
	for id in actors:
		var a: Dictionary = actors[id]
		var pos: Vector2 = a.get("pos", home(a))
		var target := home(a)
		if id == waiting: target = bar()
		# Use the gaps between columns when crossing from the staff bench.
		if (pos.y < size.y*.50 and target.y > size.y*.50) or (target.y < 75 and pos.y > 75):
			var gap := size.x * (.345 if a.index == 0 else .655)
			if absf(pos.x-gap) > 1:
				target = Vector2(gap, pos.y)
			else:
				target = Vector2(gap,target.y)
		if id == courier and trip != "":
			var u := clampf(travel / duration, 0, 1)
			var desk := post(destination)
			var lane := Vector2(desk.x, bar().y)
			if trip == "neighbor":
				target = bar().lerp(Vector2(12,bar().y), 1.0-absf(2*u-1))
			elif trip == "collect":
				target = waypoint.lerp(desk, u / .35) if u < .35 else desk.lerp(lane, (u-.35)/.1) if u < .45 else lane.lerp(bar(), (u-.45)/.55)
			else:
				target = bar().lerp(lane,u/.82) if u < .82 else lane.lerp(desk,(u-.82)/.18)
		else:
			target = pos.move_toward(target, delta * 390)
		a.moving = pos.distance_to(target) > .1
		if absf(target.x-pos.x) > .1: a.face = signi(roundi((target.x-pos.x)*100))
		a.pos = target
	queue_redraw()

func seat_at(c: Vector2, seat: int) -> Vector2:
	return c + Vector2([-44,0,44,-44,0,44][seat], -39 if seat < 3 else 52)

func draw_people(front: bool) -> void:
	for id in visitors:
		var group: Dictionary = visitors[id]
		for seat in group.count:
			if (seat >= 3) != front: continue
			var c := center_for(group.slot)
			var chair := seat_at(c,seat)
			var departing: bool = group.exit >= 0
			var age: float = elapsed - (group.exit if departing else group.start) - seat * .08
			var t := clampf(age,0,1)
			if fast: t = 1
			if departing: t = 1-t
			if t <= 0: continue
			var corner := Vector2(22, chair.y)
			var pos := Vector2(22,bar().y).lerp(corner,t/.27) if t < .27 else corner.lerp(chair,(t-.27)/.73)
			var seed_index: int = id*7 + seat*5
			Folk.paint(self,pos,Folk.look(seed_index,false),elapsed+seed_index,t<1,-1 if departing or (t==1 and seat%3==2) else 1,"")

func draw_staff() -> void:
	for id in actors:
		var a: Dictionary = actors[id]
		var p: Vector2 = a.get("pos",home(a))
		var cargo := "ticket" if id == waiting else ""
		if id == courier and trip != "":
			if trip == "collect" and travel >= duration*.35: cargo = "ticket"
			if trip == "deliver": cargo = "tray"
			if trip in ["refund","neighbor"]: cargo = "refund"
		Folk.paint(self,p,a.look,elapsed+a.index,a.get("moving",false),a.get("face",1),cargo)
		word(p + Vector2(-16, -48), "Zzz" if a.rest else id, a.look.coat.lightened(.45), 12)
