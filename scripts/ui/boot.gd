extends Control
## First screen. Browsers only allow audio after a click/keypress, so we wait for one.
## Any key drives: Road Trip is the game. Tab opens Arcade; N forgets a saved trip.

const RoadTrip := preload("res://scripts/trip/road_trip.gd")

var _started := false
var _title: Label
var _rule: ColorRect
var _prompt: Label
var _idle_tweens: Array[Tween] = []


func _ready() -> void:
	size = Vector2(480, 270)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = size
	add_child(bg)

	_title = _center("ROCKET BUS", 98, 32, Color("#f2ede4"), 0)
	_title.label_settings.shadow_size = 0
	_title.label_settings.shadow_color = Color("#242733")
	_title.label_settings.shadow_offset = Vector2(2, 2)
	_title.pivot_offset = Vector2(240, 16)
	_title.modulate.a = 0.0
	_title.position.y = 104

	_rule = ColorRect.new()
	_rule.color = Color("#e8c36a")
	_rule.position = Vector2(180, 140)
	_rule.size = Vector2(120, 2)
	_rule.pivot_offset = Vector2(60, 1)
	_rule.scale = Vector2(0.0, 1.0)
	_rule.modulate.a = 0.0
	add_child(_rule)

	var saved := RoadTrip.saved_trip()
	_prompt = _center("PRESS ANY KEY TO DRIVE" if saved.is_empty() else "PRESS ANY KEY TO DRIVE ON", 156, 8, Color("#c8ccd6"), 0)
	var side := _center("TAB  ARCADE" if saved.is_empty() else "N  NEW TRIP      TAB  ARCADE", 246, 8, Color("#5c6272"), 0)
	side.mouse_filter = MOUSE_FILTER_IGNORE
	_prompt.pivot_offset = Vector2(240, 4)
	_prompt.modulate.a = 0.0
	_prompt.position.y = 160

	_animate_in()

	# Test hook: ?autotest in the page URL skips the "press any key" wait.
	if OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("autotest"):
		get_tree().create_timer(1.0).timeout.connect(_start)


func _animate_in() -> void:
	var intro := create_tween().set_parallel(true)
	intro.tween_property(_title, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_title, "position:y", 98.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	intro.tween_property(_rule, "scale:x", 1.0, 0.4).set_delay(0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	intro.tween_property(_rule, "modulate:a", 0.85, 0.35).set_delay(0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	intro.tween_property(_prompt, "modulate:a", 0.92, 0.35).set_delay(0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(_prompt, "position:y", 156.0, 0.35).set_delay(0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.chain().tween_callback(_start_idle)


func _start_idle() -> void:
	if _started:
		return
	var float_tw := create_tween().set_loops()
	float_tw.tween_property(_title, "position:y", 96.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(_title, "position:y", 98.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tweens.append(float_tw)

	var pulse_tw := create_tween().set_loops()
	pulse_tw.tween_property(_prompt, "modulate:a", 0.32, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse_tw.tween_property(_prompt, "modulate:a", 0.95, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_idle_tweens.append(pulse_tw)


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed) or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	var arcade: bool = (event is InputEventKey and event.physical_keycode == KEY_TAB) \
			or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK)
	if event is InputEventKey and event.physical_keycode == KEY_N:
		RoadTrip.forget_trip()
	_start("main_menu" if arcade else "roadtrip")


func _start(scene := "roadtrip") -> void:
	if _started:
		return
	_started = true
	set_process_input(false)
	for tw in _idle_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_prompt.modulate = Color("#e8c36a")
	var out := create_tween().set_parallel(true)
	out.tween_property(_prompt, "scale", Vector2(1.06, 1.06), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	out.tween_property(_title, "position:y", _title.position.y - 4.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	print("AUDIO buses=%d sfx_bus=%d mix_rate=%d" % [AudioServer.bus_count, AudioServer.get_bus_index("SFX"), AudioServer.get_mix_rate()])
	Audio.play("ui_start", -4.0)
	Transition.go("res://scenes/%s.tscn" % scene)


func _center(text: String, y: float, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.label_settings = PixelFont.settings(font_size, color, outline)
	l.position = Vector2(0, y)
	l.size = Vector2(480, font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l
