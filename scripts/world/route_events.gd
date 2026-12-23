class_name RouteEvents
extends Node2D
## Short moving safety nets inside gaps, plus biome-specific hazards.
var level: Node
var bus: Bus
var road: Terrain
var kind: String
var platforms: Array[Dictionary] = []
var time := 0.0
var front := -INF
var rocks: Array[Dictionary] = []
var warning := ""
var used := {}
var gates: Array[Vector2] = []
var flipped := false
var inversion: CanvasLayer  ## the flipped-colour screen between a pair of gates
var _warned_gates := {}
var falling: Array[Dictionary] = []
## Road Trip gives each gap its own instance, picks the hazard by name, and calls for an
## avalanche only where the route wants one.
var gaps: Array = []
var avalanche := false
var until := INF  ## Road Trip drops this instance once the bus is past here


func _ready() -> void:
	road = level.world.terrain
	bus = level.bus
	if gaps.is_empty() and not avalanche:
		gaps = road.gaps
		avalanche = Biomes.base_name(level.def.biome) == "snow"
	kind = gaps[0].biome if not gaps.is_empty() else "snow"
	if avalanche:
		front = bus.chassis.position.x - 740
	if gaps.any(func(g): return _what(g) == "gate"):
		inversion = CanvasLayer.new()
		inversion.layer = 4
		add_child(inversion)
		inversion.hide()
		var portal := ColorRect.new()
		portal.size = Vector2(480, 270)
		portal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/inversion.gdshader")
		portal.material = mat
		inversion.add_child(portal)
		var rim := ColorRect.new()
		rim.size = Vector2(480, 3)
		rim.color = Color("#7affd0", 0.55)
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inversion.add_child(rim)
		var rim_b := ColorRect.new()
		rim_b.position = Vector2(0, 267)
		rim_b.size = Vector2(480, 3)
		rim_b.color = Color("#7affd0", 0.55)
		rim_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inversion.add_child(rim_b)
	for g in gaps:
		match _what(g):
			"bridge":
				_bridge(g)
			"train", "swing", "cable", "floe":
				_platform(g)
			"gate":
				gates.append(Vector2(g.x0 - 330, g.x1 + 210))
			"geyser":
				if not g.has("pool"):
					g["pool"] = g.liquid_y
		if _what(g) in ["cable", "rocks"]:
			rocks.append({"pos": Vector2(g.x1 + 270, road.surface_y(g.x1 + 270) - 330), "start": -1.0, "hit": false})


## The hazard in a gap. Arcade leaves it to the world; Road Trip names it.
func _what(g: Dictionary) -> String:
	if g.event != "auto":
		return g.event
	match g.biome:
		"desert":
			return "bridge" if g.index % 2 == 1 else "train"
		"jungle":
			return "swing"
		"mountain":
			return "cable"
		"snow":
			return "floe"
		"volcano":
			return "geyser"
		"moon":
			return "sling"
		"border":
			return "gate"
	return ""


func _platform(g: Dictionary) -> void:
	var body := AnimatableBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var hit := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var what := _what(g)
	var width := 155.0 if what == "swing" else 110.0
	rect.size = Vector2(width, 7)
	hit.shape = rect
	hit.position.y = 3.5
	hit.one_way_collision = true
	body.add_child(hit)
	var center := Vector2((g.x0 + g.x1) * 0.5, minf(g.road_y, g.land_y) - 14)
	body.position = center
	var item := {"body": body, "hit": hit, "center": center, "width": width, "gap": g, "fall": -1.0, "what": what}
	platforms.append(item)
	body.draw.connect(_draw_platform.bind(item))
	add_child(body)


