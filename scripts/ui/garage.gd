extends Node2D
## Preview even locked parts. Only equipped parts persist or travel to the track.
const GOLD := UiKit.GOLD
const TEAL := UiKit.MINT
const INK := Color("#160e26")
const PINK := UiKit.PINK
var row := 0
var draft := GameState.kit.duplicate()
var art := Node2D.new()
var bus: Bus
var time := 0.0
var pulse := 0.0


func _ready() -> void:
	GameState.mark_garage_seen()
	var layer := CanvasLayer.new()
	layer.layer = -2
	add_child(layer)
	art.draw.connect(_paint)
	layer.add_child(art)
	var camera := Camera2D.new()
	camera.zoom = Vector2(1.92, 1.92)
	camera.position = Vector2(54, 3)
	add_child(camera)
	Audio.music("music_menu")
	Audio.ambience("amb_city_loop")
	_preview()


func _preview() -> void:
	if bus:
		bus.queue_free()
	bus = World.BusScene.instantiate()
	bus.kit = draft.duplicate()
	bus.setup(Vector2.ZERO)
	add_child(bus)
	bus.process_mode = Node.PROCESS_MODE_DISABLED
	bus.audio.stop_loops()
	bus.trim.wear = 0
	for part in [bus.chassis] + Array(bus.wheels):
		part.freeze = true
	bus._set_flames(row == 2)


func _process(delta: float) -> void:
	time += delta
	pulse = maxf(0, pulse - delta)
	bus.passengers.on_airborne(0.4, true)
	bus._animate_flames(delta)
	bus._dog.frame = int(time * 3) % 3
	art.queue_redraw()


func _move(index: int) -> void:
	draft = GameState.kit.duplicate()
	row = wrapi(index, 0, 8)
	Audio.play("ui_move", -7)
	_preview()


func _cycle(direction: int) -> void:
	draft[row] = wrapi(draft[row] + direction, 0, Fleet.PARTS[row].size())
	Audio.play("ui_move", -7)
	_preview()


func _equip() -> void:
	if Fleet.PARTS[row][draft[row]][1] > GameState.rank_points():
		Audio.play("ui_back", -5)
		pulse = 0.5
		return
	if row >= 6 and draft[row] == draft[13 - row]:
		draft[13 - row] = GameState.kit[row]
	GameState.kit = draft.duplicate()
	GameState.save()
	Audio.play("stamp", -6)


func _unhandled_input(e: InputEvent) -> void:
	if Help.is_open():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				Transition.go("res://scenes/main_menu.tscn")
			KEY_UP, KEY_W:
				_move(row - 1)
			KEY_DOWN, KEY_S:
				_move(row + 1)
			KEY_LEFT, KEY_A:
				_cycle(-1)
			KEY_RIGHT, KEY_D:
				_cycle(1)
			KEY_SPACE, KEY_ENTER:
				_equip()
			KEY_T:
				Transition.go("res://scenes/bus_lab.tscn")
	elif e.is_action_pressed("ui_up"):
		_move(row - 1)
	elif e.is_action_pressed("ui_down"):
		_move(row + 1)
	elif e.is_action_pressed("ui_left"):
		_cycle(-1)
	elif e.is_action_pressed("ui_right"):
		_cycle(1)
	elif e.is_action_pressed("ui_accept"):
		_equip()
	elif e.is_action_pressed("ui_cancel"):
		Transition.go("res://scenes/main_menu.tscn")
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = e.position
		if p.y >= 244:
			if p.x < 100:
				Transition.go("res://scenes/main_menu.tscn")
			elif p.x > 320:
				Transition.go("res://scenes/bus_lab.tscn")
			else:
				_equip()
		elif Rect2(266, 42, 209, 184).has_point(p):
			var i := int((p.y - 42) / 23)
			if i != row:
				_move(i)
			elif p.x < 362:
				_cycle(-1)
			elif p.x > 451:
				_cycle(1)
			elif draft[row] == GameState.kit[row]:
				_cycle(1)
			else:
				_equip()


