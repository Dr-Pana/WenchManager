extends Control
## Counter-first presentation: the simulation owns all transactions and time.
const PORTRAITS := {
	"Lysa": preload("res://portraits/lysa_icon.png"),
	"Brakka": preload("res://portraits/brakka_icon.png"),
	"Mimi": preload("res://portraits/mimi_icon.png"),
}
const PRODUCTS := ["cheap ale", "cheap wine", "strong ale", "mead", "good wine"]
const SHORT_NAMES := ["Cheap ale", "Cheap wine", "Strong ale", "Mead", "Good wine"]
const INK := Color("f0e3cb")
const GOLD := Color("ddb36b")
const MUTED := Color("adaba2")
var effects := preload("res://ui/counter/coin_effects.gd").new()
var settings := preload("res://ui/counter/preferences.gd").new()
var drawer: HBoxContainer
var undo: Button
var sim := Simulation.new()
var floor_view: Control
var staff_title: Label
var clock: Label
var wallet: Label
var progress: ProgressBar
var staff_cards: Dictionary = {}
var shelf_buttons: Array[Button] = []
var neighbor: AcceptDialog
var errand := ""
var reaction := ""
var coin_buttons: Array[Button] = []
var incoming: VBoxContainer
var payment_row: HFlowContainer
var pickup_status: Label
var uncollected: Array[int] = []
var ticket: Label
var host_portrait: TextureRect
var host_name: Label
var tray_art: Control
var tray_label: Label
var change_label: Label
var feedback: Label
var table_detail: Label
var prompt: Label
var latest: RichTextLabel
var guide: AcceptDialog
var logbook: AcceptDialog
var scroll: ScrollContainer
var history: RichTextLabel
var summary: Label
var next_button: Button
var serve_button: Button
var clear_button: Button
var skip_button: Button
var order_controls: VBoxContainer
var decision_title: Label
var choices: VBoxContainer
var timer: Timer
var tray: Dictionary = {}
var change_coins: Array[int] = []
var order_id := ""
var selected_slot := 1
var history_lines: Array[String] = []
var latest_text := ""
var restart_dialog: ConfirmationDialog

func _ready() -> void:
	_build_theme()
	_build_ui()
	add_child(effects)
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.5
	timer.timeout.connect(_step)
	add_child(timer)
	add_child(settings)
	settings.configure(self, floor_view, effects)
	settings.visibility_changed.connect(func(): _pause_books(settings.visible))
	sim.counter_service_enabled = true
	_start_night()

func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", INK)
	theme.set_color("default_color", "RichTextLabel", MUTED)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var color := Color("293438")
		if state == "hover": color = Color("40504e")
		if state == "pressed": color = Color("566052")
		if state == "disabled": color = Color("242829")
		var style := box(color, 10)
		style.set_content_margin_all(8)
		if state == "focus":
			style.bg_color = Color.TRANSPARENT
			style.border_color = GOLD
			style.set_border_width_all(2)
		theme.set_stylebox(state, "Button", style)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", Color("757b78"))
	var bar_background := box(Color("121a1e"), 4)
	bar_background.set_content_margin_all(0)
	var bar_fill := box(Color("91af9e"), 4)
	bar_fill.set_content_margin_all(0)
	theme.set_stylebox("background", "ProgressBar", bar_background)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)