func step(dt: float) -> String:
	time += dt
	var pos := bus.chassis.position
	warning = ""
	for slab in falling:
		if pos.x > slab.x - 145 and slab.start < 0:
			slab.start = time
		if slab.start >= 0:
			var delay := time - float(slab.start)
			if delay > 1.9:
				continue
			slab.body.rotation = sin(delay * 48) * 0.03 if delay < 0.39 else (delay - 0.39) * 1.5
			if delay > 0.39:
				slab.body.position.y = slab.y + 390 * pow(delay - 0.39, 2)
				slab.hit.disabled = true
	for item in platforms:
		var b: AnimatableBody2D = item.body
		var center: Vector2 = item.center
		if absf(center.x - pos.x) > 1050:
			continue
		var phase: float = time * 1.85 + item.gap.index
		match item.what:
			"train":
				b.position = center + Vector2(64 * sin(phase), 3)

			"swing":
				b.position = center + Vector2(29 * sin(phase), 8 * cos(phase * 2))
				b.rotation = 0.12 * sin(phase)
			"cable":
				b.position = center + Vector2(70 * sin(phase), -24 * cos(phase))
			"floe":
				if absf(pos.x - center.x) < 65 and pos.y > center.y - 44 and item.fall < 0:
					item.fall = time
					Audio.play("creak_a", -6)
				if item.fall >= 0:
					var t := clampf(time - item.fall - 0.36, 0, 1.5)
					b.position = center + Vector2(0, 300 * t * t)
					item.hit.disabled = t > 0
					b.queue_redraw()
	if avalanche:
		front += maxf(210 + minf(time * 2, 105), bus.chassis.linear_velocity.x - 80) * dt
		front = maxf(front, pos.x - 870)
		if pos.x - front < 550:
			warning = "AVALANCHE"
		if pos.x - front < 38:
			return "avalanche"
	if not rocks.is_empty():
		for r in rocks:
			if r.hit:
				continue
			if pos.x > r.pos.x - 370 and r.start < 0:
				r.start = time
			if r.start < 0:
				continue
			var elapsed: float = time - r.start
			r.pos.y += dt * 710 * elapsed
			if elapsed < 1.1:
				warning = "ROCKFALL"
			if r.pos.distance_to(pos) < 53:
				bus.chassis.linear_velocity.x *= 0.72
				bus.fuel = maxf(0, bus.fuel - 8)
				Fx.shake(4)
				Audio.play("land_hard", -6)
				r.hit = true
			elif r.pos.y > road.surface_y(r.pos.x):
				r.hit = true
	if kind in ["volcano", "moon"]:
		for g in gaps:
			var what := _what(g)
			if absf(pos.x - g.x0) > 960 or what not in ["geyser", "sling"]:
				continue
			if what == "geyser":
				g.liquid_y = g.pool - (sin(time * 2.7 + g.index) + 1) * 26
				g.trigger_y = g.liquid_y - 26
				if pos.x > g.x0 + 18 and pos.x < g.x0 + 110 and pos.y < g.road_y and not used.has(g.index):
					used[g.index] = true
					bus.chassis.apply_central_impulse(Vector2(0, -54) * bus.chassis.mass)
					Audio.play("rocket_ignite", -9, 1.3)
			elif pos.x > g.x0 and pos.x < g.x1 and pos.y < g.road_y - 90:
				for part in [bus.chassis] + Array(bus.wheels):
					part.apply_central_force(Vector2(18, -48) * part.mass)
	if inversion:
		flipped = false
		for pair in gates:
			if pos.x >= pair.x - 420.0 and pos.x < pair.x:
				warning = "INVERSION"
				if not _warned_gates.has(pair.x):
					_warned_gates[pair.x] = true
					level._hint("INVERSION GATE AHEAD")
					Audio.play("ui_move", -6.0, 0.75)
			if pos.x >= pair.x and pos.x < pair.y:
				flipped = true
				warning = "INVERTED"
				break
		if flipped != inversion.visible:
			Audio.play("comet_whoosh", -9)
		inversion.visible = flipped
	queue_redraw()
	return ""


