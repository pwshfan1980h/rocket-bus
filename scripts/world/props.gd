class_name Props
extends Node2D
## Roadside scenery near the camera (cacti, trees, rocks...), plus the few props
## that need nodes: warning-sign blinkers, streetlights and the finish bus stop.
## `perches` lists spots where birds can sit (sign tops, tree tops, posts).

const LIGHT_TEX := preload("res://assets/sprites/light_radial.png")
const REDRAW_STEP := 200.0  ## props are drawn this far past the view, twice over, so redraws are rare

var bus: Bus
var terrain: Terrain
var biome: Dictionary  ## the world of whatever is being drawn (Road Trip mixes two at a border)
var span := Vector2(-360, INF)  ## the stretch of road this instance dresses
var perches: Array[Vector2] = []
var trees: Array[Vector2] = []  # canopy centers (leaf bursts)
var _items: Array[Dictionary] = []
var _blinkers: Array[PointLight2D] = []
var _time := 0.0
var _drawn_x := INF  # what the last redraw covered: its centre and half-width
var _drawn_half := 0.0
var _sways := false
var _at := 0.0  # world x of the prop being drawn, to vary it


func setup(t: Terrain) -> Props:
	terrain = t
	biome = t.biome
	return self


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(terrain.end_x) + hash(biome.title) + int(maxf(0, span.x))
	_sways = biome.get("floating", false)
	var x := span.x
	var end := minf(span.y, terrain.end_x - 40)
	while x < end:
		x += rng.randf_range(40, 110)
		var y := terrain.ground_y(x)
		if is_nan(y) or _near_gap_or_sign(x):
			continue
		if terrain.looks.size() > 1:
			biome = terrain.biome_at(x, rng.randf())
			_sways = _sways or biome.get("floating", false)
		var kind: String = biome.decor[rng.randi() % biome.decor.size()]
		_place(kind, Vector2(x, y), rng)
	for s in terrain.signs:
		var y := terrain.ground_y(s.x) if _mine(s.x) else NAN
		if not is_nan(y):
			_add_warning_sign(Vector2(s.x, y))
	for a in terrain.advice:
		var y := terrain.ground_y(a.x) if _mine(a.x) else NAN
		if not is_nan(y):
			_items.append({"kind": "advice", "at": Vector2(a.x, y), "s": 1.0, "flip": false, "v": a.y, "biome": biome})
	for cx in terrain.checkpoints:
		var cy := terrain.surface_y(cx) if _mine(cx) else NAN
		if not is_nan(cy):
			_items.append({"kind": "checkpoint", "at": Vector2(cx, cy), "s": 1.0, "flip": false, "biome": biome})
			perches.append(Vector2(cx - 18, cy - 40))
	if terrain.finish_x > 0 and _mine(terrain.finish_x):
		_add_bus_stop(Vector2(terrain.finish_x, terrain.surface_y(terrain.finish_x)))


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(bus) and bus.rocket_firing and not bus.is_crashed:
		_break_props()
	var moved := absf(_view_x() - _drawn_x)
	if _sways or moved + _view_half() > _drawn_half - REDRAW_STEP * 0.5:
		queue_redraw()  # alien plants sway every frame; elsewhere, only as new ground comes up
	for i in _blinkers.size():
		_blinkers[i].energy = 1.2 if fmod(_time + i * 0.3, 1.0) < 0.5 else 0.15


func _view_x() -> float:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position().x if cam else 0.0


## Half the visible width in world px, plus room for the widest prop.
func _view_half() -> float:
	var cam := get_viewport().get_camera_2d()
	return 240.0 / (cam.zoom.x if cam else 0.5) + 60.0


func _mine(x: float) -> bool:
	return x >= span.x and x < span.y


func _near_gap_or_sign(x: float) -> bool:
	var g := terrain.next_gap(x - 30)
	if not g.is_empty() and x > g.x0 - 30:
		return true
	for a in terrain.advice:
		if absf(x - a.x) < 24:
			return true
	for s in terrain.signs:
		if absf(x - s.x) < 24:
			return true
	return absf(x - terrain.finish_x) < 70


func _place(kind: String, at: Vector2, rng: RandomNumberGenerator) -> void:
	var item := {"kind": kind, "at": at, "s": rng.randf_range(0.8, 1.25), "flip": rng.randf() < 0.5, "biome": biome}
	_items.append(item)
	match kind:
		"post":
			perches.append(at + Vector2(0, -12))
		"bigtree":
			perches.append(at + Vector2(rng.randf_range(-10, 10), -70 * item.s))
			trees.append(at + Vector2(0, -60 * item.s))
		"pine", "snowpine", "deadtree":
			perches.append(at + Vector2(0, -48 * item.s))
			trees.append(at + Vector2(0, -30 * item.s))
		"cactus":
			perches.append(at + Vector2(0, -34 * item.s))
		"streetlight":
			perches.append(at + Vector2(6, -76))
			var l := PointLight2D.new()
			l.texture = LIGHT_TEX
			l.position = at + Vector2(10, -70)
			l.color = Color(1, 0.65, 0.35)
			l.energy = 1.0
			l.texture_scale = 2.4
			add_child(l)


