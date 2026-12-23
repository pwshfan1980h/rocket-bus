class_name Backdrop
extends Node2D
## Screen-space parallax scenery for a biome. Put it on a CanvasLayer below the
## world so the world's CanvasModulate (time-of-day tint) doesn't darken the sky.

const SIZE := Vector2(480, 270)
const LOOP := 960.0
const COL := 2  # column width of the silhouette height maps
const NEONS: Array[Color] = [Color(1, 0.27, 0.67), Color(0.24, 0.94, 0.86), Color(1, 0.86, 0.24), Color(0.6, 0.4, 1.0)]

const VALLEYS := preload("res://assets/scenery/valleys.png")
const FRONTIERS := preload("res://assets/scenery/frontiers.png")
const REGIONS := ["desert", "city", "jungle", "mountain", "snow", "volcano", "moon", "border"]
# Start the pan near the defining landmark. The sky never wraps or reverses.
const START := [0.43, 0.12, 0.0, 0.4, 0.05, 0.54, 0.37, 0.49]
const SUN := [1.0, -1.0, 1.0, 1.0, 1.0, 1.0, -1.0, 1.0]  # side each mural is lit from
const RIDGES := ["mesas", "dunes", "peaks", "forest", "canopy", "craters"]  # foothills.gdshader kinds
const RIDGE_SCALE := 0.6  # foothills sit low so the mural stays the star
const FOOTHILLS := preload("res://assets/shaders/foothills.gdshader")
var _region := 0
var _light := 0
var _panorama := ShaderMaterial.new()
var route_length := 16000.0
var route_start := 0.0
## Road Trip: how far this sky has rolled in over the last one, from the right (0..1).
var fade := 1.0:
	set(v):
		fade = v
		visible = v > 0.0
		self_modulate.a = smoothstep(0.2, 1.0, v)
		_panorama.set_shader_parameter("fade", v)
		for layer in _layers:
			if layer.has("mat"):
				layer.mat.set_shader_parameter("fade", v)
var biome: Dictionary
## World y of the "normal" road height; the horizon drifts as the camera climbs.
var base_y := 0.0

var _layers: Array[Dictionary] = []
var _stars: Array[Vector3] = []
var _clouds: Clouds
var _time := 0.0


func setup(biome_name: String, road_y := 0.0) -> Backdrop:
	biome = Biomes.get_biome(biome_name)
	_region = REGIONS.find(Biomes.base_name(biome_name))
	if _region < 0: _region = 0
	_light = maxi(0, ["", "dawn", "noon", "night", "midnight"].find(biome_name.get_slice("@", 1)))
	base_y = road_y
	return self


func _ready() -> void:
	var mural := TextureRect.new()
	mural.texture = VALLEYS if _region < 4 else FRONTIERS
	mural.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mural.texture_filter = TEXTURE_FILTER_LINEAR
	mural.size = SIZE
	mural.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mural.show_behind_parent = true
	_panorama.shader = preload("res://assets/shaders/panorama.gdshader")
	_panorama.set_shader_parameter("region", _region)
	_panorama.set_shader_parameter("light", _light)
	_panorama.set_shader_parameter("valley", Color(biome.layers[-1].color))
	mural.material = _panorama
	add_child(mural)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(biome.title)
	for i in int(78 * biome.stars):
		_stars.append(Vector3(rng.randf() * LOOP, rng.randf() * 110, rng.randf() * TAU))
	set_weather("")
	for i in range(biome.layers.size() - 2, biome.layers.size()):
		var spec: Dictionary = biome.layers[i]
		var layer := spec.duplicate()
		layer.color = Color(spec.color)
		if spec.kind in RIDGES:
			_add_ridge(layer, rng)
		if spec.kind == "city":
			layer.h = int(spec.h * 0.5)
			_bake_city(layer, rng)
		if spec.kind == "islands":
			layer.islands = []
			var ix := 0.0
			while ix < LOOP:
				layer.islands.append({"x": ix, "y": rng.randf_range(-40, 40), "w": rng.randf_range(24, 70)})
				ix += rng.randf_range(70, 160)
		_layers.append(layer)