func _draw() -> void:
	var x := bus.chassis.position.x
	if avalanche and absf(front - x) < 1200:
		var y := road.surface_y(front)
		if is_nan(y):
			y = bus.chassis.position.y + 40
		for tone in 3:  # shaded underside, body, then lit crests, so the billows overlap
			for i in range(27, -1, -1):
				var roll := Vector2(sin(time * 8 + i) * 8, cos(time * 6 + i * 1.7) * 4)
				var at := Vector2(front - i * 18, y - i * 7) + roll
				var size := 36.0 + i * 2 + 5 * sin(i * 2.4)
				if tone == 0:
					draw_circle(at + Vector2(5, 7), size, Color("#7fa6d8"))
				elif tone == 1:
					draw_circle(at, size - 3, Color("#c4e0fa"))
				else:
					draw_circle(at + Vector2(-9, -13), size * 0.62, Color("#f5fbff"))
		for i in 26:  # chunks and powder thrown ahead of it
			var t := fposmod(time * 1.4 + i * 0.137, 1.0)
			var from := Vector2(front + 10 + (i * 29) % 60, y - 20 - (i * 17) % 70)
			var at := from + Vector2(70 * t, -46 * t + 90 * t * t)
			var size := 2.0 + (i % 4)
			draw_rect(Rect2(at, Vector2(size, size)), Color(1, 1, 1, 1.0 - t * 0.7))
			if i % 5 == 0:
				draw_rect(Rect2(at + Vector2(1, size), Vector2(size, 1)), Color("#7fa6d8"))
	if not rocks.is_empty():
		for r in rocks:
			if r.hit or r.start < 0:
				continue
			_boulder(r.pos, (time - r.start) * 5.0)
			draw_string(
				PixelFont.get_font(),
				Vector2(r.pos.x - 8, road.surface_y(r.pos.x) - 43),
				"!",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				24,
				Color("#ff3636")
			)
	for g in gaps:
		if absf(g.x0 - x) > 1300:
			continue
		match _what(g):
			"train":
				_trestle(g.x0, g.x1, minf(g.road_y, g.land_y) + 45)
			"swing":
				_falls(Vector2(g.x0 + 24, g.lip_y - 270), 146, 366)
			"cable":
				var a := Vector2(g.x0, g.road_y - 120)
				var b := Vector2(g.x1, g.land_y - 120)
				for k in 2:  # track rope and haul rope
					draw_line(a + Vector2(0, k * 7), b + Vector2(0, k * 7), Color("#201a2d"), 4 - k * 2)
					draw_line(a + Vector2(0, k * 7 - 1), b + Vector2(0, k * 7 - 1), Color("#8a84a4"), 1)
				for end in [[a, g.road_y], [b, g.land_y]]:  # lattice pylons at each lip
					for side in [-7, 7]:
						draw_line(end[0] + Vector2(side * 0.4, -6), Vector2(end[0].x + side, end[1]), Color("#201a2d"), 3)
					for k in 8:
						var py: float = end[0].y + k * 15
						var w := 3.0 + k * 0.5
						draw_line(Vector2(end[0].x - w, py), Vector2(end[0].x + w, py + 13), Color("#4e4866"), 2)
					draw_rect(Rect2(end[0].x - 10, end[0].y - 8, 20, 5), Color("#ffb92c"))
			"geyser":
				_geyser(Vector2(g.x0 + 64, g.liquid_y), 150.0 + 20.0 * sin(time * 2.7 + g.index))
			"sling":
				for i in 5:
					var pt := Vector2(lerpf(g.x0, g.x1, 0.1 + i * 0.2), g.road_y - 110)
					draw_arc(pt, 23, 0, TAU, 20, Color("#79faff77"), 3)
					draw_line(pt + Vector2(0, 6), pt + Vector2(0, -10), Color("#acffff"), 3)
					draw_line(pt + Vector2(0, -10), pt + Vector2(-6, -4), Color.WHITE, 3)
	for pair in gates:
		for gx in [pair.x, pair.y]:
			if absf(x - gx) > 900:
				continue
			var y := road.surface_y(gx)
			for i in 4:
				draw_arc(
					Vector2(gx, y - 68),
					68 + i * 4,
					0,
					TAU,
					32,
					Color.from_hsv(fposmod(time * 0.4 + i * 0.08, 1), 0.75, 1),
					3
				)


## A curtain of water: a sheer body, falling streaks of three weights, and foam.
func _falls(at: Vector2, width: float, height: float) -> void:
	draw_rect(Rect2(at, Vector2(width, height)), Color(0.35, 0.78, 0.95, 0.24))
	for i in int(width / 6.0):
		var x := at.x + i * 6
		var n := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		draw_rect(Rect2(x, at.y, 2, height), Color(0.75, 0.95, 1.0, 0.05 + 0.16 * n))
		for k in 2:
			var length := 18.0 + n * 40.0
			var y := fposmod(time * (260 + n * 140) + k * height / 2.0 + n * 300, height + length) - length
			var top := maxf(y, 0.0)
			var tall := minf(y + length, height) - top
			if tall > 0:
				draw_rect(Rect2(x, at.y + top, 3 + int(n * 3.0), tall), Color(0.88, 0.98, 1.0, 0.22 + 0.3 * n))
	for i in 22:  # spray where it lands
		var t := fposmod(time * 1.3 + i * 0.173, 1.0)
		var p := at + Vector2(fposmod(i * 41.0, width), height)
		draw_rect(Rect2(p + Vector2((i % 5 - 2) * 10 * t, -34 * t + 30 * t * t), Vector2(5, 5) * (1.2 - t)), Color(0.94, 1, 1, 0.8 * (1.0 - t)))