func _add_warning_sign(at: Vector2) -> void:
	_items.append({"kind": "warn", "at": at, "s": 1.0, "flip": false, "biome": biome})
	perches.append(at + Vector2(0, -36))
	perches.append(at + Vector2(-5, -36))
	var l := PointLight2D.new()
	l.texture = LIGHT_TEX
	l.position = at + Vector2(0, -38)
	l.color = Color(1, 0.6, 0.1)
	l.texture_scale = 0.9
	add_child(l)
	_blinkers.append(l)


func _add_bus_stop(at: Vector2) -> void:
	_items.append({"kind": "busstop", "at": at, "s": 1.0, "flip": false, "biome": biome})
	perches.append(at + Vector2(-24, -44))
	var l := PointLight2D.new()
	l.texture = LIGHT_TEX
	l.position = at + Vector2(-20, -40)
	l.color = Color(1, 0.95, 0.8)
	l.energy = 1.3
	l.texture_scale = 2.0
	add_child(l)


func _draw() -> void:
	_drawn_x = _view_x()
	_drawn_half = _view_half() + REDRAW_STEP * 2.0
	for it in _items:
		if absf(it.at.x - _drawn_x) > _drawn_half:
			continue
		biome = it.biome
		_at = it.at.x
		# Drawn around the prop's own origin: thin shapes fall apart at Road Trip coordinates.
		var p := Vector2(0, 1)
		draw_set_transform(it.at)
		if it.kind == "guardrail":
			p += it.at
			draw_set_transform(Vector2.ZERO)
		var s: float = it.s
		var f := -1.0 if it.flip else 1.0
		if it.kind not in ["guardrail", "busstop", "checkpoint"]:
			var half := 6.0 * s  # everything sits in its own contact shadow
			_r(p.x - half, p.y - 1, half * 2, 1, Color(0.05, 0.02, 0.1, 0.4))
			_r(p.x - half * 0.7, p.y, half * 1.4, 1, Color(0.05, 0.02, 0.1, 0.4))
		match it.kind:
			"cactus": _cactus(p, s, f)
			"agave": _agave(p, s)
			"mushroom": _mushroom(p, s)
			"boulder": _rock(p, s * 1.9)
			"icespike": _icespike(p, s)
			"vent": _vent(p, s)
			"solar": _solar(p, f)
			"planter": _planter(p)
			"rock": _rock(p, s)
			"skull": _skull(p, f)
			"post": _post(p)
			"fern": _fern(p, s)
			"bigtree": _bigtree(p, s, f)
			"pine": _pine(p, s, false)
			"snowpine": _pine(p, s, true)
			"snowman": _snowman(p, f)
			"deadtree": _deadtree(p, s, f)
			"guardrail": _guardrail(p)
			"streetlight": _streetlight(p)
			"palm": _palm(p, s, f)
			"hydrant": _hydrant(p)
			"bin": _bin(p)
			"newsbox": _newsbox(p)
			"warn": _warn(p)
			"advice": _advice(p, it.v)
			"checkpoint": _checkpoint(p)
			"alienplant": _alienplant(p, s)
			"crystal": _crystal(p, s)
			"stalk": _stalk(p, s, f)
			"moonrock": _rock(p, s * 0.8)
			"flag": _flag(p)
			"lander": _lander(p, f)
			"dish": _dish(p, f)
			"busstop": _busstop(p)


# --- Pixel-art painters -------------------------------------------------------

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(roundf(x), roundf(y), roundf(w), roundf(h)), c)


func _cactus(p: Vector2, s: float, f: float) -> void:
	var g := Color("#3a8a4a")
	var d := Color("#24603a")
	var h := 30 * s
	_r(p.x - 3, p.y - h, 6, h, g)
	_r(p.x - 1, p.y - h, 1, h, d)
	_r(p.x - 2, p.y - h - 1, 4, 1, g)
	_r(p.x + 3 * f - (5 if f < 0 else 0), p.y - h * 0.55, 5, 3, g)  # arm out
	_r(p.x + 6 * f - (3 if f < 0 else 0), p.y - h * 0.85, 3, h * 0.33, g)  # arm up
	_r(p.x - 3 * f - (4 if f > 0 else 0), p.y - h * 0.4, 4, 3, g)
	_r(p.x - 6 * f - (3 if f > 0 else 0), p.y - h * 0.62, 3, h * 0.24, g)
	_r(p.x - 3, p.y - h, 1, h, Color("#c7e46c"))
	_r(p.x + 2, p.y - h, 1, h, d)
	for k in 5:
		_r(p.x + 1, p.y - h + 4 + 4 * k, 1, 1, Color("#fcf985"))
	_r(p.x - 1, p.y - h - 3, 4, 3, Color("#ff3982"))
	_r(p.x, p.y - h - 4, 2, 2, Color("#ffd789"))


