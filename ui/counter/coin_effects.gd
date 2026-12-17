extends Control
## Pure presentation: transfers never call into the simulation.
const Stack = preload("res://ui/counter/coin_stack.gd")
var clips := {}
var flights: Array[Dictionary] = []
var voices: Array[AudioStreamPlayer] = []
var volume := 0.7
var speed := 1.0
var voice := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for value in [1,2,5]:
		clips[value] = ring(value)
	for i in 6:
		var sound := AudioStreamPlayer.new()
		add_child(sound)
		voices.append(sound)

# Inharmonic partials with a short contact transient; silver rings longest.
func ring(value: int) -> AudioStreamWAV:
	var hz: float = {1:1050,2:1860,5:720}[value]
	var decay: float = {1:25,2:13,5:18}[value]
	var data := PackedByteArray()
	data.resize(22050)
	for i in 11025:
		var t := i / 22050.0
		var phase := TAU * hz * t
		var wave := sin(phase) + .52*sin(2.71*phase)*exp(-19*t) + .3*sin(4.16*phase)*exp(-70*t)
		data.encode_s16(i*2,roundi(12500*wave*exp(-decay*t)))
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.data = data
	return clip

func _exit_tree() -> void:
	for player in voices:
		player.stop()
		player.stream = null

func reset() -> void:
	flights.clear()
	for player in voices: player.stop()
	queue_redraw()

func transfer(value: int, start: Vector2, target: Control, index: int = -1, batch: int = 0) -> void:
	flights.append({"value":value,"start":start,"target":target,"index":index,
		"time":-minf(.28,batch*.045),"soft":batch>0,"landed":false})

func _process(delta: float) -> void:
	if flights.is_empty(): return
	for i in range(flights.size()-1,-1,-1):
		var f := flights[i]
		f.time += delta*speed
		if f.time >= .19 and not f.landed:
			f.landed = true
			if volume > 0 and DisplayServer.get_name() != "headless":
				var player := voices[voice]
				voice = (voice+1)%voices.size()
				player.stream = clips[f.value]
				player.pitch_scale = 1.0 if f.index < 0 else .84
				player.volume_db = linear_to_db(volume) - (13 if f.soft else 5)
				player.play()
		if f.time >= .29: flights.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for f in flights:
		if f.time < 0 or not f.target.is_visible_in_tree(): continue
		var end: Vector2 = f.target.stack_center() if f.index < 0 else f.target.coin_center(f.index)
		var u := clampf(f.time/.19,0,1)
		var p: Vector2 = f.start.lerp(end,u)
		p.y -= 42*sin(PI*u) + 8*sin(PI*maxf(0,(f.time-.19)/.1))
		var metal: Color = Stack.METAL[f.value]
		var radius := lerpf(19,12,u) if f.index >= 0 else 18.0
		draw_circle(p+Vector2(0,3),radius,metal.darkened(.55))
		draw_circle(p,radius,metal)
		draw_arc(p,radius-3,0,TAU,24,metal.darkened(.28),2)
		draw_arc(p,radius-2,PI+u,PI+1+u,10,Color.WHITE,2)
		draw_string(ThemeDB.fallback_font,p+Vector2(-5,5),str(f.value),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("392419"))
