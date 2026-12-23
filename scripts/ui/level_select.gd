extends Control
## Arcade level select: stunts and jobs, showing saved stars, best score, and best grade.
## Left/Right (or A/D) switches worlds, Up/Down (or W/S) picks a level, Enter/Click launches.

const WORLD_BIOMES := ["desert","city", "jungle", "mountain", "snow", "volcano", "moon", "border"]
const WORLD_SHORT := ["DESERT","CITY","JUNGLE","MTNS","SNOW","LAVA","MOON","BORDER"]
const GOLD := UiKit.GOLD
const CYAN := UiKit.MINT
const PINK := UiKit.PINK

var _world := 0
var _row := 0
var _sky_layer: CanvasLayer
var _backdrop: Node2D
var _backdrop_biome := ""
var _grade_rect: ColorRect
var _art: Control
var _profile: Array = []  # [from, to, gap kind or ""] per segment of the selected route
var _profile_title := ""
var _active := true
var _time := 0.0


func _ready() -> void:
	size = Vector2(480, 270)
	for i in Levels.REGIONS.size():
		if GameState.current_level in Levels.REGIONS[i]:
			_world = i
			_row = Levels.REGIONS[i].find(GameState.current_level)
			break

	_sky_layer = CanvasLayer.new()
	_sky_layer.layer = -10
	add_child(_sky_layer)
	_grade_rect = ColorRect.new()
	_grade_rect.size = size
	_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grade_mat := ShaderMaterial.new()
	grade_mat.shader = World.TWILIGHT_SHADER
	grade_mat.set_shader_parameter("vignette_strength", 0.28)
	grade_mat.set_shader_parameter("bottom_scrim", 0.20)
	_grade_rect.material = grade_mat
	_grade_rect.hide()
	_sky_layer.add_child(_grade_rect)
	_set_backdrop()

	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.02, 0.1, 0.37)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_art = Control.new()
	_art.size = size
	_art.mouse_filter = Control.MOUSE_FILTER_STOP
	_art.draw.connect(_draw_ui)
	_art.gui_input.connect(_on_gui_input)
	add_child(_art)

	Audio.music("music_menu")


func _process(delta: float) -> void:
	_time += delta
	_art.queue_redraw()


func _world_levels(w: int) -> Array:
	return Levels.REGIONS[w]


func _set_backdrop() -> void:
	var lvls := _world_levels(_world)
	var idx: int = lvls[clampi(_row, 0, lvls.size() - 1)]
	var biome_name: String = Levels.get_level(idx).biome
	if biome_name == _backdrop_biome:
		return
	_backdrop_biome = biome_name
	if _backdrop:
		_backdrop.queue_free()
	_backdrop = Backdrop.new().setup(biome_name, 0.0)
	_sky_layer.add_child(_backdrop)
	_sky_layer.move_child(_backdrop, 0)
	_grade_rect.visible = Biomes.get_biome(biome_name).get("grade", false)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	var lvls := _world_levels(_world)
	if event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_D):
		_select_world((_world + 1) % WORLD_BIOMES.size())
	elif event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_A):
		_select_world((_world - 1 + WORLD_BIOMES.size()) % WORLD_BIOMES.size())
	elif event.is_action_pressed("ui_down") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_S):
		_row = (_row + 1) % lvls.size()
		_set_backdrop()
		Audio.play("ui_move", -8.0)
	elif event.is_action_pressed("ui_up") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_W):
		_row = (_row - 1 + lvls.size()) % lvls.size()
		_set_backdrop()
		Audio.play("ui_move", -8.0)
	elif event.is_action_pressed("ui_accept"):
		_launch(lvls[_row])
	elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_back()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_gui_input(event: InputEvent) -> void:
	if not _active:
		return
	var pos := Vector2.ZERO
	if event is InputEventMouseMotion:
		pos = event.position
		var hit_row := _row_at(pos)
		if hit_row >= 0 and hit_row != _row:
			_row = hit_row
			_set_backdrop()
			Audio.play("ui_move", -8.0)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		if GameState.has_new_unlocks() and Rect2(150, 10, 118, 16).has_point(pos):
			_active = false
			Audio.play("ui_select", -4.0)
			Transition.go("res://scenes/garage.tscn", 0.2)
			return
		var tab := _tab_at(pos)
		if tab >= 0:
			_select_world(tab)
			return
		var hit_row := _row_at(pos)
		if hit_row >= 0:
			_row = hit_row
			_launch(_world_levels(_world)[_row])
			return
		if Rect2(14, 246, 90, 16).has_point(pos):
			_back()