## Faceted stone, built in rows: lit crown, mid face, shaded flank, a crack and grit.
func _rock(p: Vector2, s: float) -> void:
	var c := Color(biome.ground.body[2]).darkened(0.12)
	var w := 14 * s
	var rows := int(9 * s)
	for i in rows:
		var t := float(i + 1) / rows
		var half := w * 0.5 * (0.45 + 0.55 * sqrt(t))
		var skew := roundf(sin(i * 1.9 + _at) * 0.8)
		var y := p.y - rows + i
		_r(p.x - half + skew, y, half * 2, 1, c)
		_r(p.x - half + skew, y, half * (0.9 - t * 0.5), 1, c.lightened(0.24))
		_r(p.x + half * (0.3 + 0.2 * t) + skew, y, half * (0.7 - 0.2 * t), 1, c.darkened(0.3))
	_r(p.x - w * 0.2, p.y - rows, w * 0.4, 1, c.lightened(0.45))
	for i in int(rows * 0.6):
		_r(p.x + w * 0.08 + roundf(sin(i * 0.9) * 1.2), p.y - rows * 0.7 + i, 1, 1, c.darkened(0.48))
	_r(p.x + w * 0.5 + 1, p.y - 2, 2, 2, c.darkened(0.15))
	_r(p.x - w * 0.5 - 4, p.y - 1, 2, 1, c)


func _skull(p: Vector2, f: float) -> void:
	var b := Color("#f0e8d8")
	var d := Color("#b8a48c")
	_r(p.x - 4, p.y - 9, 8, 5, b)  # brow
	_r(p.x - 3, p.y - 4, 6, 3, b)
	_r(p.x - 2, p.y - 1, 4, 1, d)  # muzzle
	_r(p.x + (1 if f > 0 else -4), p.y - 8, 3, 6, d)
	for k in [-1, 1]:  # horns, curling up
		_r(p.x + k * 6 - 1.5, p.y - 9, 3, 2, b)
		_r(p.x + k * 8 - 1, p.y - 11, 2, 3, b)
		_r(p.x + k * 9 - 0.5, p.y - 13, 1, 2, d)
		_r(p.x + k * 2 - 1, p.y - 7, 2, 2, Color("#2a1420"))
	_r(p.x - 1, p.y - 3, 1, 1, Color("#2a1420"))
	_r(p.x + 1, p.y - 3, 1, 1, Color("#2a1420"))


func _post(p: Vector2) -> void:
	_r(p.x - 2, p.y - 14, 4, 14, Color("#3a3040"))
	_r(p.x - 1, p.y - 13, 2, 13, Color("#e8e4ec"))
	_r(p.x + 1, p.y - 13, 1, 13, Color("#a8a0b4"))
	_r(p.x - 1, p.y - 11, 3, 3, Color("#ff5030"))
	_r(p.x - 1, p.y - 11, 1, 1, Color("#ffc0a0"))


func _fern(p: Vector2, s: float) -> void:
	var g := Color("#3a9a4a")
	for k in 7:
		var a := -PI / 2 + (k - 3) * 0.4
		var prev := p
		for i in range(1, 7):  # each frond arcs over, with leaflets both sides
			var t := i / 6.0
			var at := p + Vector2(cos(a), sin(a)) * 17 * s * t + Vector2(0, 7 * t * t * absf(k - 3) * 0.4)
			draw_line(prev, at, g.darkened(0.25), 1.0)
			var leaf := 4.0 * (1.0 - t * 0.6) * s
			var side := (at - prev).normalized().orthogonal() * leaf
			draw_line(at, at + side, g.lightened(0.18), 1.0)
			draw_line(at, at - side, g if k % 2 else g.darkened(0.12), 1.0)
			prev = at


func _bigtree(p: Vector2, s: float, f: float) -> void:
	var trunk := Color("#5a3a24")
	var leaf := Color("#2a7a3a")
	var leaf_l := Color("#4aa048")
	var h := 62 * s
	_r(p.x - 3, p.y - h, 6, h, trunk)
	_r(p.x - 5, p.y - 4, 10, 4, trunk)  # roots
	for c in [Vector3(0, -h - 8, 18), Vector3(-14 * f, -h + 2, 13), Vector3(14 * f, -h, 14), Vector3(4 * f, -h - 18, 12)]:
		var center := p + Vector2(c.x, c.y)
		draw_circle(center, c.z * s, Color("#12433a"))
		for i in 10:
			var angle := PI + i * PI / 10.0
			var tip: Vector2 = center + Vector2.from_angle(angle) * c.z * s * 0.73
			draw_circle(tip, c.z * s * 0.38, leaf if i > 6 else leaf_l)
			_r(tip.x - 3, tip.y - 4, 5, 2, Color("#8fd540"))
			_r(tip.x, tip.y + 2, 4, 2, Color("#1a623e"))
	for k in 3:  # vines
		var vx := p.x + (k - 1) * 12 * s
		draw_line(Vector2(vx, p.y - h + 4), Vector2(vx + 2, p.y - h + 24 + k * 6), Color("#3a8a3a"), 1.0)


