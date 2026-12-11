extends Node2D
## Route 99 depot. The sign is live, with hit targets in canvas coordinates.
const PLATES := [
	preload("res://assets/depot/sunset.png"),
	preload("res://assets/depot/city.png"),
	preload("res://assets/depot/moon.png")
]
const COACH := preload("res://assets/depot/coach.png")
const GLOW := preload("res://assets/sprites/light_radial.png")
const STOPS := ["ARCADE", "GARAGE", "GUIDE", "OPTIONS"]
const SCENES := ["level_select", "garage"]
var row := 0
var options := false
var leaving := false
var time := 0.0
var departure := 0.0
var location := 0
var coach := Sprite2D.new()
var flashes := Node2D.new()


func _ready() -> void:
	location = 2 if GameState.rank_points() >= 12 else 1 if GameState.rank_points() >= 3 else 0
	Audio.music("music_menu")
	Audio.ambience(["amb_desert_loop", "amb_city_loop", "amb_moon_loop"][location])
	coach.texture = COACH
	coach.centered = false
	coach.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(coach)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flashes.material = add
	add_child(flashes)
	flashes.draw.connect(_glints)


func _process(delta: float) -> void:
	time += delta
	var bounce := sin(time * 9) * 0.72 + sin(time * 18) * 0.32
	coach.position = Vector2(51 + departure, 106 + bounce)
	coach.scale = Vector2(255, 151 - bounce) / COACH.get_size()
	queue_redraw()
	flashes.queue_redraw()


func _glints() -> void:
	for point in [Vector2(213, 87), Vector2(278, 4), Vector2(338, 19), Vector2(37, 13)]:
		var a := maxf(0, sin(time * 2 + point.x)) ** 8
		flashes.draw_line(point - Vector2(4, 0), point + Vector2(4, 0), Color(1, 1, 0.8, a), 1.5)
		flashes.draw_line(point - Vector2(0, 6), point + Vector2(0, 6), Color(1, 1, 0.8, a), 1.5)
	for i in 10:
		var p := Vector2(350 + i * 12.3, 73 - i * 0.72)
		flashes.draw_texture_rect(
			GLOW, Rect2(p - Vector2(9, 9), Vector2(18, 18)), false, Color(1, 0.64, 0.2, 0.5 + sin(time * 7 - i) * 0.48)
		)
	var blink := fmod(time, 4.3)
	if blink < 0.16:
		for x in [125, 133]:
			flashes.draw_line(coach.position + Vector2(x, 62), coach.position + Vector2(x + 5, 62), Color("#34122a"), 2)
	for x in [211, 244]:
		flashes.draw_texture_rect(
			GLOW,
			Rect2(coach.position + Vector2(x - 17, 73), Vector2(34, 34)),
			false,
			Color(1, 0.94, 0.65, 0.55 + 0.23 * sin(6 * time))
		)


func _draw() -> void:
	draw_texture_rect(PLATES[location], Rect2(0, 0, 480, 270), false)
	var labels := _labels()
	for i in labels.size():
		var sel := row == i
		draw_set_transform(Vector2(406, 88 + i * 23.5), -0.05 + i * 0.013)
		if sel:
			draw_rect(Rect2(-56, -9.5, 112, 19), Color("#ffcb24"))
			draw_rect(Rect2(-55, -9, 110, 1.4), Color("#ffed80"))
			var x := -49 + sin(time * 6)
			draw_colored_polygon(
				PackedVector2Array([Vector2(x, -5), Vector2(x + 6, 0), Vector2(x, 5)]), Color("#261127")
			)
		var fs := 8 if options else 12
		draw_string(
			PixelFont.get_font(),
			Vector2(-50, fs * 0.54),
			labels[i],
			HORIZONTAL_ALIGNMENT_CENTER,
			102,
			fs,
			Color("#251027") if sel else Color("#fff1cd")
		)
	draw_set_transform(Vector2.ZERO)
	if options:
		draw_rect(Rect2(303, 188, 172, 31), Color("#20102bf5"))
		draw_string(
			PixelFont.get_font(),
			Vector2(306, 200),
			"ESC  BACK     F1 HELP",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			Color.WHITE
		)
		if OS.get_name() != "Web":
			draw_string(
				PixelFont.get_font(), Vector2(306, 213), "Q    QUIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffcc26")
			)
		draw_string(
			PixelFont.get_font(),
			Vector2(7, 265),
			"MUSIC AND SOUND MADE WITH ELEVENLABS",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			8,
			Color.WHITE
		)
	var p := Vector2(58 + departure, 186)
	draw_rect(Rect2(p.x + 28, 243, 202, 6), Color("#14091acb"))
	for i in 3:
		var length := (35 - i * 8 + sin(time * 33 + i) * 4) * (3.5 if leaving else 1.0)
		var h := 12 - i * 3
		draw_colored_polygon(
			PackedVector2Array(
				[
					p + Vector2(2, -h),
					p + Vector2(-length * 0.55, -h * 0.5),
					p - Vector2(length, 0),
					p + Vector2(-length * 0.55, h * 0.65),
					p + Vector2(2, h)
				]
			),
			[Color("#246af7"), Color("#30efff"), Color.WHITE][i]
		)


func _labels() -> Array:
	if not options:
		return STOPS
	return [
		"MUSIC " + _on(GameState.music_on),
		"SFX " + _on(GameState.sfx_on),
		"GORE " + _on(GameState.gore_on),
		"CAM " + GameState.views[GameState.view_mode]
	]


func _on(value: bool) -> String:
	return "ON" if value else "OFF"


func _unhandled_input(e: InputEvent) -> void:
	if leaving or Help.is_open():
		return
	var old := row
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		if not Rect2(347, 75, 117, 95).has_point(e.position):
			if options and e is InputEventMouseButton and e.pressed:
				_back()
			return
		row = clampi(int((e.position.y - 75) / 23.5), 0, 3)
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_choose()
	elif e.is_action_pressed("ui_accept"):
		_choose()
	elif e.is_action_pressed("pause"):
		_back()
	elif e is InputEventKey and e.pressed:
		match e.physical_keycode:
			KEY_UP, KEY_W:
				row = (row + 3) % 4
			KEY_DOWN, KEY_S:
				row = (row + 1) % 4
			KEY_Q:
				if options and OS.get_name() != "Web":
					get_tree().quit()
	if old != row:
		Audio.play("ui_move", -8)


func _back() -> void:
	options = false
	row = 3
	Audio.play("ui_back", -5)


func _choose() -> void:
	Audio.play("ui_select", -4)
	if options:
		match row:
			0:
				GameState.music_on = not GameState.music_on
			1:
				GameState.sfx_on = not GameState.sfx_on
			2:
				GameState.gore_on = not GameState.gore_on
			3:
				GameState.view_mode = (GameState.view_mode + 1) % 4
		GameState.apply_audio()
		GameState.save()
	elif row == 2:
		Help.open()
	elif row == 3:
		options = true
		row = 0
	else:
		leaving = true
		GameState.checkpoint = {}
		Audio.play("vroom", -4)
		var tw := create_tween()
		tw.tween_property(self, "departure", -6.0, 0.12)
		tw.tween_property(self, "departure", 450.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(Transition.go.bind("res://scenes/%s.tscn" % SCENES[row], 0.18))