## A foothill layer: bakes the silhouette into a strip, and the shader does the rest.
func _add_ridge(layer: Dictionary, rng: RandomNumberGenerator) -> void:
	var line := _heights(layer.kind, layer.h, rng)
	var strip := Image.create(line.size(), 1, false, Image.FORMAT_RGBA8)
	for i in line.size():
		var v := clampi(int(maxf(line[i] * RIDGE_SCALE, 0.0) * 64.0), 0, 65535)
		strip.set_pixel(i, 0, Color8(v >> 8, v & 255, 0, 255))
	var mat := ShaderMaterial.new()
	mat.shader = FOOTHILLS
	mat.set_shader_parameter("heights", ImageTexture.create_from_image(strip))
	mat.set_shader_parameter("kind", RIDGES.find(layer.kind))
	mat.set_shader_parameter("col", layer.color)
	mat.set_shader_parameter("haze", layer.color.lerp(Color(biome.sky[-1]), 0.4))
	mat.set_shader_parameter("cap", Color(layer.cap) if layer.has("cap") else Color.TRANSPARENT)
	mat.set_shader_parameter("peak", layer.h * RIDGE_SCALE)
	mat.set_shader_parameter("sun", SUN[_region])
	var rect := ColorRect.new()
	rect.size = SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = mat
	mat.set_shader_parameter("fade", fade)
	add_child(rect)
	layer.mat = mat


## Rebuilds the clouds for the level's weather ("" = the biome's fair-weather sky).
func set_weather(kind: String) -> void:
	_clouds = Clouds.cached(biome, kind)
	_panorama.set_shader_parameter("storm", 0.53 if _clouds.overcast else 0.18 if kind != "" else 0.0)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else Vector2.ZERO
	var lift := clampf((base_y - center.y) * 0.054, -15, 21)
	var start: float = START[_region]
	var travel := lerpf(start, 1.0, clampf((center.x - route_start) / maxf(1, route_length), 0, 1))
	_panorama.set_shader_parameter("distance_along", travel)
	_panorama.set_shader_parameter("lift", lift)
	var horizon := roundf(182 + lift)
	_draw_sky(horizon, center.x)
	# Two independently scrolling foothill layers beneath the mural.
	for layer in _layers:
		var near: bool = layer == _layers.back()
		var base := horizon + (38 if near else 21)
		var scroll := fposmod(center.x * layer.parallax, LOOP)
		if layer.has("mat"):
			layer.mat.set_shader_parameter("base_y", base)
			if not near:
				layer.mat.set_shader_parameter("covered_y", horizon + 39)
			layer.mat.set_shader_parameter("scroll", scroll)
		elif layer.kind == "city":
			_draw_city(layer, base, scroll)
			if near:
				_draw_harbour(base, layer.color)
			else:
				draw_rect(Rect2(0, base, SIZE.x, SIZE.y - base), layer.color)
		elif layer.kind == "islands":
			_draw_islands(layer, base, scroll)


func _draw_sky(horizon: float, cam_x: float) -> void:
	var clear := not _clouds.overcast  # an overcast deck hides the stars and aurora
	for s in _stars if clear else []:
		var sx := fposmod(s.x - cam_x * 0.01, LOOP)
		if sx < SIZE.x and s.y < horizon - 40:
			var tw := 0.5 + 0.5 * sin(_time * 2.0 + s.z)
			draw_rect(Rect2(sx, s.y, 1, 1), Color(1, 0.96, 0.9, 0.3 + tw * 0.7))
	if biome.stars >= 0.6 and clear:  # the odd shooting star
		var cycle := floorf(_time / 4.5)
		var t := fmod(_time, 4.5) / 0.7
		if t < 1.0 and _h(cycle + 0.5) > 0.3:
			var from := Vector2(60 + _h(cycle) * 360, 12 + _h(cycle + 1.7) * 50)
			var dir := Vector2(-1.0 if _h(cycle + 2.3) > 0.5 else 1.0, 0.45)
			var head := from + dir * t * 90.0
			for k in 10:
				var a := (1.0 - k / 10.0) * (1.0 - t * t)
				var pt := head - dir * k * 1.6
				draw_rect(Rect2(roundf(pt.x), roundf(pt.y), 1, 1), Color(1, 0.97, 0.88, a))
	_clouds.draw(self, horizon, cam_x, _time, SIZE.x)


