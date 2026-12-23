class_name Foreground
extends Node2D
## Dark silhouettes between the camera and the road (jungle leaves and hanging
## vines, pine boughs, big cacti, basalt spires, moon boulders, alien tendrils,
## city lamp posts). They scroll faster than the world, which sells the depth.
## They frame the road from the top and bottom edges and never reach the bus's band
## of the screen. Each is a dark body, a mid tone for structure and a rim of sky light.
## Put this on a CanvasLayer above the world; it draws in screen space.

const PARALLAX := 1.45
const SIZE := Vector2(480, 270)
const TALLEST := 84.0  ## nothing rises higher than this from the bottom edge
const LONGEST := 104.0  ## or hangs lower than this from the top

var terrain: Terrain
var style := ""
var span := Vector2(0, INF)  ## the stretch of road this instance frames
var _items: Array[Vector3] = []  # world x, kind seed, scale
var _time := 0.0
var _dark: Color
var _mid: Color
var _rim: Color


func setup(t: Terrain, biome := t.biome) -> Foreground:
	terrain = t
	style = biome.fg
	_dark = Color({"jungle": "#06140c", "pine": "#0a1420", "snowpine": "#101a2a", "cactus": "#1a0c14",
			"spire": "#0c0406", "boulder": "#1b1d2b", "tendril": "#040c0a", "lamppost": "#0a0610"}.get(style, "#0a0a10"))
	var sky := Color(biome.sky[-1])
	if sky.get_luminance() < 0.25:  # night, space: moonlight does the work
		sky = sky.lerp(Color("#9fb0d8"), 0.55)
	_mid = _dark.lerp(sky, 0.13)
	_rim = _dark.lerp(sky, 0.42)
	return self


func _ready() -> void:
	if style == "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := span.x * PARALLAX + 300.0
	var n := 0
	while x < minf(span.y, terrain.end_x) * PARALLAX:
		n += 1
		var giant := n % 5 == 0  # rare, close to the lens
		_items.append(Vector3(x, rng.randi() % 4, rng.randf_range(1.5, 1.9) if giant else rng.randf_range(0.8, 1.3)))
		x += rng.randf_range(260, 560) if style == "jungle" else rng.randf_range(700, 1200)
		if giant:
			x += 300.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or style == "":
		return
	var c := cam.get_screen_center_position()
	for it in _items:
		var sx := (it.x - c.x * PARALLAX) + SIZE.x / 2
		if sx < -140 or sx > SIZE.x + 140:
			continue
		var kind := int(it.y)
		match style:
			"jungle":
				if kind % 2 == 0:
					_vines(sx, it.z)
				if kind != 1:
					_fronds(sx, it.z)
			"pine", "snowpine":
				_pine(sx, minf(it.z, 1.35), style == "snowpine", kind)
			"cactus":
				_cactus(sx, minf(it.z, 1.25), kind)
			"spire":
				_spire(sx, it.z, kind)
			"boulder":
				_boulder(sx, it.z, kind)
			"tendril":
				_tendril(sx, minf(it.z, 1.3), kind)
			"lamppost":
				_street(sx, minf(it.z, 1.3), kind)


# --- Painters (everything lands on a half-unit grid, like the murals) ----------

func _p(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(snappedf(x, 0.5), snappedf(y, 0.5), maxf(0.5, snappedf(w, 0.5)), maxf(0.5, snappedf(h, 0.5))), c)


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]), PackedVector2Array())


static func _h(v: float) -> float:
	return fposmod(sin(v * 12.9898) * 43758.5453, 1.0)