## The lava jet that lifts the bus: a tapering column with a white-hot core.
func _geyser(at: Vector2, height: float) -> void:
	var rows := int(height / 5.0)
	for tone in 3:
		for i in rows:
			var t := float(i) / rows
			var wave := sin(time * 11.0 - i * 0.55) * (1.5 + 5.0 * t)
			var half: float = [27.0, 18.0, 8.0][tone] * (1.0 - t * 0.72) * (0.85 + 0.15 * sin(time * 17.0 + i * 1.9))
			if tone == 2 and t > 0.7:
				break
			var col: Color = [Color("#c8300c"), Color("#ff8a1e"), Color("#fff0a0")][tone]
			draw_rect(Rect2(at.x + wave - half, at.y - i * 5 - 5, half * 2, 5), Color(col, (0.75 - 0.6 * t) if tone < 2 else 0.9 - t))
	for i in 16:  # gobs arcing off the top
		var t := fposmod(time * 0.9 + i * 0.219, 1.0)
		var side := (i % 7 - 3) * 13.0
		var p := at + Vector2(side * t, -height * (0.55 + 0.75 * t - 1.1 * t * t))
		var size := 5.0 - 3.0 * t
		draw_rect(Rect2(p, Vector2(size, size)), Color("#ffd060") if t < 0.45 else Color("#e0481a"))


func _boulder(at: Vector2, turn: float) -> void:
	var ink := Color("#301f32")
	var hull := PackedVector2Array()
	for k in 11:
		hull.append(at + Vector2.from_angle(turn + k * TAU / 11) * (20 + 2.5 * sin(k * 2.9)))
	draw_colored_polygon(hull, ink)
	for ring in [[17.0, Vector2(-1, -2), "#6a5258"], [13.5, Vector2(-3, -5), "#8c7074"], [8.0, Vector2(-6, -8), "#bf9e98"]]:
		var pts := PackedVector2Array()
		for k in 9:
			pts.append(at + ring[1] + Vector2.from_angle(turn + k * TAU / 9) * (ring[0] + 2 * sin(k * 2.3)))
		draw_colored_polygon(pts, Color(ring[2]))
	for k in 3:  # cracks that tumble with it
		var v := Vector2.from_angle(turn + k * 2.1)
		draw_polyline(PackedVector2Array([at + v * 4, at + v.rotated(0.35) * 10, at + v * 16]), ink, 2)
	for k in 5:  # grit streaming off
		draw_rect(Rect2(at + Vector2(sin(k * 2.0 + turn) * 16, -24 - k * 9), Vector2(3, 3)), Color(0.62, 0.52, 0.52, 0.8 - k * 0.14))


## The freight line below a desert gap: rails, sleepers and a braced timber trestle.
func _trestle(x0: float, x1: float, y: float) -> void:
	var ink := Color("#22142c")
	var wood := Color("#713b34")
	var lit := Color("#a8604a")
	for k in range(int(x0), int(x1), 40):
		var w := minf(40, x1 - k)
		for leg in [0, 3]:
			draw_line(Vector2(k + leg, y + 4), Vector2(k + leg - 4, y + 260), ink, 7)
			draw_line(Vector2(k + leg, y + 4), Vector2(k + leg - 4, y + 260), wood.darkened(0.2), 4)
		for j in 4:
			var top := y + 8 + j * 62
			draw_line(Vector2(k, top), Vector2(k + w, top + 56), ink, 5)
			draw_line(Vector2(k, top), Vector2(k + w, top + 56), wood.darkened(j * 0.16), 3)
			draw_line(Vector2(k + w, top), Vector2(k, top + 56), wood.darkened(0.25 + j * 0.14), 3)
			draw_rect(Rect2(k - 2, top + 57, w + 4, 5), ink)
			draw_rect(Rect2(k - 2, top + 57, w + 4, 2), wood.darkened(j * 0.16))
			draw_rect(Rect2(k - 1, top + 58, 2, 2), Color("#e0b088"))
	draw_rect(Rect2(x0, y - 1, x1 - x0, 9), ink)
	draw_rect(Rect2(x0, y + 1, x1 - x0, 5), wood)
	draw_rect(Rect2(x0, y + 1, x1 - x0, 1), lit)
	for k in range(int(x0) + 4, int(x1) - 4, 9):
		draw_rect(Rect2(k, y - 3, 5, 3), wood.darkened(0.3))
	draw_rect(Rect2(x0, y - 5, x1 - x0, 2), Color("#8a8298"))
	draw_rect(Rect2(x0, y - 5, x1 - x0, 1), Color("#d8d0e0"))