## Floating rocks: a grassy lip, strata tapering to a point, crystals and roots.
func _draw_islands(layer: Dictionary, base: float, scroll: float) -> void:
	var rock: Color = layer.color
	var moss := rock.lerp(Color("#7ac8a0"), 0.4)
	var glow := Color(0.45, 1.0, 0.75)
	for isl in layer.islands:
		var w: float = isl.w
		var x := roundf(fposmod(isl.x - scroll, LOOP) - 80)
		if x > SIZE.x:
			continue
		var y := roundf(base - layer.h + isl.y * 0.6 + sin(_time * 0.4 + isl.x) * 3.0)
		var deep := w * 0.55
		var rows := int(deep / 2.0)
		for k in rows:
			var t := float(k) / rows
			var half := w * 0.5 * (1.0 - pow(t, 0.75)) + _h(isl.x + k) * 3.0
			var mid := x + w * (0.5 + 0.06 * sin(t * 5.0 + isl.x))
			var tone := rock.lightened(0.05 + 0.1 * _h(floorf(k / 2.0) + isl.x)).darkened(t * 0.35)
			draw_rect(Rect2(mid - half, y + k * 2, half * 2, 2), tone)
			draw_rect(Rect2(mid + half * 0.35, y + k * 2, half * 0.65, 2), tone.darkened(0.22))
			draw_rect(Rect2(mid - half, y + k * 2, 1, 2), tone.lightened(0.2))
		for k in int(w / 3.0):  # moss hanging over the lip in uneven tufts
			var drop := 1.0 + floorf(_h(isl.x + k * 1.7) * 4.0)
			draw_rect(Rect2(x + k * 3, y - 1, 3, 1 + drop), moss.darkened(0.2 * _h(k + isl.x)))
			if _h(k * 3.1 + isl.x) > 0.86:
				draw_rect(Rect2(x + k * 3, y + drop, 1, 5 + drop * 2), moss.darkened(0.35))
		draw_rect(Rect2(x + 1, y - 2, w - 2, 1), moss.lightened(0.25))
		for k in 3:  # a cluster of shards on top
			var tall := roundf(4 + _h(isl.x + k * 9.0) * w * 0.14)
			var cx := roundf(x + w * 0.58 + (k - 1) * 3)
			draw_rect(Rect2(cx, y - 2 - tall, 1, tall), Color(glow, 0.8))
			draw_rect(Rect2(cx + 1, y - 1 - tall, 1, tall - 1), Color(glow.darkened(0.4), 0.8))
		draw_rect(Rect2(x + roundf(w * 0.5), y + roundf(deep) - 2, 2, 3), Color(glow, 0.4 + 0.2 * sin(_time * 2.0 + isl.x)))


## Water in front of the skyline: broken reflections of its windows, and a sea wall.
func _draw_harbour(base: float, dark: Color) -> void:
	var water := dark.lerp(Color(biome.sky[3]), 0.28)
	draw_rect(Rect2(0, base, SIZE.x, SIZE.y - base), water)
	draw_rect(Rect2(0, base, SIZE.x, 1), dark.lightened(0.3))
	draw_rect(Rect2(0, base + 1, SIZE.x, 2), dark.darkened(0.3))
	for k in 90:
		var x := roundf(_h(k) * SIZE.x)
		var tint: Color = NEONS[k % NEONS.size()] if k % 5 == 0 else Color(1, 0.78, 0.45)
		for j in 6:
			var y := base + 4 + j * (3 + j * 0.8)
			var sway := roundf(sin(_time * 1.6 + k * 1.3 + j * 1.1) * (0.6 + j * 0.4))
			if _h(k * 7.0 + j) > 0.35:
				draw_rect(Rect2(x + sway, roundf(y), 3 + (k + j) % 4, 1), Color(tint, 0.55 - j * 0.07))
	for j in 7:  # dark swells, wider apart toward the viewer
		var y := roundf(base + 5 + j * (4 + j))
		for k in 9:
			var sx := fposmod(k * 61.0 + j * 23.0 + _time * (3 + j), SIZE.x + 40) - 40
			draw_rect(Rect2(roundf(sx), y, 16 + j * 3, 1), Color(dark, 0.55))


static func _h(v: float) -> float:
	return fposmod(sin(v * 12.9898) * 43758.5453, 1.0)


