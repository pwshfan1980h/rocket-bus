class_name Express
extends CanvasLayer
## Projection of a marked straight. Longitudinal movement, fuel and braking
## still come from the rigid bodies. Lane position only affects bonus rings.
const INK := Color("#180f2a")
const GOLD := Color("#ffcc25")
const CYAN := Color("#3afff4")
const HORIZON := 130.0
const LANES := [-1, 1, 0]
var level: Node
var road := Node2D.new()
var sky_color: Color
var mirror_color: Color
var coach := Sprite2D.new()
var section := -1
var lane := 0.0
var target := 0
var cab := false
var x := 0.0
var passed := {}
var entry := 0.0
var end := 0.0
var transition := 0.0
var exit_requested := false
var reward_time := 0.0


func _ready() -> void:
	layer = 6
	visible = false
	var sky := Backdrop.new().setup(level.def.biome, 0)
	sky_color = Color(sky.biome.sky[4]).lightened(0.32)
	mirror_color = Color(sky.biome.layers[-2].color)
	sky.front_view = true
	sky.route_length = level.world.terrain.finish_x
	add_child(sky)
	sky.set_weather(level.def.get("weather", ""))
	add_child(road)
	road.draw.connect(_paint)
	coach.texture = preload("res://assets/depot/rear.png")
	coach.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	coach.scale = Vector2(69, 67) / coach.texture.get_size()
	if GameState.kit[1] != 0:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://assets/shaders/custom_paint.gdshader")
		paint.set_shader_parameter("enamel", Fleet.COLORS[GameState.kit[1]])
		coach.material = paint
	road.add_child(coach)
	coach.draw.connect(_lamps)


func step(delta: float, distance: float) -> void:
	x = distance
	var found := -1
	for i in level.world.terrain.express.size():
		var bounds: Vector2 = level.world.terrain.express[i]
		if x >= bounds.x and x < bounds.y:
			found = i
			entry = bounds.x
			end = bounds.y
			break
	if found != section:
		section = found
		reward_time = 0.0
		target = 0
		lane = 0
		exit_requested = GameState.view_mode == 3
		cab = GameState.view_mode == 2 or (GameState.view_mode == 0 and section % 2 == 1)
	visible = found >= 0 and not exit_requested and not level.bus.airborne
	if not visible:
		return
	reward_time = maxf(0.0, reward_time - delta)
	lane = move_toward(lane, target, delta * 4.5)
	transition = clampf(minf(x - entry, end - x) / 95.0, 0, 1)
	for i in 3:
		var marker := entry + 620 + i * 560
		if x >= marker and not passed.has(marker):
			passed[marker] = true
			if absf(lane - LANES[i]) < 0.48:
				level.bonus += 350
				level.bus.fuel = minf(level.bus.fuel_capacity, level.bus.fuel + 12)
				Audio.play("fuel_pickup", -5, 1.0 + i * 0.12)
				reward_time = 0.72
	var lamp := pow(maxf(0.0, cos(x * TAU / 300.0)), 8.0)
	var ambient: Color = level.world.tint.color
	coach.modulate = ambient.lerp(Color.WHITE, 0.55).lerp(sky_color.lightened(0.5), lamp * 0.25)
	coach.modulate.a = transition
	coach.visible = not cab
	coach.position = _point(0, lane * 54) + Vector2(0, -31 + sin(x * 0.07) * 0.4)
	coach.rotation = (target - lane) * 0.09
	coach.queue_redraw()
	road.queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if section < 0 or not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.physical_keycode:
		KEY_V:
			if exit_requested:
				exit_requested = false
				cab = false
			elif cab:
				exit_requested = true
			else:
				cab = true
		KEY_Q:
			target = maxi(-1, target - 1)
		KEY_E:
			target = mini(1, target + 1)
		_:
			return
	get_viewport().set_input_as_handled()


func _point(z: float, side: float, height := 0.0) -> Vector2:
	var k := 180.0 / (z + (84.0 if cab else 155.0))
	var curve := sin((x + z) * 0.0025) - sin(x * 0.0025)
	return Vector2(
		240 + (side - lane * (54 if cab else 18) + curve * 45) * k, HORIZON + ((30 if cab else 92) - height) * k
	)


func _strip(z: float, a: float, b: float, color: Color) -> void:
	road.draw_colored_polygon(
		PackedVector2Array([_point(z, a), _point(z, b), _point(z + 30, b), _point(z + 30, a)]), color
	)


