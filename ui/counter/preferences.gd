extends AcceptDialog

const SIZES := [Vector2i(1080,720), Vector2i(1200,800), Vector2i(1440,960), Vector2i(1800,1200)]
const RATES := [0.75,1.0,1.5,2.0]
var path := "user://tavern.cfg"
var config := ConfigFile.new()
var fullscreen := CheckButton.new()
var resolution := OptionButton.new()
var filtering := CheckButton.new()
var pace := OptionButton.new()
var music := HSlider.new()
var sounds := HSlider.new()
var screen: Window
var floor_view: Control
var effects: Control
var game: Control
var music_bus: int
var rows := VBoxContainer.new()

func row(caption: String, widget: Control) -> void:
	var line := HBoxContainer.new()
	rows.add_child(line)
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	widget.custom_minimum_size = Vector2(210,40)
	line.add_child(widget)

func configure(owner_ui: Control, floor_node: Control, audio: Control) -> void:
	game = owner_ui
	screen = game.get_window()
	floor_view = floor_node
	effects = audio
	title = "Tavern settings"
	exclusive = true
	ok_button_text = "Done"
	add_child(rows)
	rows.custom_minimum_size.x = 510
	rows.add_theme_constant_override("separation",10)
	music_bus = AudioServer.get_bus_index("Music")
	if music_bus < 0:
		music_bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(music_bus,"Music")
	for size_option in SIZES:
		resolution.add_item("%d × %d%s" % [size_option.x,size_option.y," · native" if size_option.x == 1440 else ""])
	for rate in RATES: pace.add_item(str(rate)+"×")
	row("Window size",resolution)
	row("Fullscreen  ·  F11",fullscreen)
	row("Sharp pixels (nearest filtering)",filtering)
	row("Movement and coins",pace)
	row("Coin sounds",sounds)
	row("Music (no tracks yet)",music)
	for slider in [sounds,music]:
		slider.max_value = 100
		slider.step = 1
	config.load(path)
	resolution.select(clampi(int(config.get_value("display","size",2)),0,SIZES.size()-1))
	fullscreen.button_pressed = config.get_value("display","fullscreen",false)
	filtering.button_pressed = config.get_value("display","sharp",false)
	pace.select(clampi(int(config.get_value("play","pace",1)),0,RATES.size()-1))
	music.value = config.get_value("audio","music",60)
	sounds.value = config.get_value("audio","effects",70)
	_apply_play()
	if config.has_section("display"): _apply_window()
	resolution.item_selected.connect(func(_i): _apply_window(); save_preferences())
	fullscreen.toggled.connect(func(_on): _apply_window(); save_preferences())
	filtering.toggled.connect(func(_on): _apply_play(); save_preferences())
	pace.item_selected.connect(func(_i): _apply_play(); save_preferences())
	for slider in [sounds,music]:
		slider.value_changed.connect(func(_value): _apply_play())
		slider.drag_ended.connect(func(_changed): save_preferences())
	visibility_changed.connect(func():
		if not visible: save_preferences())

func toggle_fullscreen() -> void:
	fullscreen.button_pressed = not fullscreen.button_pressed

func _apply_window() -> void:
	resolution.disabled = fullscreen.button_pressed
	if DisplayServer.get_name() == "headless": return
	screen.mode = Window.MODE_FULLSCREEN if fullscreen.button_pressed else Window.MODE_WINDOWED
	if not fullscreen.button_pressed:
		screen.size = SIZES[resolution.selected]
		screen.move_to_center()

func _apply_play() -> void:
	game.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if filtering.button_pressed else CanvasItem.TEXTURE_FILTER_LINEAR
	floor_view.animation_rate = RATES[pace.selected]
	effects.speed = RATES[pace.selected]
	effects.volume = sounds.value/100.0
	for player in effects.voices:
		if sounds.value == 0: player.stop()
	AudioServer.set_bus_mute(music_bus,music.value == 0)
	AudioServer.set_bus_volume_db(music_bus,linear_to_db(maxf(.001,music.value/100.0)))

func save_preferences() -> void:
	config.set_value("display","size",resolution.selected)
	config.set_value("display","fullscreen",fullscreen.button_pressed)
	config.set_value("display","sharp",filtering.button_pressed)
	config.set_value("play","pace",pace.selected)
	config.set_value("audio","music",music.value)
	config.set_value("audio","effects",sounds.value)
	if config.save(path) != OK: push_warning("Could not save tavern settings")