func _label(x: int, y: int, t: String, c: Color, fs := 8) -> void:
	art.draw_string(PixelFont.get_font(), Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _paint() -> void:
	art.draw_rect(Rect2(0, 0, 480, 270), INK)
	_draw_bay()
	_draw_stats()
	_label(11, 26, "GARAGE", GOLD, 16)
	_label(123, 25, "/ ROUTE 99", PINK)
	_label(271, 17, "FLEET RANK  %02d" % GameState.rank_points(), TEAL)
	_label(271, 31, "1 RANK PER ARCADE STAR", Color("#b899c7"))
	for i in 8:
		var sel := row == i
		var v: Array = Fleet.PARTS[i][draft[i]]
		var equipped: bool = draft[i] == GameState.kit[i]
		var ink := INK if sel else Color("#ffeaca")
		UiKit.plate(art, Rect2(268, 44 + i * 23, 203, 17), Color("#fff0a8") if sel else UiKit.METAL, GOLD if sel else UiKit.INK)
		if equipped:
			art.draw_rect(Rect2(268, 49 + i * 23, 2, 7), INK if sel else TEAL)
		_label(274, 56 + i * 23, Fleet.NAMES[i], INK if sel else TEAL)
		_label(366, 56 + i * 23, v[0], ink)
		if sel:
			_label(348, 56 + i * 23, "<", ink)
			_label(461, 56 + i * 23, ">", ink)
	if row >= 6:
		var id: int = draft[row]
		var frame := int(time * 4) % 3
		UiKit.plate(art, Rect2(100, 56, 69, 29), GOLD)
		_label(107, 75, Fleet.CREW[id][0], GOLD)
		if id == 1:
			art.draw_texture_rect_region(Bus.TEX_DOG, Rect2(145, 63, 22, 17), Rect2(12 * frame, 0, 12, 9))
		else:
			art.draw_texture_rect_region(
				BusPassengers.SHEET, Rect2(150, 60, 16, 20), Rect2(8 * frame, Fleet.FACES[id] * 10, 8, 10)
			)
	var item: Array = Fleet.PARTS[row][draft[row]]
	var locked: bool = item[1] > GameState.rank_points()
	var state := (
		"RANK %d TO UNLOCK" % item[1]
		if locked
		else ("EQUIPPED" if GameState.kit[row] == draft[row] else "ENTER TO EQUIP")
	)
	_label(13, 226, state, Color.WHITE if pulse > 0 else (PINK if locked else TEAL))
	_label(13, 238, item[2].to_upper(), Color.WHITE)
	art.draw_rect(Rect2(0, 244, 480, 26), Color("#321d40"))
	_label(10, 261, "ESC BACK", Color.WHITE)
	_label(98, 261, "W/S ROW   A/D PART   ENTER FIT", TEAL)
	_label(355, 261, "T TEST TRACK", GOLD)


## The service bay: brick, a roller door, a tool board, shelves and a strip light.
func _draw_bay() -> void:
	var box := Rect2(10, 43, 245, 144)
	UiKit.plate(art, box, UiKit.METAL, Color("#2a1e3c"))
	for y in 18:  # brick courses
		for x in 17:
			var bx := 10.0 + x * 16 - (y % 2) * 8
			var r := Rect2(bx, 43 + y * 8, 15, 7).intersection(box)
			var n := fposmod(sin(x * 12.9 + y * 78.2) * 43758.5, 1.0)
			if r.has_area():
				art.draw_rect(r, Color("#3b2a4e").lerp(Color("#553a5c"), n * 0.6 + y * 0.02))
				art.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 0.85, 1, 0.07))
	for i in 14:  # roller door behind the bus
		art.draw_rect(Rect2(62, 60 + i * 9, 142, 9), Color("#4a4060") if i % 2 else Color("#443a5a"))
		art.draw_rect(Rect2(62, 60 + i * 9, 142, 1), Color("#6e6088"))
		art.draw_rect(Rect2(62, 68 + i * 9, 142, 1), Color("#2c2440"))
	for x in [58, 204]:
		art.draw_rect(Rect2(x, 56, 4, 130), Color("#231a32"))
		art.draw_rect(Rect2(x, 56, 1, 130), PINK)
	art.draw_rect(Rect2(58, 54, 150, 5), Color("#231a32"))
	# Tool board, left.
	art.draw_rect(Rect2(17, 74, 34, 40), Color("#6a4632"))
	art.draw_rect(Rect2(17, 74, 34, 1), Color("#a8744e"))
	for y in 6:
		for x in 5:
			art.draw_rect(Rect2(20 + x * 7, 77 + y * 6, 1, 1), Color("#3a2418"))
	var steel := Color("#c4bcd0")
	art.draw_rect(Rect2(22, 82, 2, 16), steel)  # spanner
	art.draw_rect(Rect2(20, 80, 2, 4), steel)
	art.draw_rect(Rect2(24, 80, 2, 4), steel)
	art.draw_rect(Rect2(32, 80, 8, 4), Color("#ff7a3a"))  # hammer
	art.draw_rect(Rect2(35, 84, 2, 14), Color("#c89a68"))
	art.draw_rect(Rect2(45, 80, 2, 8), TEAL)  # screwdriver
	art.draw_rect(Rect2(45, 88, 2, 10), steel)
	# Spare tyres, left floor.
	for k in 3:
		var c := Vector2(33, 178 - k * 11)
		art.draw_rect(Rect2(c.x - 17, c.y - 4, 34, 10), Color("#17121f"))
		art.draw_rect(Rect2(c.x - 15, c.y - 4, 30, 1), Color("#4e4460"))
		for t in 8:
			art.draw_rect(Rect2(c.x - 15 + t * 4, c.y, 2, 4), Color("#2c2438"))
	# Shelves, right.
	for y in [92, 122]:
		art.draw_rect(Rect2(213, y, 38, 3), Color("#8a5a48"))
		art.draw_rect(Rect2(213, y, 38, 1), Color("#c08a68"))
	for k in 4:
		var col: Color = [GOLD, PINK, TEAL, Color("#8a7cff")][k]
		art.draw_rect(Rect2(215 + k * 9, 82, 7, 10), col.darkened(0.25))
		art.draw_rect(Rect2(215 + k * 9, 82, 2, 10), col)
		art.draw_rect(Rect2(215 + k * 9, 85, 7, 3), Color("#f4ead8"))
	art.draw_rect(Rect2(215, 109, 16, 13), Color("#c03a3a"))
	art.draw_rect(Rect2(215, 113, 16, 1), Color("#701c28"))
	art.draw_rect(Rect2(220, 107, 6, 2), steel)
	art.draw_rect(Rect2(235, 106, 13, 16), Color("#a87a4a"))
	art.draw_rect(Rect2(240, 106, 3, 16), Color("#d8b078"))
	# Strip light and its cone.
	for x in [88, 176]:
		art.draw_rect(Rect2(x, 43, 1, 5), Color("#1c1027"))
	art.draw_colored_polygon(
		PackedVector2Array([Vector2(74, 51), Vector2(192, 51), Vector2(236, 186), Vector2(30, 186)]), Color(1, 0.9, 0.7, 0.07)
	)
	art.draw_rect(Rect2(70, 47, 126, 3), Color("#241a34"))
	art.draw_rect(Rect2(72, 50, 122, 2), Color("#fff0d0"))
	# Floor: hazard line, then the lift's edge.
	art.draw_rect(Rect2(10, 184, 245, 3), TEAL)
	art.draw_rect(Rect2(10, 187, 245, 7), Color("#1c1428"))
	for i in 16:
		art.draw_rect(Rect2(10 + i * 15, 189, 9, 4), GOLD if i % 2 else Color("#493448"))