func _paint() -> void:
	var biome := Biomes.get_biome(level.def.biome)
	var dirt := Color(biome.ground.body[0]).lerp(Color(biome.layers[-1].color), 0.35)
	var pavement := Color(biome.ground.surface.road).lerp(INK, 0.44)
	var edge := Color(biome.ground.surface.get("glow", "#ff4e6d"))
	var haze := Color(biome.layers[-2].color)
	road.draw_rect(Rect2(0, HORIZON, 480, 270 - HORIZON), haze)
	for i in range(54, -3, -1):
		var z := i * 30.0 - fposmod(x, 30.0)
		if z < (-54 if cab else -85):
			continue
		var band := floori((x + z + 1) / 30)
		var light := band % 4 < 2
		var fade := clampf(z / 1700.0, 0, 1)
		var verge := dirt.lerp(haze, fade)
		var asphalt := pavement.lerp(haze, fade * 0.55)
		_strip(z, -2800, 2800, verge if light else verge.darkened(0.07))
		_strip(z, -98, 98, asphalt if light else asphalt.lightened(0.03))
		for s in [-1, 1]:
			var patch: int = (band * 37 + 71 * s) % 175 + 126
			_strip(z, patch * s, (patch + 11) * s, verge.lightened(0.12))
			_strip(z, 98 * s, 105 * s, verge.darkened(0.34))
			for rut in [14, 41, 69]:
				_strip(z, (rut - 2) * s, (rut + 2) * s, asphalt.darkened(0.095))
			_strip(z, 90 * s, 98 * s, edge if light else Color("#fff0ca"))
			_strip(z, 85 * s, 87 * s, GOLD)
			if band % 4 == 0:
				_strip(z, 26 * s, 29 * s, Color("#fff1d8"))
	# Draw objects after the ground so the next strip cannot cut off their bases.
	for i in range(54, -3, -1):
		var z := i * 30.0 - fposmod(x, 30.0)
		if z < (-54 if cab else -85):
			continue
		var band := floori((x + z + 1) / 30)
		for s in [-1, 1]:
			if band % 7 == 0:
				_verge(z, s, band, biome.fg)
			if band % 3 == 0:
				var shrub := _point(z, s * (118 + (band * 17) % 144))
				var w := (shrub.y - HORIZON) * 0.14
				road.draw_rect(Rect2(shrub.x - w, shrub.y - w * 0.46, w * 2, w * 0.52), dirt.darkened(0.46))
				road.draw_rect(Rect2(shrub.x - w * 0.6, shrub.y - w * 0.69, w, w * 0.25), dirt.lightened(0.27))
			if band % 5 == 0:
				var p := _point(z, s * 115)
				var k := p.y - HORIZON
				road.draw_line(p, _point(z, s * 115, 40), INK, maxf(k * 0.07, 1))
				road.draw_line(_point(z, s * 115, 31), _point(z, s * 115, 40), GOLD, maxf(1, k * 0.07))
				if band % 10 == 0:
					var top := _point(z, s * 142, 100)
					road.draw_line(_point(z, s * 142), top, INK, maxf(1, k * 0.06))
					road.draw_line(top, _point(z, s * 107, 100), INK, maxf(1, k * 0.06))
					road.draw_line(_point(z, s * 125, 98), _point(z, s * 107, 98), CYAN, maxf(1, k * 0.04))
	for i in range(2, -1, -1):
		var z := entry + 620 + i * 560 - x
		if z < 0 or z > 1500:
			continue
		var p := _point(z, LANES[i] * 54, 26)
		var r := p.distance_to(_point(z, LANES[i] * 54, 48))
		road.draw_arc(p, r, 0, TAU, 20, INK, maxf(2, r * 0.36))
		road.draw_arc(p, r, 0, TAU, 20, GOLD, maxf(1, r * 0.22))
		road.draw_circle(p, r * 0.31, CYAN)
	if cab:
		_cockpit()
	else:
		_rear()
	road.draw_rect(Rect2(108, 46, 264, 15), Color("#160e27ed"))
	var label := ("CAB" if cab else "CHASE") + "   Q/E LANES   V VIEW"
	if reward_time > 0:
		label = "RING  +350    +12 FUEL"
	road.draw_string(
		PixelFont.get_font(),
		Vector2(112, 57),
		label,
		HORIZONTAL_ALIGNMENT_CENTER,
		256,
		8,
		GOLD if reward_time > 0 else CYAN
	)
	if transition < 1:
		road.draw_rect(Rect2(0, 0, 480, 270), Color(0.09, 0.04, 0.14, 1 - transition))


func _rear() -> void:
	var p := _point(0, lane * 54)
	road.draw_rect(Rect2(p.x - 35, p.y - 3, 70, 6), Color("#160c25a0"))


func _lamps() -> void:
	coach.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE / coach.scale)
	coach.draw_rect(Rect2(2, -9, 13, 8), Color("#164055"))
	coach.draw_texture_rect_region(BusPassengers.SHEET, Rect2(5, -10, 8, 10), Rect2(8, 10, 8, 10))
	for s in [-1, 1]:
		var pane := Vector2(s * 9, -6)
		var shine := fposmod(x * 0.042 + s * 8, 25.0) - 12
		coach.draw_rect(Rect2(pane - Vector2(7, 4), Vector2(14, 9)), Color(sky_color, 0.22))
		if absf(shine) < 5.0:
			coach.draw_line(pane + Vector2(shine + 2, -4), pane + Vector2(shine - 2, 4), Color("#dbfff581"), 2)
		if level.bus.braking:
			coach.draw_circle(Vector2(s * 20, 5), 4, Color("#ff3f2a"))
		if level.bus.rocket_firing:
			coach.draw_line(Vector2(s * 8, 16), Vector2(s * 13, 42 + sin(x) * 3), Fleet.JETS[GameState.kit[2]], 10)
			coach.draw_line(Vector2(s * 8, 16), Vector2(s * 13, 38), Color.WHITE, 5)