func _pine(p: Vector2, s: float, snowy: bool) -> void:
	var g := Color("#1e5a3a") if not snowy else Color("#2a5048")
	_r(p.x - 1, p.y - 8, 3, 8, Color("#4a3020"))
	for k in 4:
		var w := (18 - k * 4) * s
		var y := p.y - 8 - k * 10 * s
		var pts := PackedVector2Array([Vector2(p.x - w, y), Vector2(p.x + w, y), Vector2(p.x, y - 16 * s)])
		draw_colored_polygon(pts, g)
		draw_colored_polygon(PackedVector2Array([pts[0], pts[2], Vector2(p.x + 1, y - 3)]), Color("#38857b"))
		for i in 7:
			var bx := p.x - w + i * w * 0.28
			_r(bx, y - 2, 3, 2 + (i * 3 + k) % 5, Color("#afd9fd") if snowy else g)
		if snowy:
			draw_colored_polygon(PackedVector2Array([Vector2(p.x - w * 0.45, y - 9 * s), Vector2(p.x + w * 0.45, y - 9 * s),
					Vector2(p.x, y - 16 * s)]), Color("#f0f6ff"))
			_r(p.x - w, y - 1, w * 2, 1, Color("#e8f0ff"))


func _snowman(p: Vector2, f: float) -> void:
	for ball in [Vector2(6, 6), Vector2(16, 4.5), Vector2(24, 3.5)]:
		var c := p - Vector2(0, ball.x)
		draw_circle(c, ball.y, Color("#a8bce0"))
		draw_circle(c - Vector2(0.8, 0.8), ball.y - 0.8, Color("#f4f8ff"))
	var hat := Color("#20202a")
	_r(p.x - 3, p.y - 33, 6, 6, hat)
	_r(p.x - 5, p.y - 28, 10, 1, hat)
	_r(p.x - 3, p.y - 29, 6, 1, Color("#d03040"))
	_r(p.x - 2, p.y - 25, 1, 1, hat)
	_r(p.x + 1, p.y - 25, 1, 1, hat)
	_r(p.x + 1 * f - (4 if f < 0 else 0), p.y - 23, 4, 1, Color("#ff8a20"))
	for k in 3:  # buttons
		_r(p.x, p.y - 17 + k * 4, 1, 1, hat)
	for k in [-1, 1]:
		draw_line(p + Vector2(k * 4, -16), p + Vector2(k * 11, -20), Color("#5a3a24"), 1.0)
		draw_line(p + Vector2(k * 9, -19), p + Vector2(k * 11, -23), Color("#5a3a24"), 1.0)
	_r(p.x - 4, p.y - 21, 8, 2, Color("#d03040"))  # scarf
	_r(p.x + 2 * f, p.y - 20, 2, 6, Color("#a82038"))


func _deadtree(p: Vector2, s: float, f: float) -> void:
	var c := Color("#1a1216")
	var lit := Color("#6a3a30")
	var h := 44 * s
	for i in int(h):  # a trunk that tapers and leans
		var t := i / h
		var w := roundf(lerpf(5, 1.5, t))
		var x := p.x + roundf(sin(t * 4.0) * 2.0 * f)
		_r(x - w / 2, p.y - i, w, 1, c)
		_r(x + w / 2 - 1, p.y - i, 1, 1, lit)
	for b in [[0.4, -1.0, 11.0], [0.58, 1.0, 14.0], [0.74, -1.0, 8.0], [0.86, 1.0, 6.0]]:
		var from := p + Vector2(sin(b[0] * 4.0) * 2.0 * f, -h * b[0])
		var to := from + Vector2(b[1] * f * b[2], -b[2] * 0.7) * s
		draw_line(from, to, c, 2.0)
		for k in [0.45, 0.75, 1.0]:
			var at := from.lerp(to, k)
			draw_line(at, at + Vector2(b[1] * f * 2, -5) * s, c, 1.0)
		draw_line(from.lerp(to, 0.3) - Vector2(0, 1), to - Vector2(0, 1), lit, 1.0)
	for k in [-1, 1]:
		draw_line(p + Vector2(0, -3), p + Vector2(k * 7, 0), c, 2.0)


func _guardrail(p: Vector2) -> void:
	var y := terrain.ground_y(p.x + 50)
	if is_nan(y):
		return
	var end := Vector2(p.x + 50, y + 1)
	for k in 3:
		var q := p.lerp(end, k / 2.0)
		_r(q.x - 1, q.y - 9, 2, 9, Color("#8a8a96"))
	draw_line(p + Vector2(0, -7), end + Vector2(0, -7), Color("#c8c8d4"), 2.0)


func _streetlight(p: Vector2) -> void:
	var ink := Color("#241f30")
	var lit := Color("#6a6280")
	_r(p.x - 3, p.y - 6, 6, 6, ink)  # plinth
	_r(p.x - 2, p.y - 8, 4, 2, ink)
	_r(p.x - 1, p.y - 74, 3, 68, ink)
	_r(p.x + 1, p.y - 73, 1, 66, lit)
	_r(p.x - 2, p.y - 40, 5, 2, ink)  # collar
	for i in 14:  # a curved arm
		_r(p.x + i, p.y - 74 - roundf(sin(i / 13.0 * PI * 0.6) * 3.0), 1, 2, ink)
	_r(p.x + 6, p.y - 76, 11, 3, ink)
	_r(p.x + 7, p.y - 77, 8, 1, lit)
	_r(p.x + 7, p.y - 73, 9, 2, Color("#ffeca8"))
	_r(p.x + 9, p.y - 71, 5, 1, Color("#fff8dc"))
	_r(p.x + 3, p.y - 38, 7, 12, Color("#c03a68"))  # a pole banner
	_r(p.x + 3, p.y - 34, 7, 2, Color("#ffcc26"))
	_r(p.x + 5, p.y - 26, 3, 1, Color("#c03a68"))