func box(color: Color, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(8)
	return style

func label(parent: Node, text: String, font_size: int = 16, color: Color = INK) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node

func button(parent: Node, text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.pressed.connect(action)
	parent.add_child(node)
	return node

func panel(parent: Node, color: Color = Color("202a2e")) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", box(color))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 4)
	frame.add_child(contents)
	return contents

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("111b20")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 10)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	var branding := VBoxContainer.new()
	branding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(branding)
	label(branding, "Behind the bar", 26, GOLD)
	button(header, "Settings", func(): settings.popup_centered())
	button(header, "Field guide  ·  F1", _show_guide)
	header.add_theme_constant_override("separation", 18)
	clock = label(header, "17:00", 24, GOLD)
	wallet = label(header, "   SALES  0", 22)
	progress = ProgressBar.new()
	progress.custom_minimum_size.y = 5
	progress.show_percentage = false
	progress.max_value = 8
	root.add_child(progress)
	# Scroll the main body while keeping the clock and primary controls reachable.
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.3
	left.add_theme_constant_override("separation", 5)
	body.add_child(left)
	var room := panel(left, Color("332925"))
	floor_view = preload("res://ui/counter/tavern_floor.gd").new()
	floor_view.portraits = PORTRAITS
	floor_view.table_selected.connect(_select_table)
	room.add_child(floor_view)
	floor_view.arrived.connect(_arrived)
	table_detail = label(room, "", 15)
	table_detail.mouse_filter = Control.MOUSE_FILTER_PASS
	table_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	staff_title = label(left, "YOUR STAFF   /   Select a portrait to assign", 13, GOLD)
	var roster := HBoxContainer.new()
	roster.add_theme_constant_override("separation", 10)
	left.add_child(roster)
	for staff_name in PORTRAITS:
		var card := panel(roster)
		var portrait_button := button(card, staff_name, _assign.bind(staff_name))
		portrait_button.icon = PORTRAITS[staff_name]
		portrait_button.expand_icon = true
		portrait_button.add_theme_constant_override("icon_max_width", 50)
		portrait_button.custom_minimum_size.y = 58
		var stamina := ProgressBar.new()
		stamina.custom_minimum_size.y = 10
		stamina.show_percentage = false
		card.add_child(stamina)
		var detail := label(card, "", 13, MUTED)
		var drink := button(card, "House ale", _give_drink.bind(staff_name))
		drink.add_theme_font_size_override("font_size", 14)
		staff_cards[staff_name] = {"drink": drink, "button": portrait_button, "bar": stamina, "detail": detail}
	var events := panel(left)
	var event_row := HBoxContainer.new()
	events.add_child(event_row)
	latest = RichTextLabel.new()
	latest.bbcode_enabled = true
	latest.custom_minimum_size.y = 48
	latest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_row.add_child(latest)
	button(event_row, "History", _toggle_history)
	logbook = _book("Earlier events")
	history = RichTextLabel.new()
	history.bbcode_enabled = true
	history.custom_minimum_size = Vector2(680,420)
	logbook.add_child(history)
	_build_guide()
	var counter := panel(body, Color("2b3030"))
	counter.get_parent().custom_minimum_size.x = 490
	label(counter, "THE COUNTER", 13, GOLD)
	var arrival := HBoxContainer.new()
	counter.add_child(arrival)
	host_portrait = TextureRect.new()
	host_portrait.custom_minimum_size = Vector2(56, 60)
	host_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	host_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrival.add_child(host_portrait)
	host_name = label(arrival, "The counter is quiet", 22)
	var paper := panel(counter, Color("ddd0b4"))
	ticket = label(paper, "", 16, Color("342e27"))
	ticket.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	incoming = panel(counter, Color("193839"))
	pickup_status = label(incoming, "", 16, GOLD)
	payment_row = HFlowContainer.new()
	payment_row.add_theme_constant_override("h_separation", 7)
	incoming.add_child(payment_row)
	button(incoming, "Collect all   ·   Space", _take_all)
	order_controls = VBoxContainer.new()
	order_controls.add_theme_constant_override("separation", 3)
	counter.add_child(order_controls)
	label(order_controls, "1  ·  FILL THE TRAY", 13, GOLD)
	var shelves := HBoxContainer.new()
	shelves.add_theme_constant_override("separation", 6)
	order_controls.add_child(shelves)
	for i in PRODUCTS.size():
		var shelf := button(shelves, "", _add_product.bind(PRODUCTS[i]))
		shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shelf.add_theme_font_size_override("font_size", 12)
		shelf.custom_minimum_size = Vector2(75, 104)
		shelf.icon = load("res://art/%s.svg" % PRODUCTS[i].replace(" ", "_"))
		shelf.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shelf.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		shelf.expand_icon = true
		shelf.add_theme_constant_override("icon_max_width", 28)
		shelf.tooltip_text = "%s · %d gold each · keyboard %d" % [PRODUCTS[i].capitalize(), GameConfig.LIQUOR_PRICES[PRODUCTS[i]], i + 1]
		shelf_buttons.append(shelf)
	tray_art = preload("res://ui/counter/service_tray.gd").new()
	tray_art.item_removed.connect(_remove_product)
	order_controls.add_child(tray_art)
	tray_label = label(order_controls, "Empty tray", 14)
	tray_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label(order_controls, "2  ·  COUNT OUT CHANGE FROM THE DRAWER ABOVE", 13, GOLD)
	drawer = HBoxContainer.new()
	counter.add_child(drawer)
	counter.move_child(drawer, incoming.get_parent().get_index())
	for denomination in [1, 2, 5]:
		var coin := preload("res://ui/counter/coin_stack.gd").new()
		coin.value = denomination
		drawer.add_child(coin)
		coin.pressed.connect(_add_coin.bind(denomination))
		coin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coin.custom_minimum_size = Vector2(93, 84)
		coin.add_theme_color_override("font_color", GOLD)
		coin_buttons.append(coin)
	undo = button(drawer, "Undo coin", _undo_coin)
	change_label = label(order_controls, "Change tray: 0", 16)
	feedback = label(order_controls, "", 14, Color("e6b778"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	order_controls.add_child(actions)
	serve_button = button(actions, "Serve & settle  ↵", _serve)
	serve_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_button = button(actions, "Clear tray", _clear_tray)
	skip_button = button(actions, "Cannot serve · return payment", _skip)
	skip_button.tooltip_text = "No sale; no stock used. The table receives the normal shortage penalty."
	decision_title = label(counter, "TABLE DECISIONS", 13, GOLD)
	choices = VBoxContainer.new()
	counter.add_child(choices)
	summary = label(counter, "", 17)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	root.add_child(footer)
	prompt = label(footer, "", 16)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var speed := CheckButton.new()
	speed.text = "Fast walks"
	speed.toggled.connect(func(enabled):
		floor_view.fast = enabled
		if enabled: floor_view.finish_walk())
	footer.add_child(speed)
	serve_button.reparent(footer)
	serve_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	next_button = button(footer, "Open the doors  →", _next_hour)
	button(footer, "New night", _request_restart)
	restart_dialog = ConfirmationDialog.new()
	restart_dialog.dialog_text = "Start a new night? This night's progress will be cleared."
	restart_dialog.confirmed.connect(_start_night)
	add_child(restart_dialog)
	neighbor = AcceptDialog.new()
	neighbor.title = "Small change needed"
	neighbor.confirmed.connect(_send_next_door)
	neighbor.canceled.connect(_send_next_door)
	add_child(neighbor)

func _send_next_door() -> void:
	if sim.pending_order.is_empty() or floor_view.trip != "" or sim.can_make_change(): return
	errand = order_id
	change_coins.clear()
	floor_view.walk(sim.pending_order.server, sim.pending_order.slot, "neighbor")
	_refresh()

func _start_night() -> void:
	errand = ""
	neighbor.hide()
	reaction = ""
	timer.stop()
	floor_view.reset_people()
	effects.reset()
	history_lines.clear()
	history.clear()
	latest_text = ""
	tray.clear()
	change_coins.clear()
	order_id = ""
	selected_slot = 1
	feedback.text = ""
	_apply(sim.start_new_night())

func _request_restart() -> void:
	if sim.hour == 0 and sim.phase == Simulation.Phase.BETWEEN_HOURS or sim.phase == Simulation.Phase.CLOSED:
		_start_night()
	else:
		restart_dialog.popup_centered()

func _apply(result: Dictionary) -> void:
	timer.stop()
	for line in result.get("log_lines", []):
		_record(str(line))
	for update in result.get("phrasebook_updates", []):
		_record(str(update["text"]))
	if sim.phase == Simulation.Phase.AWAITING_ASSIGNMENT:
		selected_slot = sim.pending_table_assignments[0]["id"]
	if not sim.pending_order.is_empty() and order_id != sim.pending_order["id"]:
		order_id = sim.pending_order["id"]
		uncollected.clear()
		for value in [5,2,1]:
			for i in sim.pending_order.payment[value]: uncollected.append(value)
		_build_payment()
		floor_view.tables = sim.tables
		floor_view.sync_people(sim.wenches, sim.visit_history)
		floor_view.walk(sim.pending_order.server, sim.pending_order.slot, "collect")
		selected_slot = sim.pending_order["slot"]
		tray.clear()
		change_coins.clear()
		feedback.text = "Click stock to prepare the order, then count out change."
	if sim.phase != Simulation.Phase.AWAITING_ORDER:
		uncollected.clear()
		order_id = ""
		tray.clear()
		change_coins.clear()
	_refresh()
	if floor_view.trip == "" and sim.phase in [Simulation.Phase.ADMITTING, Simulation.Phase.PROCESSING]:
		timer.start()

func _arrived() -> void:
	if errand != "":
		if sim.exchange_next_door(errand):
			feedback.text = "%s is back · −1 stamina at hour end." % sim.pending_order.server
		errand = ""
	_refresh()
	if uncollected.is_empty() and sim.phase == Simulation.Phase.AWAITING_ORDER and not sim.can_make_change():
		neighbor.dialog_text = "No exact change. %s will spend 1 extra stamina at hour end." % sim.pending_order.server
		var affected := PackedStringArray()
		for other in sim.waiting_tables():
			affected.append(other.label)
		if not affected.is_empty():
			neighbor.dialog_text += "\n+1 rowdiness: " + ", ".join(affected)
		neighbor.ok_button_text = "Send %s next door" % sim.pending_order.server
		neighbor.popup_centered()
	if sim.phase == Simulation.Phase.PROCESSING: timer.start()

func _build_payment() -> void:
	for old in payment_row.get_children():
		payment_row.remove_child(old)
		old.queue_free()
	for value in uncollected:
		var piece := Button.new()
		piece.custom_minimum_size = Vector2(49,49)
		piece.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		piece.text = str(value)
		piece.tooltip_text = "Take " + preload("res://ui/counter/coin_stack.gd").NAMES[value]
		piece.add_theme_font_size_override("font_size",20)
		var metal: Color = preload("res://ui/counter/coin_stack.gd").METAL[value]
		for state in ["normal","hover","pressed","disabled"]:
			var style := box(metal.lightened(.20) if state == "hover" else metal,25)
			style.set_content_margin_all(0)
			style.set_border_width_all(3)
			style.border_color = metal.darkened(.32)
			piece.add_theme_stylebox_override(state,style)
			piece.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",Color("38251b"))
		payment_row.add_child(piece)
		piece.pressed.connect(_pickup.bind(piece,value,order_id))

func _pickup(piece: Button, value: int, id: String) -> void:
	if id != order_id or not incoming.visible or piece.disabled or not uncollected.has(value): return
	_collect_effect(piece,value,0)
	piece.disabled = true
	piece.modulate.a = .17
	uncollected.erase(value)
	if uncollected.is_empty(): _arrived()
	else: _refresh()

func _take_all() -> void:
	if not incoming.visible or uncollected.is_empty(): return
	var batch := 0
	for piece in payment_row.get_children():
		if not piece.disabled:
			_collect_effect(piece, int(piece.text), batch)
			batch += 1
	uncollected.clear()
	_arrived()

func _stack(value: int) -> Button:
	return coin_buttons[[1,2,5].find(value)]

func _collect_effect(piece: Button, value: int, batch: int) -> void:
	effects.transfer(value, piece.get_global_rect().get_center(), _stack(value), -1, batch)

func _record(text: String) -> void:
	if text.is_empty(): return
	if not latest_text.is_empty(): history_lines.append(latest_text)
	while history_lines.size() > 160: history_lines.pop_front()
	latest_text = text
	latest.text = text
	history.text = "\n".join(history_lines)

func _step() -> void:
	if sim.phase == Simulation.Phase.ADMITTING:
		if floor_view.departures_pending():
			timer.start(.10)
			return
		timer.wait_time = .5
		_apply(sim.process_next_client_entry())
	elif sim.phase == Simulation.Phase.PROCESSING:
		_apply(sim.process_next_table())

func _next_hour() -> void:
	_apply(sim.advance_hour())

func _select_table(slot: int) -> void:
	if sim.has_pending_table_assignment(): return
	selected_slot = slot
	_refresh()

func _give_drink(staff_name: String) -> void:
	var result := sim.give_house_drink(staff_name, sim.night_serial)
	if result.log_lines.is_empty(): return
	_apply(result)
	var bar: ProgressBar = staff_cards[staff_name].bar
	bar.modulate = Color(1.6, 2.0, 1.3)
	bar.create_tween().tween_property(bar, "modulate", Color.WHITE, .55)

func _assign(staff_name: String) -> void:
	if sim.has_pending_table_assignment():
		_apply(sim.assign_wench_to_pending_table(staff_name, sim.pending_table_assignments[0]["visit_id"], sim.night_serial))
	elif sim.phase == Simulation.Phase.BETWEEN_HOURS:
		for table in sim.tables:
			if table["id"] == selected_slot:
				_apply(sim.reassign_table(table["visit_id"], staff_name))
				return

func _add_product(product: String) -> void:
	if sim.phase != Simulation.Phase.AWAITING_ORDER or floor_view.trip != "" or not uncollected.is_empty(): return
	var available: int = sim.stock.get(sim._liquor_key_from_preference(product), 0)
	if tray.get(product, 0) < available and _tray_count() < 24:
		tray[product] = tray.get(product, 0) + 1
	_refresh_tray()

func _remove_product(product: String) -> void:
	if sim.phase == Simulation.Phase.AWAITING_ORDER and tray.get(product, 0) > 0:
		tray[product] -= 1
		_refresh_tray()

func _tray_count() -> int:
	var total := 0
	for quantity in tray.values(): total += int(quantity)
	return total

func _add_coin(value: int) -> void:
	if sim.phase != Simulation.Phase.AWAITING_ORDER or floor_view.trip != "" or not uncollected.is_empty(): return
	if _remaining(value) > 0 and _change_total() + value <= sim.pending_order["tender"]:
		effects.transfer(value, _stack(value).stack_center(), tray_art, change_coins.size())
		change_coins.append(value)
	_refresh_tray()

func _remaining(value: int) -> int:
	return sim.till[value] + sim.pending_order.get("payment", {}).get(value, 0) - change_coins.count(value) - uncollected.count(value)

func _change_total() -> int:
	var total := 0
	for value in change_coins: total += value
	return total

func _undo_coin() -> void:
	if not change_coins.is_empty(): _return_coin(0)
	_refresh_tray()

func _return_coin(batch: int) -> void:
	var start: Vector2 = tray_art.coin_center(change_coins.size()-1)
	var value: int = change_coins.pop_back()
	effects.transfer(value, start, _stack(value), -1, batch)

func _clear_tray() -> void:
	tray.clear()
	for i in change_coins.size(): _return_coin(i)
	_refresh_tray()

func _serve() -> void:
	if sim.phase != Simulation.Phase.AWAITING_ORDER or floor_view.trip != "" or not uncollected.is_empty(): return
	var order := sim.pending_order.duplicate()
	var result := sim.submit_counter_order(order_id, tray, change_coins)
	if not result.get("accepted", false):
		feedback.text = result.get("error", "Check the order.")
		return
	floor_view.walk(order.server, order.slot, "deliver" if sim.receipts.back().quantity > 0 else "refund")
	var receipt: Dictionary = sim.receipts.back()
	reaction = "" if receipt.sale == receipt.bill else result.phrasebook_updates.back().text
	feedback.text = "Payment settled."
	_apply(result)

func _skip() -> void:
	if sim.phase == Simulation.Phase.AWAITING_ORDER and floor_view.trip == "":
		reaction = ""
		floor_view.walk(sim.pending_order.server, sim.pending_order.slot, "refund")
		_apply(sim.submit_counter_order(order_id, {}, [], true))

func _toggle_history() -> void:
	logbook.popup_centered()
	history.scroll_to_line(maxi(0, history.get_line_count()-1))

func _refresh_tray() -> void:
	undo.disabled = change_coins.is_empty() or not order_controls.visible
	for i in coin_buttons.size():
		var value: int = [1,2,5][i]
		coin_buttons[i].update_stack(_remaining(value))
		coin_buttons[i].disabled = not order_controls.visible or sim.pending_order.is_empty() or _remaining(value) <= 0 or _change_total() + value > sim.pending_order.tender
	tray_art.items = tray
	tray_art.coins = change_coins
	tray_art.queue_redraw()
	var pieces: Array[String] = []
	for product in tray:
		if tray[product] > 0: pieces.append("%d × %s" % [tray[product], product])
	tray_label.text = "Tray: " + ("empty" if pieces.is_empty() else ", ".join(pieces))
	change_label.text = "Change tray: %d gold  ·  %d coins" % [_change_total(), change_coins.size()]
	for i in PRODUCTS.size():
		var stock: int = sim.stock.get(sim._liquor_key_from_preference(PRODUCTS[i]), 0)
		shelf_buttons[i].disabled = sim.phase != Simulation.Phase.AWAITING_ORDER or tray.get(PRODUCTS[i], 0) >= stock

func _refresh() -> void:
	clock.text = "%s  /  %d of 8 hours" % [sim._format_time(sim.hour), sim.hour]
	wallet.text = "    Sales %d    ·    Drawer %d" % [sim.gold, sim.till[1]+2*sim.till[2]+5*sim.till[5]]
	wallet.add_theme_font_size_override("font_size", 16)
	progress.value = sim.hour
	var active: bool = sim.phase == Simulation.Phase.AWAITING_ORDER and floor_view.trip == ""
	next_button.disabled = sim.phase != Simulation.Phase.BETWEEN_HOURS
	next_button.text = "Open the doors  →" if sim.hour == 0 else "Next hour  →"
	incoming.visible = active and not uncollected.is_empty()
	order_controls.visible = active and not incoming.visible
	drawer.visible = active
	undo.disabled = not order_controls.visible
	decision_title.visible = sim.has_pending_choices()
	serve_button.visible = order_controls.visible
	serve_button.disabled = not order_controls.visible
	clear_button.disabled = not active
	skip_button.disabled = not active
	for coin in coin_buttons: coin.disabled = not active
	var selected: Dictionary = {}
	for table in sim.tables:
		if table["id"] == selected_slot: selected = table
	table_detail.text = "Table %d · Empty. Click a table to inspect it." % selected_slot
	if not selected.is_empty():
		table_detail.text = "Table %d  ·  %s\n%s  ·  Satisfaction %+d  ·  Rowdiness %.1f / 15" % [selected_slot, selected["description"] + " · " + selected.liquor_preference, selected["active_wench"] if not selected["is_unserved"] else "Unserved", selected["satisfaction"], selected["rowdiness"]]
		table_detail.text += "\nEvent chance %.0f%% · Intervention at 10 · Cleared at 15" % (selected.event_chance*100)
	table_detail.tooltip_text = "" if selected.is_empty() else GameConfig.PARTY_TRAITS[selected.archetype]
	floor_view.tables = sim.tables
	floor_view.sync_people(sim.wenches, sim.visit_history)
	floor_view.selected_slot = selected_slot
	floor_view.attention_slot = sim.pending_order.get("slot", -1)
	if sim.has_pending_table_assignment(): floor_view.attention_slot = sim.pending_table_assignments[0]["id"]
	if sim.has_pending_choices():
		floor_view.attention_slot = sim._find_visit(sim.pending_choices[0]["visit_id"]).get("id", -1)
	floor_view.assign_slot = selected_slot if sim.has_pending_table_assignment() else -1
	staff_title.text = "YOUR STAFF   /   Select a portrait to assign"
	if sim.has_pending_table_assignment():
		staff_title.text = "NEW GROUP   ·   TABLE %02d   /   Choose a server below" % selected_slot
	floor_view.queue_redraw()
	for w in sim.wenches:
		var card: Dictionary = staff_cards[w["name"]]
		card["bar"].max_value = w["max_stamina"]
		card["bar"].value = w["stamina"]
		card["detail"].text = "%d / %d stamina\n%s" % [w["stamina"], w["max_stamina"], "Resting · %dh" % w["recovery_hours"] if w["current_state"] == "exhausted" else "%d tables · %d tips" % [w["assigned_tables"].size(), w["tips_earned"]]]
		card.button.tooltip_text = "%s\nCharm %d · Service %d\nStamina %d/%d · %d tables · %d tips\nCharm helps calm guests. Service helps with refills and spills." % [w.name, w.charm, w.service, w.stamina, w.max_stamina, w.assigned_tables.size(), w.tips_earned]
		var drink: Button = card.drink
		var gain := sim.house_drink_gain(w)
		drink.disabled = gain == 0
		drink.text = "House ale  +%d" % gain if gain else "House ale"
		drink.tooltip_text = "Costs 1 cheap ale (%d left). Once per night, before service." % sim.stock.cheap_ale
		if w.house_drink_used: drink.text = "Ale used"
		elif sim.stock.cheap_ale == 0: drink.text = "Out of ale"
		elif w.stamina == w.max_stamina: drink.text = "Full stamina"
		var assigning: bool = sim.has_pending_table_assignment() and w.current_state == "serving"
		if assigning:
			var odds := sim.calm_preview(sim.pending_table_assignments[0], w)
			card.detail.text = "%d / %d stamina · %d tables\nTalk down: %d%%" % [w.stamina, w.max_stamina, w.assigned_tables.size(), odds]
			card.button.tooltip_text += "\nTalk down this party at current mood: %d%%" % odds
		var risk: bool = w.current_state == "serving" and sim.phase in [Simulation.Phase.BETWEEN_HOURS, Simulation.Phase.AWAITING_ASSIGNMENT] and sim.workload_drain(w.assigned_tables.size() + int(assigning)) >= w.stamina
		card.detail.add_theme_color_override("font_color", Color("ffac82") if risk else MUTED)
		if risk: card.detail.text += "\nExhaustion risk"
		card["button"].disabled = w["current_state"] != "serving" or not (sim.has_pending_table_assignment() or sim.phase == Simulation.Phase.BETWEEN_HOURS and not selected.is_empty())
	for i in PRODUCTS.size():
		var amount: int = sim.stock.get(sim._liquor_key_from_preference(PRODUCTS[i]), 0)
		shelf_buttons[i].text = "%s\n%d g\n%d left" % [SHORT_NAMES[i], GameConfig.LIQUOR_PRICES[PRODUCTS[i]], amount]
	if active:
		if uncollected.is_empty() and not sim.can_make_change():
			feedback.text = "Small change needed next door."
			serve_button.disabled = true
		var o := sim.pending_order
		host_portrait.texture = PORTRAITS.get(o["server"])
		host_name.text = "%s · Table %d" % [o["server"], o["slot"]]
		var available := mini(o["quantity"], sim.stock.get(o["stock_key"], 0))
		ticket.text = "ORDER  %02d    ·    %d × %s   @ %d\nBill: %d    ·    %s: %d" % [sim.receipts.size()+1,o.quantity,o.product.capitalize(),o.unit_price,available*o.unit_price,"Offered" if incoming.visible else "Collected",o.tender]
		var taken: int = o.tender
		for value in uncollected: taken -= value
		pickup_status.text = "PAYMENT   /   %d of %d collected" % [taken, o.tender]
		if available < o["quantity"]:
			ticket.text += "\nShort stock: supply %d; refund the rest." % available
	else:
		host_portrait.texture = null
		host_name.text = "The counter is quiet"
		ticket.text = "Orders arrive here during service.\nChoose a server for new guests on the left.\nStock and coins move when you settle an order."
	if sim.has_pending_table_assignment():
		host_name.text = "New at Table %02d" % selected_slot
		ticket.text = "%s · %s\n%s\nChoose a staff portrait." % [selected.group, selected.liquor_preference, GameConfig.PARTY_TRAITS[selected.archetype]]
	host_portrait.tooltip_text = ""
	for staff_name in staff_cards:
		if host_portrait.texture == PORTRAITS[staff_name]:
			host_portrait.tooltip_text = staff_cards[staff_name].button.tooltip_text
	if sim.has_pending_choices() and floor_view.trip == "":
		var target := sim._find_visit(sim.pending_choices[0].visit_id)
		host_name.text = "%s · %.1f rowdiness" % [target.label, target.rowdiness]
		ticket.text = "Table cleared · tips forfeited" if target.rowdiness >= GameConfig.ROWDINESS_FISTFIGHT else "Satisfaction %+d · Cleared at 15 rowdiness" % target.satisfaction
		if sim.pending_choices[0].action == "calm":
			var server: Dictionary = sim._wench_for_table(target)
			host_portrait.texture = PORTRAITS[server.name]
			host_portrait.tooltip_text = staff_cards[server.name].button.tooltip_text
			ticket.text += "\nCharm %d · Mood modifier %+d points\nSuccess: −4 rowdiness. Failure: −1 satisfaction." % [server.charm, 5 * clampi(target.satisfaction,-4,4)]
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	choices.visible = floor_view.trip == ""
	decision_title.visible = choices.visible and sim.has_pending_choices()
	for choice in sim.pending_choices:
		button(choices, choice["text"], func(): _apply(sim.apply_choice(choice["id"])))
	match sim.phase:
		Simulation.Phase.BETWEEN_HOURS: prompt.text = "Arrange staff, then advance the hour."
		Simulation.Phase.AWAITING_ASSIGNMENT: prompt.text = "Table %d needs a server. Select a staff portrait." % sim.pending_table_assignments[0]["id"]
		Simulation.Phase.AWAITING_ORDER: prompt.text = "Prepare the order and return change. Time is paused."
		Simulation.Phase.AWAITING_CHOICE: prompt.text = "A table needs your decision at the counter."
		Simulation.Phase.CLOSED: prompt.text = "Doors closed. Your night's results are at the counter."
		_: prompt.text = "Service in progress…"
	if incoming.visible: prompt.text = "Take the coins on the payment mat, then fill the order."
	if floor_view.trip != "":
		host_portrait.texture = PORTRAITS.get(floor_view.courier)
		host_name.text = "%s · Table %d" % [floor_view.courier, floor_view.destination]
		ticket.text = {"neighbor":"Getting change next door…", "collect":"Bringing the order to the bar…", "deliver":"Carrying the tray back…", "refund":"Returning payment…"}[floor_view.trip]
		if floor_view.trip == "deliver" and reaction != "":
			ticket.text += "\n" + reaction
		prompt.text = ticket.text
	summary.visible = sim.phase == Simulation.Phase.CLOSED
	if summary.visible:
		var s := sim.get_night_summary()
		summary.text = "%s\n%d completed · %d bounced\nAverage satisfaction %.1f\n%d sales · %d staff tips\n%d counter orders settled" % ["SERVICE GOAL MET" if s["goal_met"] else "NIGHT COMPLETE", s["completed"], s["bounced"], s["average_satisfaction"], s["sales"], s["tips"], sim.receipts.size()]
	_refresh_tray()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or restart_dialog.visible or neighbor.visible or guide.visible or logbook.visible or settings.visible: return
	if event.keycode == KEY_F11: settings.toggle_fullscreen()
	elif event.keycode == KEY_F1: _show_guide()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
		_add_product(PRODUCTS[event.keycode - KEY_1])
	elif event.keycode == KEY_Q: _add_coin(1)
	elif event.keycode == KEY_W: _add_coin(2)
	elif event.keycode == KEY_E: _add_coin(5)
	elif event.keycode == KEY_BACKSPACE: _undo_coin()
	elif event.keycode == KEY_ENTER: _serve()
	elif event.keycode == KEY_SPACE and incoming.visible: _take_all()
	elif event.keycode == KEY_SPACE and sim.phase == Simulation.Phase.BETWEEN_HOURS: _next_hour()
	else: return
	get_viewport().set_input_as_handled()

func _book(title_text: String) -> AcceptDialog:
	var book := AcceptDialog.new()
	book.title = title_text
	book.ok_button_text = "Back to the tavern"
	book.exclusive = true
	add_child(book)
	book.visibility_changed.connect(func(): _pause_books(book.visible))
	return book

func _show_guide() -> void:
	guide.popup_centered()

func _build_guide() -> void:
	guide = _book("Tavern field guide")
	var pages := TabContainer.new()
	pages.custom_minimum_size = Vector2(720,440)
	guide.add_child(pages)
	var floor_page := panel(pages)
	floor_page.get_parent().name = "Reading the room"
	label(floor_page, "SATISFACTION    ·    Better moods earn better tips", 17, GOLD)
	var samples := Control.new()
	samples.custom_minimum_size.y = 42
	floor_page.add_child(samples)
	samples.draw.connect(func():
		for i in 5:
			floor_view.paint_face(samples, Vector2(68+i*140,21), i-2))
	var captions := HBoxContainer.new()
	floor_page.add_child(captions)
	for caption in ["Angry", "Unhappy", "Neutral", "Happy", "Delighted"]:
		var item := label(captions, caption, 15)
		item.custom_minimum_size.x = 136
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(floor_page, "ROWDINESS    ·    A happy table can still start a fight", 17, GOLD)
	var bars := Control.new()
	bars.custom_minimum_size.y = 32
	floor_page.add_child(bars)
	bars.draw.connect(func():
		for i in 4:
			floor_view.paint_meter(bars, Vector2(12+i*172,12), [3,7,10,13][i]))
	label(floor_page, "   Calm                        Getting loud             ! Intervene               !! Near a fight", 15)
	label(floor_page, """
Each segment is one point. At 10 you can intervene during service.
At 15 the party is removed and tips are lost. Hover a table for exact values.

Rising face: mood improved. Shaking face: mood fell.
Orange arrows: louder. Teal arrows: quieter. A gold coin marks a tip.
The portrait shows the server. A flashing gold border marks a new party.""", 16)
	var guests := panel(pages)
	guests.get_parent().name = "Guests"
	label(guests, "WHO IS AT THE TABLE?", 17, GOLD)
	for kind in GameConfig.PARTY_TRAITS:
		var row := HBoxContainer.new()
		guests.add_child(row)
		var figure := Control.new()
		figure.custom_minimum_size = Vector2(50,60)
		row.add_child(figure)
		var look: Dictionary = floor_view.Folk.guest(2, {"kind":kind,"mood":0,"noise":0})
		figure.draw.connect(func(): floor_view.Folk.paint(figure,Vector2(24,51),look,0,false,1,""))
		label(row, kind.capitalize()+"  ·  "+GameConfig.ARCHETYPE_LIQUOR[kind]+"\n"+GameConfig.PARTY_TRAITS[kind])
	var service := panel(pages)
	service.get_parent().name = "Staff and coins"
	label(service, "ASSIGNING STAFF", 17, GOLD)
	label(service, """The bar under each portrait shows stamina. Each table costs 1 per hour.
Idle staff recover 2. Exhausted staff rest for one hour.
A house ale restores up to 2 stamina once per server per night.

Talk down shows the chance to calm this party at its current mood.
Charm helps persuasion. Service helps with refills and spills.
Hover a portrait to compare stats.""")
	label(service, "AT THE COUNTER", 17, GOLD)
	label(service, """Take the payment (Space), then choose drinks (1–5).
Count out change: copper = 1 (Q), silver = 2 (W), gold = 5 (E).
Backspace undoes a coin. Enter serves the tray.

Short change angers guests. They keep any extra.
Going next door costs 1 stamina and adds 1 rowdiness to the
server’s other tables.""")

func _pause_books(open: bool) -> void:
	timer.paused = open
	floor_view.set_process(not open)
	effects.set_process(not open)
