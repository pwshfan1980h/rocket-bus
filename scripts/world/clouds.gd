class_name Clouds
extends RefCounted
## The low cloud deck that rolls in with rain, blizzards and ash. The murals have
## fair-weather clouds painted in, so a clear sky draws nothing here.
## Each cloud is baked once into a small texture: a clump of round puffs shaded like
## spheres, quantised to four tones with a 2x2 dither. They hang from the top of the
## sky, solid, so they never smear across the mountains.

const LOOP := 960.0
const BAYER := [0.0, 0.5, 0.75, 0.25]  # 2x2 ordered dither

var style := ""  ## "storm" | "snow" | "smoke" | ""
var overcast := false  ## a solid deck across the top of the sky
var _clouds: Array[Dictionary] = []  # {tex, x, bottom, speed, par, lift}
var _tones: Array[Color] = []
var _deck: ImageTexture

static var _baked := {}  # look -> Clouds; baking takes long enough to drop frames


## Clouds hold no per-sky state, so skies with the same look share one bake.
static func cached(biome: Dictionary, weather: String) -> Clouds:
	var key := "%s|%s|%s" % [biome.title, weather, biome.sky]
	if not _baked.has(key):
		_baked[key] = Clouds.new().setup(biome, weather)
	return _baked[key]


func setup(biome: Dictionary, weather: String) -> Clouds:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(biome.title + weather)
	var sky: Array[Color] = []
	for c in biome.sky:
		sky.append(Color(c))
	style = {"rain": "storm", "blizzard": "snow", "ash": "smoke"}.get(weather, "")
	overcast = style != ""
	if not overcast:
		return self
	_tones = _palette(style, sky)
	_deck = _bake_deck()
	var light := Vector3(signf(float(biome.sun.get("x", 240)) - 240.0) * 0.6, -0.75, 0.45).normalized()
	if style == "smoke":
		light = Vector3(0.0, 0.8, 0.5).normalized()  # lit from below by the lava
	var far_tones: Array[Color] = []
	for t in _tones:  # far clouds sink into the sky colour
		far_tones.append(t.lerp(sky[3], 0.4))
	for i in 9:
		var w := int(rng.randf_range(60, 120))
		_add(_bake(rng, w, int(w * rng.randf_range(0.3, 0.4)), far_tones, light), i * LOOP / 9.0 + rng.randf() * 60,
				rng.randf_range(58, 70), 0.012, rng.randf_range(1.5, 3.0), 0.25)
	for i in 8:
		var w := int(rng.randf_range(100, 190))
		_add(_bake(rng, w, int(w * rng.randf_range(0.26, 0.34)), _tones, light), i * LOOP / 8.0 + rng.randf() * 60,
				rng.randf_range(42, 56), 0.03, rng.randf_range(4.0, 7.0), 0.4)
	_clouds.sort_custom(func(a, b): return a.par < b.par)  # far first
	return self


func _add(tex: ImageTexture, x: float, bottom: float, par: float, speed: float, lift: float) -> void:
	_clouds.append({"tex": tex, "x": x, "bottom": bottom, "speed": speed, "par": par, "lift": lift})


## Draws behind the foothills. `horizon` is the screen y they sit on.
func draw(n: CanvasItem, horizon: float, cam_x: float, time: float, width: float) -> void:
	if not overcast:
		return
	for c in _clouds:
		var tex: ImageTexture = c.tex
		var w := float(tex.get_width())
		var x := fposmod(c.x - cam_x * c.par + time * c.speed, LOOP) - w
		# Clouds rise and fall less than the hills as the camera climbs: they're farther away.
		var y := roundf(c.bottom + (horizon - 176.0) * c.lift - tex.get_height())
		n.draw_texture(tex, Vector2(roundf(x), y))
	_draw_deck(n, time, width)


## A low, solid deck along the top with a scalloped underside, drifting slowly.
func _draw_deck(n: CanvasItem, time: float, width: float) -> void:
	var x := -fposmod(time * 3.0, LOOP)
	while x < width:
		n.draw_texture(_deck, Vector2(roundf(x), 0))
		x += LOOP


## The deck as one strip. Every wave fits LOOP a whole number of times, so it tiles.
func _bake_deck() -> ImageTexture:
	var img := Image.create(int(LOOP), 48, false, Image.FORMAT_RGBA8)
	for x in range(0, int(LOOP), 2):
		var u := x * TAU / LOOP
		var bottom := int(24.0 + sin(u * 7.0) * 7.0 + sin(u * 17.0 + 1.3) * 4.0 + absf(sin(u * 3.5)) * 10.0)
		img.fill_rect(Rect2i(x, 0, 2, bottom), _tones[0])
		img.fill_rect(Rect2i(x, bottom - 4, 2, 3), _tones[1])
		if (x / 2) % 2 == 0:
			img.fill_rect(Rect2i(x, bottom - 1, 2, 1), _tones[1])  # dithered lip
	return ImageTexture.create_from_image(img)


static func _palette(kind: String, sky: Array[Color]) -> Array[Color]:
	match kind:
		"storm":
			return _hex(["#2e3242", "#454a5c", "#5e6476", "#7e8496"], sky[0], 0.25)
		"snow":
			return _hex(["#4e586c", "#6c768c", "#8e98ae", "#b8c2d4"], sky[2], 0.2)
		"smoke":
			return _hex(["#1a0e10", "#2e1816", "#5e2a18", "#b44e1c"], sky[1], 0.1)
	return []


static func _hex(cols: Array, tint: Color, amount: float) -> Array[Color]:
	var out: Array[Color] = []
	for c in cols:
		out.append(Color(c).lerp(tint, amount))
	return out


## A hanging clump: puffs bulging down from a flat top, biggest in the middle, each
## shaded as a sphere. Built base-down, then flipped, so the light is flipped too.
static func _bake(rng: RandomNumberGenerator, w: int, h: int, tones: Array[Color], light: Vector3) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := h - 1.0
	light.y = -light.y
	var puffs: Array[Vector3] = []
	var n := maxi(3, w / 16)
	for i in n:
		var t := (i + 0.5) / n
		var r := h * 0.55 * (0.5 + 0.5 * sin(PI * t)) * rng.randf_range(0.8, 1.15)
		r = maxf(r, 4.0)
		var cx := lerpf(r, w - r, t) + rng.randf_range(-3, 3)
		puffs.append(Vector3(cx, base - r * rng.randf_range(0.35, 0.7), r))
	for i in maxi(1, n / 3):  # a few on top for a towering silhouette
		var r := h * rng.randf_range(0.28, 0.4)
		puffs.append(Vector3(w * rng.randf_range(0.3, 0.7), base - h * 0.55 - r * 0.2, r))
	for y in h:
		for x in w:
			var best := -1.0
			var nrm := Vector3.ZERO
			for p in puffs:
				var d := Vector2(x + 0.5 - p.x, y + 0.5 - p.y)
				var z2 := p.z * p.z - d.length_squared()
				if z2 > 0.0 and y <= base:
					var z := sqrt(z2)
					if z > best:
						best = z
						nrm = Vector3(d.x, d.y, z) / p.z
			if best < 0.0:
				continue
			var s := nrm.dot(light) * 0.7 + 0.12 + (float(y) / h) * 0.3
			s += (BAYER[(y % 2) * 2 + (x % 2)] - 0.375) * 0.12
			var k := clampi(int(s * 4.0), 0, 3)
			img.set_pixel(x, y, tones[k])
	img.flip_y()
	return ImageTexture.create_from_image(img)