func _palm(p: Vector2, s: float, f: float) -> void:
	var top := p
	for i in int(44 * s):
		top = p + Vector2(8 * s * f * pow(i / (44.0 * s), 2), -i)
		_r(top.x, top.y, 2, 1, Color("#6a4a30"))
	for a in [-2.6, -2.1, -1.2, -0.5, 0.1]:
		for r in range(1, int(16 * s)):
			_r(top.x + cos(a) * r, top.y + sin(a) * r * 0.6 + r * r * 0.03, 2, 1, Color("#2a7a3a"))


func _hydrant(p: Vector2) -> void:
	var c := Color("#d8303a")
	_r(p.x - 4, p.y - 2, 9, 2, c.darkened(0.35))
	_r(p.x - 2, p.y - 10, 5, 9, c)
	_r(p.x - 2, p.y - 10, 1, 9, c.lightened(0.35))
	_r(p.x + 2, p.y - 10, 1, 9, c.darkened(0.3))
	_r(p.x - 4, p.y - 7, 9, 3, c)
	_r(p.x - 4, p.y - 7, 1, 3, Color("#e8d8a0"))
	_r(p.x + 4, p.y - 7, 1, 3, Color("#a89868"))
	_r(p.x - 3, p.y - 11, 7, 1, c.darkened(0.2))
	_r(p.x - 1, p.y - 13, 3, 2, c.lightened(0.15))


func _bin(p: Vector2) -> void:
	var c := Color("#3a5a4a")
	_r(p.x - 4, p.y - 11, 9, 11, c)
	for k in 4:
		_r(p.x - 3 + k * 2, p.y - 9, 1, 8, c.darkened(0.35))
	_r(p.x - 4, p.y - 11, 1, 11, c.lightened(0.25))
	_r(p.x - 5, p.y - 13, 11, 2, c.lightened(0.15))
	_r(p.x - 3, p.y - 14, 7, 1, c)
	_r(p.x - 1, p.y - 7, 3, 3, Color("#d8e8d0"))
	_r(p.x + 6, p.y - 2, 2, 2, Color("#c8b890"))  # a missed cup


func _newsbox(p: Vector2) -> void:
	var c := Color("#2a5ad8")
	_r(p.x - 5, p.y - 15, 10, 13, c)
	_r(p.x - 5, p.y - 15, 10, 1, c.lightened(0.4))
	_r(p.x + 4, p.y - 15, 1, 13, c.darkened(0.35))
	_r(p.x - 3, p.y - 12, 6, 5, Color("#f0ead8"))
	_r(p.x - 2, p.y - 11, 4, 1, Color("#3a3040"))
	_r(p.x - 2, p.y - 9, 2, 2, Color("#c03a68"))
	_r(p.x + 1, p.y - 9, 1, 1, Color("#8a8290"))
	_r(p.x - 3, p.y - 5, 6, 1, Color("#ffcc26"))
	_r(p.x - 4, p.y - 2, 2, 2, Color("#2e2a3a"))
	_r(p.x + 2, p.y - 2, 2, 2, Color("#2e2a3a"))


func _alienplant(p: Vector2, s: float) -> void:
	var glow := 0.7 + 0.3 * sin(_time * 2.0 + _at)
	var stem := Color("#3a6a4a")
	var sway := sin(_time * 1.1 + _at) * 1.5
	for k in [-1, 0, 1]:
		var tall := (17.0 if k == 0 else 10.0) * s
		var tip := p + Vector2(k * 7 * s + sway, -tall)
		var bend := p + Vector2(k * 7 * s, -tall * 0.35)
		draw_polyline(PackedVector2Array([p, bend, tip]), stem, 2.0)
		draw_line(bend, tip, stem.lightened(0.3), 1.0)
		var r := (4.5 if k == 0 else 2.8) * s
		draw_circle(tip, r + 2.5, Color(0.45, 1.0, 0.75, 0.14 * glow))
		draw_circle(tip, r, Color(0.2, 0.62, 0.5))
		draw_circle(tip - Vector2(0.5, 0.5), r * 0.75, Color(0.45, 1.0, 0.75, glow))
		draw_circle(tip - Vector2(1, 1), r * 0.35, Color(0.92, 1.0, 0.94, glow))
	for k in 4:  # broad leaves at the foot
		var a := PI + 0.35 + k * 0.8
		draw_line(p, p + Vector2(cos(a) * 8, sin(a) * 4) * s, Color("#7a50c8"), 2.0)


func _crystal(p: Vector2, s: float) -> void:
	var c := Color("#b070ff")
	draw_circle(p - Vector2(0, 8 * s), 13 * s, Color(c, 0.1))
	for k in 5:
		var h: float = [10.0, 17.0, 24.0, 15.0, 8.0][k] * s
		var x := p.x + (k - 2) * 4 * s
		var lean := (k - 2) * 2.5 * s
		var w := 2.6 * s
		var tip := Vector2(x + lean, p.y - h)
		var neck := Vector2(x + lean * 0.75, p.y - h * 0.76)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w, p.y), neck - Vector2(w, 0), tip, neck + Vector2(w * 0.2, 0),
				Vector2(x + w * 0.2, p.y)]), c.lightened(0.28))
		draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.2, p.y), neck + Vector2(w * 0.2, 0), tip, neck + Vector2(w, 0),
				Vector2(x + w, p.y)]), c.darkened(0.25))
		draw_line(neck - Vector2(w, 0), tip, Color("#f0e0ff"), 1.0)