func _draw_platform(item: Dictionary) -> void:
	var b: AnimatableBody2D = item.body
	var w: float = item.width / 2
	var dark := Color("#21182c")
	match item.what:
		"train", "cable":
			var cable: bool = item.what == "cable"
			var col := Color("#e54836") if not cable else Color("#ffb92c")
			if cable:  # hanger and grip wheels
				b.draw_line(Vector2(-26, 0), Vector2(-6, -108), dark, 4)
				b.draw_line(Vector2(26, 0), Vector2(6, -108), dark, 4)
				b.draw_line(Vector2(-25, 0), Vector2(-5, -108), Color("#8a84a4"), 1)
				b.draw_rect(Rect2(-14, -114, 28, 8), dark)
				for s in [-9, 9]:
					b.draw_circle(Vector2(s, -114), 5, dark)
					b.draw_circle(Vector2(s, -114), 2, Color("#d8d0e0"))
			b.draw_rect(Rect2(-w - 2, 2, w * 2 + 4, 46), dark)
			b.draw_rect(Rect2(-w, 4, w * 2, 42), col)
			b.draw_rect(Rect2(-w, 4, w * 2, 2), col.lightened(0.45))
			b.draw_rect(Rect2(-w, 38, w * 2, 8), col.darkened(0.35))
			for i in int(w * 2 / 6):  # corrugated flank
				b.draw_rect(Rect2(-w + i * 6, 34, 1, 11), col.darkened(0.45))
			for i in 5:
				var x := -w + 6 + i * 20
				var door := i == 2
				b.draw_rect(Rect2(x - 1, 9, 16, 35 if door else 17), dark)
				b.draw_rect(Rect2(x, 10, 14, 15), Color("#ffd88a") if (i + int(item.gap.index)) % 3 else Color("#3a5a7a"))
				b.draw_rect(Rect2(x, 10, 14, 3), Color("#fff4c8") if (i + int(item.gap.index)) % 3 else Color("#8ad0e8"))
				if door:
					b.draw_rect(Rect2(x, 27, 14, 16), col.darkened(0.2))
					b.draw_rect(Rect2(x + 6, 10, 2, 33), dark)
				elif i != 0:  # someone looking out
					b.draw_rect(Rect2(x + 5, 17, 5, 5), Color("#3a2434"))
					b.draw_rect(Rect2(x + 3, 21, 9, 4), Color("#3a2434"))
			b.draw_rect(Rect2(-w, 28, w * 2, 4), Color("#ffe9a2"))
			b.draw_rect(Rect2(-w, 32, w * 2, 1), dark)
			# The roof is what the bus lands on.
			b.draw_rect(Rect2(-w - 3, 0, w * 2 + 6, 5), dark)
			b.draw_rect(Rect2(-w - 2, 0, w * 2 + 4, 2), Color("#b8b0c8"))
			for i in 6:
				b.draw_rect(Rect2(-w + 4 + i * 19, 2, 9, 2), Color("#5a5470"))
			if not cable:
				for s in [-1, 1]:
					b.draw_rect(Rect2(s * 34 - 15, 46, 30, 4), dark)
					for x in [-9, 9]:
						b.draw_circle(Vector2(s * 34 + x, 51), 7, dark)
						b.draw_circle(Vector2(s * 34 + x, 51), 4, Color("#8a8298"))
						b.draw_circle(Vector2(s * 34 + x, 51), 1.5, dark)
				for s in [-1, 1]:  # buffers
					b.draw_rect(Rect2(s * (w + 4) - 3, 40, 6, 3), dark)
					b.draw_rect(Rect2(s * (w + 7) - 1, 37, 3, 9), Color("#8a8298"))
			else:
				b.draw_rect(Rect2(-w + 8, 48, w * 2 - 16, 4), dark)
		"swing":
			b.draw_rect(Rect2(-w, 8, w * 2, 5), dark)
			for i in int(w * 2 / 13):  # planks, each with its own grain
				var tone := Color("#d8984a").darkened(0.22 * fposmod(sin(i * 12.9) * 43758.5, 1.0))
				b.draw_rect(Rect2(-w + i * 13, 0, 12, 10), dark)
				b.draw_rect(Rect2(-w + i * 13, 0, 11, 9), tone)
				b.draw_rect(Rect2(-w + i * 13, 0, 11, 2), tone.lightened(0.35))
				b.draw_rect(Rect2(-w + i * 13 + 2, 5, 6, 1), tone.darkened(0.35))
				b.draw_rect(Rect2(-w + i * 13 + 5, 2, 1, 1), dark)
			for s in [-1, 1]:  # twisted ropes with leaves caught on them
				var foot := Vector2(s * w, 2)
				var head := Vector2(s * 120, -154)
				b.draw_line(foot, head, Color("#3a2618"), 5)
				for i in 26:
					var at := foot.lerp(head, i / 26.0)
					b.draw_line(at + Vector2(-2, 1), at + Vector2(2, -2), Color("#b8895a"), 2)
					if i % 6 == 3:
						b.draw_rect(Rect2(at + Vector2(1, -2), Vector2(7, 3)), Color("#4aa048"))
				b.draw_rect(Rect2(foot - Vector2(4, 3), Vector2(8, 7)), Color("#8a5a38"))
		"floe":
			b.draw_rect(Rect2(-w - 2, -1, w * 2 + 4, 16), Color("#3a6aa8"))
			b.draw_rect(Rect2(-w, 0, w * 2, 13), Color("#86c8f4"))
			b.draw_rect(Rect2(-w, 0, w * 2, 3), Color("#f0fbff"))
			for i in int(w * 2 / 11):
				var drip := 3 + (i * 7) % 11
				b.draw_rect(Rect2(-w + 2 + i * 11, 13, 4, drip), Color("#a8dcff"))
				b.draw_rect(Rect2(-w + 3 + i * 11, 13 + drip, 2, 4), Color("#d8f4ff"))
				b.draw_line(Vector2(-w + 3 + i * 11, 5), Vector2(-w + 9 + i * 11, 11), Color("#c8ecff"), 1)
			if item.fall >= 0:
				for i in 5:
					b.draw_polyline(
						PackedVector2Array([Vector2(i * 19 - 45, 0), Vector2(i * 19 - 40, 5), Vector2(i * 19 - 43, 8), Vector2(i * 19 - 37, 14)]),
						dark, 2
					)