## A ribbed, round-topped cactus limb with spines down both edges.
func _limb(x: float, top: float, bottom: float, w: float) -> void:
	_p(x - w * 0.28, top - 3, w * 0.56, 1.5, _dark)
	_p(x - w * 0.42, top - 1.5, w * 0.84, 1.5, _dark)
	_p(x - w * 0.5, top, w, bottom - top, _dark)
	var ribs := maxi(2, int(w / 4.0))
	for k in range(1, ribs):
		_p(x - w * 0.5 + k * w / ribs, top - 1, 0.5, bottom - top, _mid)
	_p(x + w * 0.5 - 1.5, top, 1, bottom - top, _rim)
	_p(x + w * 0.18, top - 2.5, w * 0.2, 0.5, _rim)
	var y := top + 3
	while y < bottom:
		_p(x + w * 0.5, y, 1.5, 0.5, _rim)
		_p(x - w * 0.5 - 1.5, y + 2, 1.5, 0.5, _mid)
		_p(x - w * 0.5 + w / ribs, y + 1, 1, 0.5, _rim)
		y += 5


func _cactus(x: float, s: float, kind: int) -> void:
	var h := minf(82 * s, TALLEST)
	var foot := SIZE.y
	var w := 13 * s
	for side: float in [-1.0, 1.0]:
		var elbow: float = foot - h * (0.42 if side > 0 else 0.3)
		var ax: float = x + side * w * 1.35
		_p(minf(x, ax), elbow, w * 1.35, 6 * s, _dark)
		_p(minf(x, ax), elbow + 6 * s - 1, w * 1.35, 0.5, _mid)
		_limb(ax, elbow - h * (0.28 if side > 0 else 0.2), elbow + 6 * s, w * 0.58)
	_limb(x, foot - h, foot, w)
	if kind % 2 == 0:  # in bloom
		for k in 3:
			_p(x - 4 + k * 3, foot - h - 5 - (k % 2), 2, 2, Color("#c23a68"))
	_tufts(x, 26 * s, 9)


func _tufts(x: float, half: float, count: int) -> void:
	for k in count:
		var bx := x - half + k * half * 2.0 / count
		var lean := (_h(k + 3.0) - 0.5) * 6.0 + sin(_time * 1.4 + bx * 0.05) * 1.2
		draw_line(Vector2(bx, SIZE.y), Vector2(bx + lean, SIZE.y - 6 - _h(k) * 9), _mid if k % 2 else _dark, 1.0)


func _vines(x: float, s: float) -> void:
	for k in 5:
		var vx := x + k * 9 * s
		var length := minf((44 + (k * 23) % 50) * s, LONGEST)
		var sway := sin(_time * 1.2 + vx * 0.05) * 4
		var prev := Vector2(vx, 0)
		for j in range(6, int(length), 6):
			var t := j / length
			var at := Vector2(vx + sway * t * t, j)
			draw_line(prev, at, _dark, 1.5)
			var side := 1.0 if (j / 6) % 2 == 0 else -1.0
			var leaf := 6.0 * (1.0 - t * 0.5)
			_tri(at, at + Vector2(side * leaf, -1), at + Vector2(side * leaf * 0.6, 4), _mid if (j / 6 + k) % 3 else _dark)
			_p(at.x + side * leaf * 0.5, at.y - 1, 1.5, 0.5, _rim)
			prev = at
	for k in 12:  # the mat of leaves they hang from, tucked behind the HUD
		var r := 6 + _h(k + x * 0.0) * 6
		draw_circle(Vector2(x - 14 + k * 6 * s, 1), r, _dark)


## Arching fern fronds: a curved midrib with paired leaflets that shrink to the tip.
func _fronds(x: float, s: float) -> void:
	for k in 4:
		var lean := (k - 1.5) * 0.52
		var base := Vector2(x + k * 9 * s, SIZE.y + 4)
		var reach := minf((58 + _h(k) * 14) * s, TALLEST)
		var tip := base + Vector2(sin(lean) * reach * 1.15 + sin(_time * 0.9 + k) * 2.0, -cos(lean) * reach)
		var bend := base + Vector2(sin(lean) * reach * 0.2, -reach * 0.85)
		var tone := _dark if k % 2 == 0 else _mid
		var prev := base
		var n := 15
		for i in range(1, n + 1):
			var t := float(i) / n
			var at := base.lerp(bend, t).lerp(bend.lerp(tip, t), t)
			var dir := (at - prev).normalized()
			draw_line(prev, at, tone, 1.5)
			var leaf := (sin(t * PI * 0.92) * 13.0 + 2.0) * s
			for side: float in [-1.0, 1.0]:
				var out: Vector2 = (dir.orthogonal() * side + dir * 0.55).normalized() * leaf
				_tri(prev, at, prev + out, tone)
				if side * dir.orthogonal().y < 0.0:
					draw_line(prev + out * 0.45, prev + out, _rim, 0.5)
			prev = at