func _draw_stats() -> void:
	var thrust := 0.62 + (0.30 if draft[2] == 2 else 0.0) + (0.08 if draft[4] == 2 else 0.0)
	var fuel_eff := 0.62 + (0.33 if draft[2] == 1 else 0.0)
	var grip := 0.58 + (0.37 if draft[4] == 1 else (0.24 if draft[4] == 2 else 0.0))
	var handling := 0.60 + (0.26 if draft[3] == 1 else (0.35 if draft[3] == 2 else 0.0))
	var stats := [
		["THRUST", thrust, 0.62, 13, 204],
		["GRIP", grip, 0.58, 139, 204],
		["FUEL", fuel_eff, 0.62, 13, 214],
		["CTRL", handling, 0.60, 139, 214],
	]
	for s in stats:
		var x: int = s[3]
		var y: int = s[4]
		_label(x, y, s[0], Color("#b899c7"))
		var bx := x + 54
		var bw := 60.0
		art.draw_rect(Rect2(bx, y - 6, bw, 5), Color("#261a36"))
		var base_w := roundf(bw * float(s[2]))
		var val_w := roundf(bw * float(s[1]))
		art.draw_rect(Rect2(bx, y - 6, base_w, 5), TEAL)
		if val_w > base_w:
			art.draw_rect(Rect2(bx + base_w, y - 6, val_w - base_w, 5), GOLD)


func help_topic() -> String:
	return "garage"