func _bridge(g: Dictionary) -> void:
	var width: float = (g.x1 - g.x0) / 6.0
	for i in 6:
		var slab := AnimatableBody2D.new()
		var hit := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(width - 2, 14)
		hit.shape = rect
		hit.one_way_collision = true
		slab.add_child(hit)
		slab.position = Vector2(g.x0 + (i + 0.5) * width, lerpf(g.road_y, g.land_y, (i + 0.5) / 6.0) + 7)
		slab.draw.connect(_draw_slab.bind(slab, width))
		falling.append({"x": slab.position.x, "y": slab.position.y, "body": slab, "hit": hit, "start": -1.0})
		add_child(slab)


func _draw_slab(slab: Node2D, width: float) -> void:
	var x := -width / 2
	slab.draw_rect(Rect2(x - 1, -8, width, 18), Color("#241628"))
	slab.draw_rect(Rect2(x, -7, width - 2, 15), Color("#4a3448"))
	slab.draw_rect(Rect2(x, -7, width - 2, 5), Color("#7c6e80"))
	slab.draw_rect(Rect2(x, -7, width - 2, 1), Color("#c8bccc"))
	for i in int(width / 5.0):  # aggregate in the deck
		slab.draw_rect(Rect2(x + 2 + i * 5, -5 + (i * 3) % 3, 2, 1), Color("#5a4c60"))
	for i in int(width / 12.0):
		var a := Vector2(x + 3 + i * 12, 7)
		slab.draw_colored_polygon(
			PackedVector2Array([a, a + Vector2(5, 0), a + Vector2(10, -7), a + Vector2(5, -7)]), Color("#ffb341")
		)
	slab.draw_polyline(
		PackedVector2Array([Vector2(x + width * 0.55, -7), Vector2(x + width * 0.5, -1), Vector2(x + width * 0.58, 8)]),
		Color("#241628"), 1
	)
	for side in [x + 1, x + width - 6]:  # torn rebar
		slab.draw_rect(Rect2(side, 8, 2, 5), Color("#a8604a"))
		slab.draw_rect(Rect2(side + 3, 8, 1, 3), Color("#a8604a"))