## Tiered boughs with drooping, uneven tips (and snow lying along them).
func _pine(x: float, s: float, snowy: bool, kind: int) -> void:
	var h := minf(74 * s, TALLEST)
	var rows := int(h / 2.0)
	_p(x - 2 * s, SIZE.y - 12, 4 * s, 12, _dark)
	for i in rows:
		var y := SIZE.y - h + i * 2.0
		var t := float(i) / rows
		var tier := fmod(t * 6.0, 1.0)
		var w := (2.0 + t * 26.0) * s * (0.62 + 0.5 * tier)
		var l := w + _h(i * 1.3 + kind) * 4.0
		var r := w + _h(i * 2.1 + kind) * 4.0
		_p(x - l, y, l + r, 2, _dark)
		if tier > 0.55:  # needles catching light at each bough's end
			_p(x + r - 3, y, 2, 0.5, _rim)
			_p(x - l * 0.6, y + 1, l * 0.3, 0.5, _mid)
		if snowy and tier > 0.7 and tier < 0.88:
			var snow := _rim.lerp(Color("#dfeaff"), 0.35)
			_p(x - l + 1, y, l * (0.4 + 0.3 * _h(i)), 1, snow)
			_p(x + r * 0.2, y, r * 0.6, 1, snow.lightened(0.12))
	if snowy:
		_p(x - 1, SIZE.y - h - 1, 2, 3, _rim.lerp(Color("#dfeaff"), 0.5))


## A stand of hexagonal basalt columns, broken off at different heights.
func _spire(x: float, s: float, kind: int) -> void:
	var w := 9.0 * s
	for k in 5:
		var h := minf((38 + _h(k * 2.3 + kind) * 44) * s, TALLEST) * (1.0 - absf(k - 2) * 0.14)
		var cx := x + (k - 2.5) * w
		var top := SIZE.y - h
		draw_colored_polygon(PackedVector2Array([Vector2(cx, SIZE.y), Vector2(cx, top + 2), Vector2(cx + w * 0.3, top),
				Vector2(cx + w * 0.8, top + 1), Vector2(cx + w, top + 3), Vector2(cx + w, SIZE.y)]), _dark)
		_p(cx + w * 0.3, top + 3, 0.5, h, _mid)
		_p(cx + w * 0.72, top + 3, 0.5, h, _mid)
		_p(cx + w - 1, top + 3, 0.5, h * 0.7, _rim)
		_p(cx + w * 0.3, top, w * 0.5, 0.5, _rim)
		var joint := top + 9 + _h(k + kind) * 8
		while joint < SIZE.y:
			_p(cx + 1, joint, w - 2, 0.5, _mid)
			joint += 13 + _h(joint) * 8
	var glow := Color(1, 0.42, 0.1, 0.45 + 0.25 * sin(_time * 2.0 + x * 0.02))
	for k in [1, 3]:  # heat in the joints between columns
		_p(x + (k - 1.5) * w - 0.5, SIZE.y - 26 * s, 1, 26 * s, glow)