func _stalk(p: Vector2, s: float, f: float) -> void:
	var prev := p
	for i in 12:
		var t := i / 11.0
		var q := p + Vector2(sin(t * 3.0 + _time * 0.8) * 5 * f, -t * 40 * s)
		draw_line(prev, q, Color("#4a3a5a"), 2.0 - t)
		prev = q
	draw_circle(prev, 2.5, Color(1.0, 0.6, 0.9, 0.8 + 0.2 * sin(_time * 3.0)))


func _agave(p: Vector2, s: float) -> void:
	var g := Color("#5a9a86")
	for k in 9:
		var a := PI + 0.2 + k * (PI - 0.4) / 8.0
		var tip := p + Vector2(cos(a) * 12, sin(a) * 13) * s
		var w := Vector2(-sin(a), cos(a)) * 1.8 * s
		draw_colored_polygon(PackedVector2Array([p - w, tip, p + w]), g.darkened(0.1 + 0.2 * (k % 2)))
		draw_line(p - w * 0.6, tip, g.lightened(0.3), 1.0)
		_r(tip.x, tip.y, 1, 1, Color("#ffe0a0"))


func _mushroom(p: Vector2, s: float) -> void:
	for m in [Vector3(-6, 7, 4), Vector3(5, 5, 3), Vector3(0, 13, 6)]:
		var at := p + Vector2(m.x, -m.y) * s
		var r := roundf(m.z * s)
		_r(at.x - 1, at.y, 3, m.y * s, Color("#e8d8b8"))
		_r(at.x + 1, at.y, 1, m.y * s, Color("#a8906c"))
		for i in int(r):
			var half := r * sqrt(1.0 - pow(1.0 - (i + 1.0) / r, 2.0))
			_r(at.x - half, at.y - r + i, half * 2 + 1, 1, Color("#e0483a") if i > 0 else Color("#ff8a6a"))
		_r(at.x - r + 1, at.y, r * 2 - 1, 1, Color("#7a2028"))
		_r(at.x - r * 0.5, at.y - r * 0.6, 2, 1, Color("#fff0d8"))
		_r(at.x + r * 0.3, at.y - r * 0.4, 1, 1, Color("#fff0d8"))


func _icespike(p: Vector2, s: float) -> void:
	for k in 4:
		var h: float = [11.0, 23.0, 16.0, 8.0][k] * s
		var x := p.x + (k - 1.5) * 5 * s
		var tip := Vector2(x + (k - 1.5) * 2, p.y - h)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3 * s, p.y), tip, Vector2(x + 0.5, p.y)]), Color("#d8f4ff"))
		draw_colored_polygon(PackedVector2Array([Vector2(x + 0.5, p.y), tip, Vector2(x + 3 * s, p.y)]), Color("#6aa8e0"))
		draw_line(Vector2(x - s, p.y - 2), tip.lerp(Vector2(x, p.y), 0.3), Color.WHITE, 1.0)
	_r(p.x - 11 * s, p.y - 2, 22 * s, 2, Color("#f0f8ff"))


## A stack of cooled lava with a hot throat.
func _vent(p: Vector2, s: float) -> void:
	var c := Color("#4a3034")
	var rows := int(15 * s)
	for i in rows:
		var t := float(i) / rows
		var half := roundf(lerpf(4, 13, pow(t, 1.4)) * s + (i % 3))
		var y := p.y - rows + i
		_r(p.x - half, y, half * 2, 1, c.lightened(0.12) if i % 4 == 0 else c)
		_r(p.x + half * 0.3, y, half * 0.7, 1, c.darkened(0.35))
		if absf(sin(i * 1.3)) > 0.5:
			_r(p.x - 2 + roundf(sin(i * 0.8) * 2), y, 2, 1, Color("#ff7a1e") if i < rows * 0.6 else Color("#a03418"))
	_r(p.x - 4 * s, p.y - rows - 1, 8 * s, 2, Color("#ffb838"))
	_r(p.x - 2 * s, p.y - rows - 1, 4 * s, 1, Color("#fff0a0"))
	for k in 5:  # smoke
		var sy := p.y - rows - 6 - k * 5
		draw_circle(Vector2(p.x + sin(k * 1.1) * 3 + k, sy), 2.5 + k * 0.8, Color(0.42, 0.3, 0.32, 0.34 - k * 0.055))


func _solar(p: Vector2, f: float) -> void:
	_r(p.x - 1, p.y - 14, 2, 14, Color("#a0a0aa"))
	_r(p.x - 5, p.y - 1, 10, 1, Color("#70707c"))
	var u := Vector2(13, -7 * f)
	var v := Vector2(0, 9)
	var o := p + Vector2(-13, -21 + 7 * f)
	draw_colored_polygon(PackedVector2Array([o, o + u * 2, o + u * 2 + v, o + v]), Color("#1c3a8a"))
	for k in 7:
		draw_line(o + u * k / 3.0, o + u * k / 3.0 + v, Color("#7aa8ff"), 1.0)
	for k in 3:
		draw_line(o + v * k / 2.0, o + u * 2 + v * k / 2.0, Color("#c8d8f8") if k == 0 else Color("#4a78d8"), 1.0)