func _cockpit() -> void:
	var beam := fposmod(x * 0.13, 600.0) - 60
	for offset in [0, 17]:
		road.draw_line(
			Vector2(beam + offset, 46),
			Vector2(beam + offset - 65, 223),
			Color(sky_color, 0.09),
			10 if offset == 0 else 3
		)
	road.draw_rect(Rect2(0, 228, 480, 42), INK)
	road.draw_rect(Rect2(0, 223, 480, 6), GOLD)
	for s in [-1, 1]:
		var a := Vector2(240 + 225 * s, 0)
		road.draw_line(a, Vector2(240 + 210 * s, 226), INK, 26)
		road.draw_line(a, Vector2(240 + 210 * s, 226), GOLD, 12)
		road.draw_rect(Rect2(240 + 185 * s - 18, 124, 36, 46), INK)
		var mirror := Vector2(240 + 185 * s, 127)
		road.draw_rect(Rect2(mirror - Vector2(15, 0), Vector2(30, 40)), sky_color)
		road.draw_rect(Rect2(mirror + Vector2(-15, 13), Vector2(30, 27)), mirror_color)
		var edge := mirror + Vector2(lane * 3, 13)
		road.draw_line(edge, mirror + Vector2(-11 * s, 40), Color("#ffeab2"), 2)
		for i in 4:
			var t := fposmod(i * 0.25 - x / 360.0, 1.0)
			var p := edge + Vector2(s * (3 + t * 9), t * t * 25)
			road.draw_line(p, p - Vector2(0, 8 * t), INK, 1 + t)
		road.draw_line(mirror + Vector2(-13, 11), mirror + Vector2(-6, 1), Color("#fff8e785"), 3)
	for i in 4:
		road.draw_rect(Rect2(52 + i * 26, 236, 21, 15), Color("#3e2944"))
		road.draw_rect(Rect2(55 + i * 26, 238, 15, 4), CYAN if i < 2 else Color("#f9597a"))
		road.draw_rect(Rect2(58 + i * 26, 245, 9, 2), INK)
	for px in [162, 322]:
		var origin := Vector2(px, 249)
		road.draw_circle(origin, 18, Color("#7b5b67"))
		road.draw_circle(origin, 15, Color("#241831"))
		for k in 9:
			road.draw_circle(origin + Vector2.from_angle(PI + k * 0.39) * 12, 1, GOLD)
		var ratio: float = level.bus.fuel_ratio() if px > 200 else clampf(absf(level.bus.get_speed()) / 800, 0, 1)
		road.draw_line(origin, origin + Vector2.from_angle(PI + PI * ratio) * 11, Color("#ff354e"), 2)
	for s in [-1, 1]:
		var a := Vector2(240 + s * 123, 222)
		road.draw_line(a, a + Vector2(-58 * s, -11), INK, 3)
		road.draw_line(a + Vector2(-93 * s, -16), a + Vector2(-37 * s, -9), INK, 3)
	var c := Vector2(240, 262)
	road.draw_circle(c, 57, INK, false, 12)
	road.draw_circle(c, 57, Color("#78526d"), false, 3)
	for i in 3:
		road.draw_line(c, c + Vector2(56, 0).rotated(i * TAU / 3 + lane * 0.45), Color("#523851"), 9)
	road.draw_circle(c, 14, GOLD)


func _verge(z: float, side: int, index: int, style: String) -> void:
	var base := _point(z, side * (165 + index % 5 * 12))
	var scale_factor := 180 / (z + (84 if cab else 155))
	var shade := Color("#431e42")
	road.draw_set_transform(base, 0, Vector2(side, 1) * scale_factor)
	road.draw_rect(Rect2(-18, -3, 70, 4), Color(0.15, 0.05, 0.2, 0.45))
	match style:
		"cactus":
			road.draw_rect(Rect2(-6, -77, 12, 77), shade)
			road.draw_rect(Rect2(-6, -77, 3, 77), Color("#dd7861"))
			road.draw_rect(Rect2(3, -38, 19, 9), shade)
			road.draw_rect(Rect2(15, -59, 8, 26), shade)
			road.draw_rect(Rect2(-24, -25, 22, 8), shade)
			road.draw_rect(Rect2(-24, -46, 8, 25), shade)
		"pine", "snowpine", "jungle":
			road.draw_rect(Rect2(-5, -82, 10, 82), shade)
			for k in 3:
				var at := Vector2(0, -18 - k * 23)
				var leaf := Color("#aaeafa") if style == "snowpine" and k == 2 else Color("#125057")
				road.draw_colored_polygon(
					PackedVector2Array([at - Vector2(38, 0), at + Vector2(38, 0), at - Vector2(0, 54)]), leaf
				)
		_:
			road.draw_colored_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(-3, -57), Vector2(28, 0)]), shade)
			road.draw_line(Vector2(-24, 0), Vector2(-3, -57), Color("#ff6556") if style == "spire" else CYAN, 3)
	road.draw_set_transform(Vector2.ZERO)
