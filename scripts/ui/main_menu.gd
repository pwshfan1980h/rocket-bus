extends Node2D
## Start screen: a quiet twilight highway, the player's bus idling with warm lights,
## and a restrained menu with minimal chrome.

const BIOMES := ["desert@midnight", "mountain@midnight", "moon"]
const STOPS := ["ROAD TRIP", "ARCADE", "GARAGE", "GUIDE", "OPTIONS"]
const SCENES := ["roadtrip", "level_select", "garage"]

const COLOR_TITLE := Color("#f2ede4")
const COLOR_ACCENT := Color("#e8c36a")
const COLOR_MUTED := Color("#8e94a4")
const COLOR_DIM := Color("#666c7c")
const COLOR_SHADOW := Color("#0a0b12")

const MENU_X := 334.0
const MENU_Y := 78.0
const ROW_H := 22.0
const ROW_W := 120.0

var world: World
var bus: Bus
var _anchor: Node2D
var _ui_layer: CanvasLayer
var _ui_root: Control
var _art: Control

var row := 1
var options := false
var leaving := false
var _time := 0.0
var _cursor_y := MENU_Y


func _ready() -> void:
	var location := 2 if GameState.rank_points() >= 12 else 1 if GameState.rank_points() >= 3 else 0
	var biome: String = BIOMES[location]
	world = World.new().build(biome, [{"t": "flat", "len": 2600}])
	add_child(world)
	var start_x := -76.0
	bus = world.spawn_bus(Vector2(start_x, world.terrain.surface_y(start_x) - 31), 100.0)
	bus.controls_enabled = false
	_anchor = Node2D.new()
	_anchor.position = Vector2(36.0, world.terrain.surface_y(0.0) - 62.0)
	add_child(_anchor)
	world.camera.target = _anchor
	world.camera.snap()

	Audio.music("music_menu")
	Audio.ambience(Biomes.get_biome(biome).ambience)

	# Tune the world's twilight grade for menu legibility (or attach it for moon).
	var mat := world.grade_mat
	if mat == null:
		var grade_layer := CanvasLayer.new()
		grade_layer.layer = 5
		add_child(grade_layer)
		var grade := ColorRect.new()
		grade.size = Vector2(480, 270)
		grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat = ShaderMaterial.new()
		mat.shader = World.TWILIGHT_SHADER
		grade.material = mat
		grade_layer.add_child(grade)
	mat.set_shader_parameter("vignette_strength", 0.42)
	mat.set_shader_parameter("right_scrim", 0.42)
	mat.set_shader_parameter("bottom_scrim", 0.46)

	# Clean minimal UI layer.
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.size = Vector2(480, 270)
	_ui_root.modulate.a = 0.0
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_root)

	_art = Control.new()
	_art.size = Vector2(480, 270)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_ui)
	_ui_root.add_child(_art)

	var intro := create_tween()
	intro.tween_property(_ui_root, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	_cursor_y = lerpf(_cursor_y, MENU_Y + row * ROW_H, 1.0 - exp(-18.0 * delta))
	_art.queue_redraw()


func _draw_ui() -> void:
	var font := PixelFont.get_font()

	# Title block (top-left, restrained typography).
	_art.draw_string(font, Vector2(28, 46), "ROCKET BUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_SHADOW)
	_art.draw_string(font, Vector2(26, 44), "ROCKET BUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COLOR_TITLE)
	_art.draw_rect(Rect2(26, 53, 56, 2), Color(COLOR_ACCENT, 0.72))
	_art.draw_string(font, Vector2(26, 68), "ROUTE 99", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COLOR_MUTED)

	# Vertical menu (right side, borderless with subtle accent indicator).
	var labels := _labels()
	_art.draw_rect(Rect2(MENU_X - 10, _cursor_y + 2, 2, 10), COLOR_ACCENT)

	for i in labels.size():
		var sel := row == i
		var y := MENU_Y + i * ROW_H
		var x := MENU_X + (3.0 if sel else 0.0)
		var col := COLOR_ACCENT if sel else COLOR_MUTED
		_art.draw_string(font, Vector2(x + 1, y + 12), labels[i], HORIZONTAL_ALIGNMENT_LEFT, ROW_W, 8, COLOR_SHADOW)
		_art.draw_string(font, Vector2(x, y + 11), labels[i], HORIZONTAL_ALIGNMENT_LEFT, ROW_W, 8, col)
		if not options and i == 2 and GameState.has_new_unlocks():
			var bx := x + 58.0
			_art.draw_rect(Rect2(bx, y + 2, 30, 11), Color(COLOR_ACCENT, 0.18))
			_art.draw_rect(Rect2(bx, y + 2, 30, 11), Color(COLOR_ACCENT, 0.65), false, 1.0)
			_art.draw_string(font, Vector2(bx + 3, y + 10), "NEW", HORIZONTAL_ALIGNMENT_LEFT, 28, 8, COLOR_ACCENT)

	# Quiet footer.
	var stars_txt := "STARS %d/%d" % [GameState.total_stars(), Levels.count() * 3]
	_art.draw_string(font, Vector2(26, 256), stars_txt, HORIZONTAL_ALIGNMENT_LEFT, 160, 8, COLOR_DIM)

	if options:
		var right_hint := "ESC BACK   Q QUIT" if OS.get_name() != "Web" else "ESC BACK"
		_art.draw_string(font, Vector2(210, 256), right_hint, HORIZONTAL_ALIGNMENT_RIGHT, 244, 8, COLOR_MUTED)
		_art.draw_string(font, Vector2(26, 242), "AUDIO BY ELEVENLABS", HORIZONTAL_ALIGNMENT_LEFT, 220, 8, Color(COLOR_DIM, 0.75))
	else:
		_art.draw_string(font, Vector2(310, 256), "F1 HELP", HORIZONTAL_ALIGNMENT_RIGHT, 144, 8, COLOR_DIM)


func _labels() -> Array:
	if not options:
		return STOPS
	return [
		"MUSIC  " + GameState.vol_label(GameState.music_vol),
		"SFX    " + GameState.vol_label(GameState.sfx_vol),
		"GORE   " + _on(GameState.gore_on),
		"BACK"
	]


func _on(value: bool) -> String:
	return "ON" if value else "OFF"


func _unhandled_input(e: InputEvent) -> void:
	if leaving or Help.is_open():
		return
	var old := row
	var menu_rect := Rect2(MENU_X - 14, MENU_Y - 4, ROW_W + 20, ROW_H * _labels().size() + 4)
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		if not menu_rect.has_point(e.position):
			if options and e is InputEventMouseButton and e.pressed:
				_back()
			return
		row = clampi(int((e.position.y - MENU_Y) / ROW_H), 0, _labels().size() - 1)
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_choose()
	elif e.is_action_pressed("ui_accept"):
		_choose()
	elif (e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel")) and options:
		_back()
	elif e.is_action_pressed("ui_up"):
		row = wrapi(row - 1, 0, _labels().size())
	elif e.is_action_pressed("ui_down"):
		row = wrapi(row + 1, 0, _labels().size())
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_UP, KEY_W:
				row = wrapi(row - 1, 0, _labels().size())
			KEY_DOWN, KEY_S:
				row = wrapi(row + 1, 0, _labels().size())
			KEY_Q:
				if options and OS.get_name() != "Web":
					Audio.stop_all()
					get_tree().quit()
	if old != row:
		Audio.play("ui_move", -8)


func _back() -> void:
	options = false
	row = 4
	Audio.play("ui_back", -5)


func _choose() -> void:
	Audio.play("ui_select", -4)
	if options:
		if row == 3:
			_back()
			return
		match row:
			0:
				GameState.step_music()
			1:
				GameState.step_sfx()
			2:
				GameState.gore_on = not GameState.gore_on
				GameState.save()
	elif row == 3:
		Help.open()
	elif row == 4:
		options = true
		row = 0
	else:
		leaving = true
		GameState.checkpoint = {}
		bus.controls_enabled = true
		bus.ai_input = {"right": 1.0, "fire": true}
		Audio.play("vroom", -4)
		var tw := create_tween()
		tw.tween_property(_ui_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.32)
		tw.tween_callback(Transition.go.bind("res://scenes/%s.tscn" % SCENES[row], 0.2))


func help_topic() -> String:
	return "basics"