func _planter(p: Vector2) -> void:
	var c := Color("#a0584a")
	_r(p.x - 9, p.y - 7, 18, 7, c)
	_r(p.x - 10, p.y - 8, 20, 2, c.lightened(0.25))
	_r(p.x + 6, p.y - 6, 3, 6, c.darkened(0.3))
	for k in 8:
		var x := p.x - 8 + k * 2
		var h := 4 + (k * 5) % 5
		_r(x, p.y - 8 - h, 2, h, Color("#3a8a4a") if k % 2 else Color("#2a6a40"))
		if k % 2 == 0:
			_r(x, p.y - 9 - h, 2, 2, [Color("#ff6a9a"), Color("#ffd23a"), Color("#f4f0ff"), Color("#ff8a3a")][k / 2])


func _checkpoint(p: Vector2) -> void:
	for side in [-18, 16]:
		_r(p.x + side, p.y - 40, 2, 40, Color("#c8c8d0"))
	_r(p.x - 18, p.y - 42, 36, 8, Color("#28c8b4"))
	for k in 9:
		_r(p.x - 17 + k * 4, p.y - 41, 2, 2, Color.WHITE if k % 2 == 0 else Color("#1a1420"))
		_r(p.x - 15 + k * 4, p.y - 39, 2, 2, Color.WHITE if k % 2 == 1 else Color("#1a1420"))


func _flag(p: Vector2) -> void:
	_r(p.x - 3, p.y - 2, 7, 2, Color("#70707c"))
	_r(p.x, p.y - 36, 2, 36, Color("#c8c8d0"))
	_r(p.x + 1, p.y - 36, 1, 36, Color("#80808c"))
	_r(p.x - 1, p.y - 38, 4, 2, Color("#ffe89a"))
	for i in 20:  # stiffened cloth, rippling along its length
		var y := p.y - 35 + roundf(sin(i * 0.55) * 1.2)
		var shade := 0.18 * sin(i * 0.55)
		var gold := Color("#ffcc26")
		_r(p.x + 2 + i, y, 1, 12, gold.lightened(shade) if shade > 0 else gold.darkened(-shade))
		_r(p.x + 2 + i, y + 2, 1, 2, Color("#ff4aa8"))
		_r(p.x + 2 + i, y + 7 + (i % 2), 1, 1, Color("#1a1420"))
		_r(p.x + 2 + i, y + 8 - (i % 2), 1, 1, Color.WHITE)


func _lander(p: Vector2, f: float) -> void:
	var gold := Color("#d8a830")
	var hull := Color("#b8b8c4")
	for side in [-1, 1]:  # splayed legs with struts and footpads
		draw_line(Vector2(p.x + side * 10, p.y - 18), Vector2(p.x + side * 18, p.y - 1), Color("#8a8a96"), 2.0)
		draw_line(Vector2(p.x + side * 8, p.y - 10), Vector2(p.x + side * 15, p.y - 8), Color("#8a8a96"), 1.0)
		_r(p.x + side * 18 - 3, p.y - 1, 6, 2, Color("#d8d8e0"))
	draw_colored_polygon(PackedVector2Array([Vector2(p.x - 3, p.y - 10), Vector2(p.x + 3, p.y - 10), Vector2(p.x + 6, p.y - 4),
			Vector2(p.x - 6, p.y - 4)]), Color("#3a3444"))  # engine bell
	_r(p.x - 11, p.y - 22, 22, 12, gold)
	for i in 11:  # crinkled foil
		for j in 5:
			var n := fposmod(sin(i * 12.9 + j * 78.2) * 43758.5, 1.0)
			if n > 0.45:
				_r(p.x - 11 + i * 2, p.y - 21 + j * 2, 2, 2, gold.lightened(0.35) if n > 0.75 else gold.darkened(0.28))
	_r(p.x - 11, p.y - 22, 22, 1, gold.lightened(0.55))
	_r(p.x - 8, p.y - 33, 16, 11, hull)
	_r(p.x - 6, p.y - 35, 12, 2, hull.lightened(0.2))
	_r(p.x + 5, p.y - 33, 3, 11, hull.darkened(0.3))
	_r(p.x - 8, p.y - 28, 16, 1, hull.darkened(0.35))
	_r(p.x - 5, p.y - 32, 6, 4, Color("#101424"))
	_r(p.x - 5, p.y - 32, 2, 1, Color("#8ad0ff"))
	for j in 4:  # ladder
		_r(p.x + 6 * f - 1, p.y - 20 + j * 4, 4, 1, Color("#e8e8f0"))
	_r(p.x + 5 * f, p.y - 42, 1, 7, Color("#c8c8d0"))
	_r(p.x + 5 * f - 1, p.y - 43, 3, 2, Color("#ff4040"))