func _boulder(x: float, s: float, kind: int) -> void:
	var r := (22 + kind * 5) * s
	var h := minf(r, TALLEST - 8)
	var rows := int(h / 2.0)
	for i in rows:
		var t := 1.0 - float(i) / rows
		var half := r * 1.4 * sqrt(maxf(0.0, 1.0 - t * t)) + _h(i + kind) * 3.0
		var y := SIZE.y - h * t
		_p(x - half, y, half * 2, 2, _dark)
		_p(x - half, y, 1, 2, _rim)
		_p(x - half * 0.75, y, half * (0.25 + 0.2 * _h(i * 1.7)), 0.5, _mid)
	for k in 4:  # impact pits
		var pit := Vector2(x + (_h(k + kind) - 0.5) * r * 1.5, SIZE.y - h * (0.2 + 0.45 * _h(k * 3.0)))
		var pw := 3 + _h(k) * 6 * s
		_p(pit.x - pw, pit.y, pw * 2, 2, _dark.darkened(0.45))
		_p(pit.x - pw + 1, pit.y + 2, pw * 2 - 1, 0.5, _rim)


func _tendril(x: float, s: float, kind: int) -> void:
	var glow := Color(0.5, 1, 0.8)
	for arm in 3:
		var bx := x + (arm - 1) * 12 * s
		var tall := (10 if arm == 1 else 6) + (kind + arm) % 3
		var prev := Vector2(bx, SIZE.y + 4)
		for k in range(1, tall):
			var t := float(k) / tall
			var at := Vector2(bx + sin(_time * 1.3 + k * 0.6 + kind + arm) * 7 * s * t + (arm - 1) * k * 1.6, SIZE.y - k * 6.5 * s)
			draw_line(prev, at, _dark, maxf(1.5, (1.0 - t) * 8.0 * s))
			var side := _side(prev, at) * (1.0 - t) * 4.0 * s
			_p(at.x + side.x, at.y + side.y, 1, 1.5, _rim)
			if k % 2 == 0:  # suckers
				_p(at.x - side.x - 0.5, at.y, 1.5, 1.5, Color(glow, 0.55))
			prev = at
		var pulse := 0.6 + 0.3 * sin(_time * 2.2 + arm * 2.0 + kind)
		draw_circle(prev, 4 * s, Color(glow, 0.16 * pulse))
		draw_circle(prev, 2.2 * s, Color(glow, pulse))
		_p(prev.x - 1, prev.y - 1, 1, 1, Color(0.95, 1, 0.95, pulse))


static func _side(a: Vector2, b: Vector2) -> Vector2:
	return (b - a).normalized().orthogonal()


## City: a signal hanging off an overhead cable, or a stretch of street railing.
func _street(x: float, s: float, kind: int) -> void:
	if kind % 2 == 0:
		var drop := 52.0 + sin(_time * 1.1 + x * 0.01) * 0.5
		for k in 24:  # sagging cable
			var a := (k - 12) * 9.0
			_p(x + a, drop - 6 - absf(a) * 0.14, 9.5, 1, _dark)
		var w := 9 * s
		_p(x - 1, drop - 6, 2, 6, _dark)
		_p(x - w * 0.5 - 1, drop, w + 2, 31 * s, _dark)
		_p(x + w * 0.5, drop, 0.5, 31 * s, _rim)
		var on := int(fposmod(_time * 0.35 + kind, 3.0))
		var lamps := [Color("#ff4a4a"), Color("#ffc83a"), Color("#4affa0")]
		for k in 3:
			var at := Vector2(x, drop + (5.5 + k * 9.5) * s)
			if k == on:
				draw_circle(at, 7 * s, Color(lamps[k], 0.14))
			draw_circle(at, 3 * s, lamps[k] if k == on else _mid)
			_p(at.x - 4 * s, at.y - 4 * s, 8 * s, 1, _mid)  # visor
		return
	var h := 40 * s
	for k in 7:
		var px := x + (k - 3) * 17 * s
		_p(px - 1.5, SIZE.y - h, 3, h, _dark)
		_p(px + 1, SIZE.y - h, 0.5, h, _rim)
		_p(px - 2.5, SIZE.y - h - 3, 5, 3, _dark)
		if k < 6:
			for j in 3:
				_p(px + (4 + j * 4.5) * s, SIZE.y - h + 5, 1, h, _mid)
	for y in [SIZE.y - h + 3, SIZE.y - 10]:
		_p(x - 51 * s, y, 102 * s, 2.5, _dark)
		_p(x - 51 * s, y, 102 * s, 0.5, _rim)