## A skyline layer: the baked texture (tiled across the loop), then the blinking
## aviation lights on the antennas. A haze of city glow
## settles over its foot so the farther rows read as farther.
func _draw_city(layer: Dictionary, base: float, scroll: float) -> void:
	var tex: ImageTexture = layer.tex
	var top := base - tex.get_height() + 1
	for k in 2:
		var ox := -scroll + k * LOOP
		if ox < SIZE.x and ox + LOOP > 0:
			draw_texture(tex, Vector2(ox, top))
	for b in layer.blinks:
		var x := fposmod(b.x - scroll, LOOP)
		if x < SIZE.x and fmod(_time + b.x * 0.013, 1.6) < 0.5:
			draw_rect(Rect2(x, top + b.y, 1, 1), Color(1, 0.2, 0.25))
	if layer.has("haze"):
		var haze := Color(layer.haze)
		for k in 6:
			haze.a = 0.05 + k * 0.035
			draw_rect(Rect2(0, base - 36 + k * 6, SIZE.x, 6), haze)


# --- Height map generators ----------------------------------------------------

func _heights(kind: String, max_h: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n := int(LOOP / COL)
	var h := PackedFloat32Array()
	h.resize(n)
	match kind:
		"dunes":
			for i in n:
				var x := i * COL
				var ph := fmod(x / 130.0, 1.0)
				h[i] = max_h * (0.4 + 0.6 * (ph if ph < 0.7 else (1 - ph) / 0.3 * 0.7))
		"mesas":
			for i in n:
				h[i] = max_h * 0.15
			var x := 0
			while x < n:
				var w := rng.randi_range(20, 70)
				var top := max_h * rng.randf_range(0.5, 1.0)
				var slope := rng.randi_range(3, 6)
				for k in w:
					if x + k < n:
						var edge := mini(k, w - 1 - k)
						h[x + k] = maxf(h[x + k], top - maxf(0, slope - edge) * top / slope * 0.7)
				x += w + rng.randi_range(10, 60)
		"peaks":
			var peaks := []
			var count := 7
			for k in count:
				peaks.append(Vector3(rng.randf() * n, max_h * rng.randf_range(0.55, 1.0), rng.randf_range(0.7, 1.4)))
			for i in n:
				var best := max_h * 0.1
				for p in peaks:
					var d := absf(i - p.x)
					d = minf(d, n - d)  # wrap around the loop
					var v: float = p.y - d * COL * p.z + sin(i * 1.7) * 2.0
					best = maxf(best, v)
				h[i] = best
		"forest":
			for i in n:
				h[i] = max_h * 0.3
			var x := 0
			while x < n:
				var w := rng.randi_range(4, 9)
				var th := max_h * rng.randf_range(0.6, 1.0)
				for k in range(-w, w + 1):
					var idx := (x + k + n) % n
					h[idx] = maxf(h[idx], th - absf(k) * th / w)
				x += rng.randi_range(3, 7)
		"craters":
			var p1 := rng.randf() * TAU
			for i in n:
				h[i] = max_h * (0.5 + 0.25 * sin(i * COL / 90.0 + p1))
			for k in 9:  # scoop out craters with raised rims
				var cx := rng.randi() % n
				var r := rng.randi_range(8, 22)
				for d in range(-r - 3, r + 4):
					var idx := (cx + d + n) % n
					var t := absf(d) / float(r)
					if t < 1.0:
						h[idx] -= (1.0 - t * t) * r * 0.9
					elif t < 1.3:
						h[idx] += 3.0
		"canopy":
			for i in n:
				h[i] = max_h * 0.35
			var x := 0
			while x < n:
				var r := rng.randi_range(6, 16)
				var cy := max_h * rng.randf_range(0.55, 0.95) - r * COL
				for k in range(-r, r + 1):
					var idx := (x + k + n) % n
					h[idx] = maxf(h[idx], cy + sqrt(float(r * r - k * k)) * COL)
				x += rng.randi_range(r, r * 2)
	return h


## Bakes one skyline row into a LOOP-wide texture. Spec keys: h (tallest),
## wmin/wmax (building widths), windows (lit share), detail: 0 far towers,
## 1 + antennas and setbacks, 2 + rooftop tanks and neon, 3 street front with shops.
## Buildings overlap so rows look packed, each with a 1px glow-lit edge.
func _bake_city(layer: Dictionary, rng: RandomNumberGenerator) -> void:
	var max_h: int = layer.h
	var detail: int = layer.get("detail", 2)
	var img := Image.create(int(LOOP), max_h + 14, false, Image.FORMAT_RGBA8)
	var floor_y := img.get_height()
	var body: Color = layer.color
	var rim := body.lightened(0.12)
	var warm := Color(1, 0.82, 0.47)
	var cool := Color(0.62, 0.86, 1.0)
	var win_mix: float = [0.55, 0.35, 0.15, 0.0][detail]  # far windows fade toward the wall colour
	var blinks: Array[Vector2] = []
	var x := 0
	while x < LOOP:
		var w: int = rng.randi_range(layer.wmin, layer.wmax)
		var h: int = rng.randi_range(int(max_h * 0.35), max_h)
		if detail < 3 and rng.randf() < 0.12:
			h = max_h  # a landmark tower
		if detail == 3:
			h = rng.randi_range(int(max_h * 0.55), max_h)
		var top := floor_y - h
		var shape := rng.randi() % 4 if detail >= 1 else rng.randi() % 2
		_fill(img, x, top, w, h, body)
		match shape:
			1:  # setback crown
				var sw := int(w * 0.6)
				var sh := rng.randi_range(4, 10)
				_fill(img, x + (w - sw) / 2, top - sh, sw, sh, body)
				top -= sh
			2:  # spire and antenna
				var ax := x + w / 2
				var ah := rng.randi_range(5, 12)
				_fill(img, ax - 1, top - 3, 3, 3, body)
				_fill(img, ax, top - 3 - ah, 1, ah, body)
				blinks.append(Vector2(ax, max_h + 14 - h - 3 - ah))
			3:  # stepped roof
				for k in 3:
					_fill(img, x + k * 2, top - (k + 1) * 2, w - k * 4, 2, body)
		_fill(img, x, floor_y - h, 1, h, rim)  # glow on the edge facing the light
		# Windows: a grid, some floors burning bright (offices), the rest scattered.
		var hue := warm if rng.randf() < 0.7 else cool
		var step_x := 3 if detail == 0 else 4
		var step_y := 3 if detail == 0 else 4
		var ww := 1 if detail == 0 else 2
		var shop := 10 if detail == 3 else 0
		for wy in range(floor_y - h + 3, floor_y - 2 - shop, step_y):
			var office := rng.randf() < 0.08
			for wx in range(x + 2, x + w - 2, step_x):
				if office or rng.randf() < layer.windows:
					var c := hue.lerp(body, win_mix + rng.randf() * 0.25)
					_fill(img, wx, wy, ww, 1, c)
		if detail >= 2 and rng.randf() < 0.15 and w > 14:  # rooftop water tank
			var tx := x + rng.randi_range(2, w - 10)
			_fill(img, tx + 1, floor_y - h - 3, 1, 3, body)
			_fill(img, tx + 6, floor_y - h - 3, 1, 3, body)
			_fill(img, tx, floor_y - h - 9, 8, 6, body)
		if detail == 3:  # shop fronts: lit window, awning, sometimes a neon sign
			var open := rng.randf() < 0.6
			for wx in range(x + 2, x + w - 4, 5):  # panes, some behind shutters
				_fill(img, wx, floor_y - 6, 4, 4, warm.lerp(body, rng.randf_range(0.3, 0.55)) if open else body.lightened(0.1))
			for wx in range(x + 1, x + w - 1, 2):  # striped awning
				_fill(img, wx, floor_y - 8, 1, 2, NEONS[(x / 7) % NEONS.size()].lerp(body, 0.45 if open else 0.75))
			if rng.randf() < 0.5:
				_fill(img, x + 3, floor_y - 15 - rng.randi_range(0, 8), mini(w - 6, 14), 2, NEONS.pick_random())
		elif detail == 2 and rng.randf() < 0.3:  # a vertical sign down the side
			_fill(img, x + w - 3, floor_y - h + 6, 2, rng.randi_range(8, 16), NEONS.pick_random())
		x += int(w * rng.randf_range(0.65, 1.0)) + (rng.randi_range(0, 2) if detail < 3 else 0)
	layer.tex = ImageTexture.create_from_image(img)
	# Only antenna tips still against the sky (not swallowed by a later, taller building).
	layer.blinks = blinks.filter(func(b): return b.x < LOOP and (b.y < 1 or img.get_pixelv(Vector2i(b) - Vector2i(0, 1)).a == 0.0))


func _fill(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if r.has_area():
		img.fill_rect(r, c)