func _dish(p: Vector2, f: float) -> void:
	var steel := Color("#a0a0aa")
	for side in [-1, 1]:  # braced mast
		draw_line(p + Vector2(side * 5, 0), p + Vector2(side, -17), steel, 1.0)
	for j in 3:
		draw_line(p + Vector2(-4 + j, -4 - j * 5), p + Vector2(4 - j, -7 - j * 5), steel.darkened(0.3), 1.0)
	_r(p.x - 2, p.y - 18, 5, 3, steel.darkened(0.2))
	var c := p + Vector2(2 * f, -23)
	var axis := Vector2(f, -1).normalized()  # the bowl faces up the road
	var rim := axis.orthogonal() * 10.0
	var bowl := PackedVector2Array()
	for i in 9:
		var a := lerpf(-1.0, 1.0, i / 8.0)
		bowl.append(c + rim * a - axis * 5.5 * (1.0 - a * a))
	draw_colored_polygon(bowl, Color("#8c8c9a"))
	draw_polyline(bowl, Color("#5c5c6a"), 1.0)
	draw_line(c - rim, c + rim, Color("#f0f0f8"), 2.0)
	for a in [-0.8, 0.8]:
		draw_line(c + rim * a, c + axis * 8.0, Color("#c8c8d0"), 1.0)
	_r(c.x + axis.x * 8 - 1, c.y + axis.y * 8 - 1, 3, 3, Color("#ff4040"))


func _warn(p: Vector2) -> void:
	_r(p.x - 1, p.y - 30, 2, 30, Color("#6a6a74"))
	var c := p + Vector2(0, -30)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0)]), Color("#ffc828"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)]), Color("#1a1420"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color("#ffc828"))
	_r(c.x - 0.5, c.y - 4, 1, 5, Color("#1a1420"))  # "!"
	_r(c.x - 0.5, c.y + 2, 1, 1, Color("#1a1420"))
	_r(c.x - 2, c.y - 12, 4, 2, Color("#ff9020"))  # blinker housing


## A yellow advisory plate: the speed to take the next edge at, as the dial shows it.
func _advice(p: Vector2, speed: float) -> void:
	var ink := Color("#1a1420")
	_r(p.x - 1, p.y - 46, 3, 46, Color("#3a3444"))
	_r(p.x + 1, p.y - 46, 1, 46, Color("#8a849a"))
	_r(p.x - 17, p.y - 68, 35, 24, ink)
	_r(p.x - 16, p.y - 67, 33, 22, Color("#ffc828"))
	_r(p.x - 16, p.y - 67, 33, 2, Color("#ffe89a"))
	_r(p.x - 14, p.y - 64, 29, 16, ink)
	_r(p.x - 13, p.y - 63, 27, 14, Color("#ffc828"))
	draw_string(PixelFont.get_font(), Vector2(roundf(p.x) - 13, roundf(p.y) - 52), "%d" % (roundi(speed * 0.24 / 5.0) * 5),
			HORIZONTAL_ALIGNMENT_CENTER, 28, 8, ink)


func _busstop(p: Vector2) -> void:
	var frame := Color("#3a4a6a")
	_r(p.x - 40, p.y - 34, 2, 34, frame)
	_r(p.x - 8, p.y - 34, 2, 34, frame)
	_r(p.x - 42, p.y - 36, 38, 3, Color("#ff4aa8"))  # roof
	_r(p.x - 38, p.y - 30, 30, 18, Color(0.6, 0.85, 1.0, 0.35))  # glass
	_r(p.x - 36, p.y - 12, 26, 2, Color("#8a5a3a"))  # bench
	_r(p.x - 25, p.y - 50, 2, 50, Color("#8a8a96"))  # sign pole
	_r(p.x - 31, p.y - 56, 14, 10, Color("#28c8b4"))
	_r(p.x - 29, p.y - 54, 10, 6, Color("#f4f8ff"))
	_r(p.x - 27, p.y - 53, 6, 4, Color("#28c8b4"))  # bus icon
	# Checkered finish line across the road.
	for k in 4:
		for j in 2:
			_r(p.x + 6 + j * 4, p.y - 1 + k * 2 - 1, 4, 2, Color.WHITE if (k + j) % 2 == 0 else Color.BLACK)


## Light roadside objects come loose in the exhaust. Trees and route signs stay.
func _break_props() -> void:
	var jet := bus.chassis.to_global(Vector2(-94,11))
	for i in range(_items.size()-1,-1,-1):
		var item := _items[i]
		if jet.distance_squared_to(item.at)>2600 or item.kind not in ["post","snowman","cactus","bin","crystal","flag","skull","fern","hydrant","alienplant","agave","mushroom","icespike","planter"]:
			continue
		_items.remove_at(i)
		queue_redraw()
		var chips := CPUParticles2D.new()
		chips.one_shot = true
		chips.amount = 12
		chips.explosiveness = 1
		chips.position = item.at - Vector2(0,9)
		chips.direction = Vector2(-1,-1)
		chips.spread = 45
		chips.initial_velocity_min = 80
		chips.initial_velocity_max = 190
		chips.gravity = Vector2(0,380)
		chips.scale_amount_min = 2
		chips.scale_amount_max = 5
		chips.color = Color("#73b74b") if item.kind in ["cactus","fern"] else Color(item.biome.ground.surface.top)
		add_child(chips)
		chips.finished.connect(chips.queue_free)
		chips.emitting = true
		Audio.play("clank",-18,1.4)
