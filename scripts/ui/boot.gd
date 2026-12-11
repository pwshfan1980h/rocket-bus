extends Control
## First screen. Browsers only allow audio after a click/keypress, so we wait for one.

var _time := 0.0
var _prompt: Label


func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/depot/sunset.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(480,270)
	add_child(bg)
	var coach := Sprite2D.new()
	coach.texture = preload("res://assets/depot/coach.png")
	coach.position = Vector2(51, 106)
	coach.centered = false
	coach.scale = Vector2(255, 151) / coach.texture.get_size()
	coach.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(coach)
	for i in 4:
		var line := _center(["CLICK","OR PRESS","ANY KEY","TO START"][i],83 + i*23, 8, Color("#ffe9ad"), 0)
		line.position.x = 166
		if i == 3: _prompt = line
	# Test hook: ?autotest in the page URL skips the "press any key" wait.
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("autotest"):
		get_tree().create_timer(1.0).timeout.connect(_start)


func _process(delta: float) -> void:
	_time += delta
	_prompt.visible = fmod(_time, 1.0) < 0.65


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	_start()


func _start() -> void:
	set_process_input(false)
	print("AUDIO buses=%d sfx_bus=%d mix_rate=%d" % [AudioServer.bus_count, AudioServer.get_bus_index("SFX"), AudioServer.get_mix_rate()])
	Audio.play("ui_start", -4.0)
	Transition.go("res://scenes/intro.tscn" if not GameState.seen_intro else "res://scenes/main_menu.tscn")


func _center(text: String, y: float, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = PixelFont.settings(size, color, outline)
	l.position = Vector2(0, y)
	l.size = Vector2(480, size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l