func _tab_at(p: Vector2) -> int:
	for i in WORLD_SHORT.size():
		if _tab_rect(i).has_point(p):
			return i
	return -1


func _row_at(p: Vector2) -> int:
	var lvls := _world_levels(_world)
	for i in lvls.size():
		if _card_rect(i).has_point(p):
			return i
	return -1


func _tab_rect(i: int) -> Rect2:
	var w := 55.0
	var gap := 2.0
	var total := WORLD_SHORT.size() * w + (WORLD_SHORT.size() - 1) * gap
	var x0 := (480.0 - total) * 0.5
	return Rect2(x0 + i * (w + gap), 38, w, 16)


func _card_rect(i: int) -> Rect2:
	return Rect2(14, 64 + i * 25, 260, 22)


func _select_world(w: int) -> void:
	if w == _world:
		return
	_world = w
	_row = mini(_row, _world_levels(_world).size() - 1)
	_set_backdrop()
	Audio.play("ui_move", -8.0)


func _launch(idx: int) -> void:
	_active = false
	Audio.play("ui_select", -4.0)
	GameState.checkpoint = {}
	GameState.current_level = idx
	GameState.damage = 0
	Transition.go("res://scenes/level.tscn", 0.2)


func _back() -> void:
	_active = false
	Audio.play("ui_back", -6.0)
	Transition.go("res://scenes/main_menu.tscn", 0.25)


func help_topic() -> String:
	return "scoring"


func _draw_ui() -> void:
	var font := PixelFont.get_font()
	# Header
	_art.draw_string(font, Vector2(18, 24), "ARCADE", HORIZONTAL_ALIGNMENT_LEFT, 200, 16, GOLD)
	if GameState.has_new_unlocks():
		UiKit.plate(_art, Rect2(151, 11, 112, 13), GOLD)
		_art.draw_string(font, Vector2(150, 21), "GARAGE NEW!", HORIZONTAL_ALIGNMENT_CENTER, 114, 8, GOLD)
	var stars_txt := "STARS %d/%d" % [GameState.total_stars(), Levels.count() * 3]
	_art.draw_string(font, Vector2(260, 22), stars_txt, HORIZONTAL_ALIGNMENT_RIGHT, 202, 8, GOLD)

	# World tabs
	for i in WORLD_SHORT.size():
		var r := _tab_rect(i)
		var sel := i == _world
		var w_lvls := _world_levels(i)
		var w_cleared := 0
		for li in w_lvls:
			if GameState.grades.has(li):
				w_cleared += 1
		UiKit.plate(_art, r.grow(-2), GOLD if sel else UiKit.METAL, Color("#3a1c4a") if sel else UiKit.INK)
		if w_cleared == w_lvls.size() and w_lvls.size() > 0:
			_art.draw_rect(Rect2(r.position.x + 3, r.end.y - 4, r.size.x - 6, 2), Color("#7dff6a"))
		_art.draw_string(font, Vector2(r.position.x, r.position.y + 11), WORLD_SHORT[i],
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8, GOLD if sel else Color(1, 1, 1, 0.65))

	var lvls := _world_levels(_world)
	for i in lvls.size():
		var idx: int = lvls[i]
		var info := Levels.get_level(idx)
		var r := _card_rect(i)
		var sel := i == _row
		var ink := Color("#170e25") if sel else Color("#fff0d9")
		UiKit.plate(_art, r.grow(-1), Color("#fff0a8") if sel else UiKit.METAL, GOLD if sel else UiKit.INK)
		var x := r.position.x
		var y := r.position.y + 15
		var is_job := info.has("job")
		_art.draw_rect(Rect2(x + 1, y - 14, 3, 20), PINK if is_job else CYAN)
		_art.draw_string(font, Vector2(x+10,y), "JOB" if is_job else Levels.code(idx), HORIZONTAL_ALIGNMENT_LEFT, 32,8,ink if sel else (PINK if is_job else CYAN))
		_art.draw_string(font,Vector2(x+46,y),info.title,HORIZONTAL_ALIGNMENT_LEFT,150,8,ink)
		for j in 3:
			_draw_star(Vector2(r.end.x-49+j*17,y-4),j<GameState.stars.get(idx,0))
	var current: int = lvls[_row]
	var data := Levels.get_level(current)
	var job := data.has("job")
	UiKit.plate(_art, Rect2(284, 65, 180, 170), PINK if job else CYAN)
	_art.draw_string(font,Vector2(294,83),("JOB   " if job else "STUNT ")+Levels.code(current),HORIZONTAL_ALIGNMENT_LEFT,-1,8,PINK if job else CYAN)
	_art.draw_string(font,Vector2(294,103),data.title,HORIZONTAL_ALIGNMENT_LEFT,-1,8,Color.WHITE)
	var tags: Array = data.tags if job else Array(data.tags[0].split(" / "))
	var tag_y := 121
	for tag in tags:
		_art.draw_string(font,Vector2(294,tag_y),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,8,GOLD)
		tag_y+=12
	var gaps := 0
	for seg in data.segments:
		if seg.t == "gap": gaps += 1
	var time_tag := ""
	if "@" in data.biome:
		time_tag = str(data.biome).get_slice("@", 1).to_upper()
	var weather_tag := str(data.get("weather", "")).to_upper()
	var cond := " / ".join([time_tag, weather_tag].filter(func(s): return s != ""))
	var time_str := "%.1fs" % float(GameState.best_time[current]) if GameState.best_time.has(current) else "--"
	var details := [
		"%d GAPS   %d FUEL" % [gaps, data.fuel],
		cond,
		"BEST   %s" % str(GameState.best.get(current, "--")),
		"TIME   " + time_str,
		"GRADE  " + GameState.grades.get(current, "--"),
	]
	for i in details.size():
		_art.draw_string(font, Vector2(294, 152 + i * 14), details[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#fce7cf") if i < 2 else CYAN)

	_draw_profile(Rect2(294, 221, 160, 11), data)

	# Footer
	_art.draw_string(font, Vector2(18, 258), "ESC BACK", HORIZONTAL_ALIGNMENT_LEFT, 100, 8, Color(1, 1, 1, 0.55))
	_art.draw_string(font, Vector2(120, 258), "A/D WORLD   W/S LEVEL   ENTER PLAY",
			HORIZONTAL_ALIGNMENT_RIGHT, 342, 8, Color(1, 1, 1, 0.45))


## The route's elevation in miniature: hills, gaps and what's in them.
func _draw_profile(box: Rect2, data: Dictionary) -> void:
	if _profile_title != data.title:
		_profile_title = data.title
		_profile.clear()
		var at := Vector2.ZERO
		for seg in data.segments:
			var to := at + Vector2(seg.get("len", 0.0), seg.get("dy", 0.0))
			_profile.append([at, to, seg.get("kind", "") if seg.t == "gap" else ""])
			at = to
	var low := -INF
	var high := INF
	for s in _profile:
		low = maxf(low, s[1].y)
		high = minf(high, s[1].y)
	var span: float = _profile.back()[1].x
	for i in int(box.size.x):
		var x := i / box.size.x * span
		for s in _profile:
			if x < s[0].x or x > s[1].x:
				continue
			var y := lerpf(s[0].y, s[1].y, (x - s[0].x) / maxf(1.0, s[1].x - s[0].x))
			var top := box.position.y + roundf((y - high) / maxf(1.0, low - high) * (box.size.y - 4))
			if s[2] == "":
				_art.draw_rect(Rect2(box.position.x + i, top, 1, box.end.y - top), Color("#5a3f66"))
				_art.draw_rect(Rect2(box.position.x + i, top, 1, 1), Color("#e8d8c8"))
			elif s[2] != "chasm":
				_art.draw_rect(Rect2(box.position.x + i, box.end.y - 3, 1, 3), Minimap.GAP_COLORS.get(s[2], CYAN))
			break


func _draw_star(at: Vector2, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var rad := 6.0 if i % 2 == 0 else 2.6
		var a := -PI / 2 + i * PI / 5
		pts.append(at + Vector2(cos(a), sin(a)) * rad)
	_art.draw_colored_polygon(pts, GOLD if filled else Color(1, 1, 1, 0.14))
	pts.append(pts[0])
	_art.draw_polyline(pts, Color("#1a0f29"), 1.0)
