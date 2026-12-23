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
var mirror: CanvasLayer
var _warned_gates := {}
var falling: Array[Dictionary] = []


func _ready() -> void:
	road = level.world.terrain
	bus = level.bus
	kind = Biomes.base_name(level.def.biome)
	if kind == "snow":
		front = bus.chassis.position.x - 740
	if kind == "border":
		mirror = CanvasLayer.new()
		mirror.layer = 4
		add_child(mirror)
		mirror.hide()
		var portal := ColorRect.new()
		portal.size = Vector2(480, 270)
		portal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://assets/shaders/inversion.gdshader")
		portal.material = mat
		mirror.add_child(portal)
		var rim := ColorRect.new()
		rim.size = Vector2(480, 3)
		rim.color = Color("#7affd0", 0.55)
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mirror.add_child(rim)
		var rim_b := ColorRect.new()
		rim_b.position = Vector2(0, 267)
		rim_b.size = Vector2(480, 3)
		rim_b.color = Color("#7affd0", 0.55)
		rim_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mirror.add_child(rim_b)
	for g in road.gaps:
		if kind == "desert" and g.index % 2 == 1:
			_bridge(g)
		elif kind in ["desert", "jungle", "mountain", "snow"]:
			_platform(g)
		if kind == "mountain":
			rocks.append({"pos": Vector2(g.x1 + 270, road.surface_y(g.x1 + 270) - 330), "start": -1.0, "hit": false})
		if kind == "border":
			gates.append(Vector2(g.x0 - 330, g.x1 + 210))
		if kind == "volcano":
			g["pool"] = g.liquid_y


func _platform(g: Dictionary) -> void:
	var body := AnimatableBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var hit := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var width := 155.0 if kind == "jungle" else 110.0
	rect.size = Vector2(width, 7)
	hit.shape = rect
	hit.position.y = 3.5
	hit.one_way_collision = true
	body.add_child(hit)
	var center := Vector2((g.x0 + g.x1) * 0.5, minf(g.road_y, g.land_y) - 14)
	body.position = center
	var item := {"body": body, "hit": hit, "center": center, "width": width, "gap": g, "fall": -1.0}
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
		match kind:
			"desert":
				b.position = center + Vector2(64 * sin(phase), 3)

			"jungle":
				b.position = center + Vector2(29 * sin(phase), 8 * cos(phase * 2))
				b.rotation = 0.12 * sin(phase)
			"mountain":
				b.position = center + Vector2(70 * sin(phase), -24 * cos(phase))
			"snow":
				if absf(pos.x - center.x) < 65 and pos.y > center.y - 44 and item.fall < 0:
					item.fall = time
					Audio.play("creak_a", -6)
				if item.fall >= 0:
					var t := clampf(time - item.fall - 0.36, 0, 1.5)
					b.position = center + Vector2(0, 300 * t * t)
					item.hit.disabled = t > 0
					b.queue_redraw()
	if kind == "snow":
		front += maxf(210 + minf(time * 2, 105), bus.chassis.linear_velocity.x - 80) * dt
		front = maxf(front, pos.x - 870)
		if pos.x - front < 550:
			warning = "AVALANCHE"
		if pos.x - front < 38:
			return "avalanche"
	if kind == "mountain":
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
		for g in road.gaps:
			if absf(pos.x - g.x0) > 960:
				continue
			if kind == "volcano":
				g.liquid_y = g.pool - (sin(time * 2.7 + g.index) + 1) * 26
				g.trigger_y = g.liquid_y - 26
				if pos.x > g.x0 + 18 and pos.x < g.x0 + 110 and pos.y < g.road_y and not used.has(g.index):
					used[g.index] = true
					bus.chassis.apply_central_impulse(Vector2(0, -54) * bus.chassis.mass)
					Audio.play("rocket_ignite", -9, 1.3)
			elif pos.x > g.x0 and pos.x < g.x1 and pos.y < g.road_y - 90:
				for part in [bus.chassis] + Array(bus.wheels):
					part.apply_central_force(Vector2(18, -48) * part.mass)
	if kind == "border":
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
		if flipped != mirror.visible:
			Audio.play("comet_whoosh", -9)
		mirror.visible = flipped
	queue_redraw()
	return ""


func _draw() -> void:
	var x := bus.chassis.position.x
	if kind == "snow" and absf(front - x) < 1200:
		var y := road.surface_y(front)
		if is_nan(y):
			y = bus.chassis.position.y + 40
		for i in 28:
			draw_circle(Vector2(front - i * 18 + sin(time * 8 + i) * 8, y - i * 7), 35 + i * 2, Color("#c4e8ff"))
			draw_circle(Vector2(front - i * 18 - 12, y - i * 7 - 20), 29 + i * 2, Color("#f5fbff"))
	if kind == "mountain":
		for r in rocks:
			if r.hit or r.start < 0:
				continue
			draw_circle(r.pos, 21, Color("#301f32"))
			draw_circle(r.pos - Vector2(3, 4), 16, Color("#81656a"))
			draw_circle(r.pos - Vector2(7, 9), 7, Color("#bf9490"))
			draw_string(
				PixelFont.get_font(),
				Vector2(r.pos.x - 8, road.surface_y(r.pos.x) - 43),
				"!",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				24,
				Color("#ff3636")
			)
	for g in road.gaps:
		if absf(g.x0 - x) > 1300:
			continue
		match kind:
			"desert":
				if g.index % 2 == 0:
					var y: float = minf(g.road_y, g.land_y) + 45
					draw_line(Vector2(g.x0, y), Vector2(g.x1, y), Color("#22142c"), 6)
					for k in range(int(g.x0), int(g.x1), 34):
						draw_line(Vector2(k, y), Vector2(k + 30, y + 45), Color("#713b34"), 5)
						draw_line(Vector2(k, y), Vector2(k, y + 45), Color("#352237"), 5)
			"jungle":
				for i in 18:
					var p := Vector2(g.x0 + 24 + i * 8, g.lip_y - 270)
					draw_line(p, p + Vector2(0, 366), Color(0.3, 0.8, 1, 0.28 + 0.09 * (i % 4)), 9)
					var dy := fposmod(time * 300 + i * 107, 300)
					draw_rect(Rect2(p + Vector2(0, dy), Vector2(4, 24)), Color("#d9faffbb"))
			"mountain":
				draw_line(Vector2(g.x0, g.road_y - 120), Vector2(g.x1, g.land_y - 120), Color("#201a2d"), 4)
			"volcano":
				for i in 14:
					var dy := fposmod(time * 220 + i * 29, 144)
					draw_rect(
						Rect2(g.x0 + 26 + i * 6, g.liquid_y - dy, 7, 28), Color(1, 0.43 + 0.03 * i, 0.1, 1 - dy / 150)
					)
			"moon":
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


func _draw_platform(item: Dictionary) -> void:
	var b: AnimatableBody2D = item.body
	var w: float = item.width / 2
	var dark := Color("#21182c")
	b.draw_rect(Rect2(-w, 0, w * 2, 10), dark)
	match kind:
		"desert", "mountain":
			var col := Color("#e54836") if kind == "desert" else Color("#ffb92c")
			b.draw_rect(Rect2(-w, 3, w * 2, 43), col)
			b.draw_rect(Rect2(-w, 40, w * 2, 7), dark)
			for i in 5:
				b.draw_rect(Rect2(-w + 6 + i * 20, 8, 14, 15), Color("#34304c"))
				b.draw_rect(Rect2(-w + 6 + i * 20, 8, 14, 4), Color("#5ad6e1"))
			for s in [-1, 1]:
				b.draw_circle(Vector2(s * 37, 47), 9, dark)
				if kind == "mountain":
					b.draw_line(Vector2(s * 38, 0), Vector2(0, -118), dark, 3)
			b.draw_rect(Rect2(-w, 29, w * 2, 5), Color("#ffe9a2"))
		"jungle":
			for i in 12:
				b.draw_rect(Rect2(-w + i * 13, 0, 11, 10), Color("#d8984a"))
			for s in [-1, 1]:
				b.draw_line(Vector2(s * w, 0), Vector2(s * 120, -154), Color("#634124"), 5)
		"snow":
			b.draw_rect(Rect2(-w, 0, w * 2, 13), Color("#acffff"))
			if item.fall >= 0:
				for i in 5:
					b.draw_line(Vector2(i * 19 - 45, 0), Vector2(i * 19 - 38, 13), dark, 3)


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
	slab.draw_rect(Rect2(-width / 2, -7, width - 2, 16), Color("#372639"))
	slab.draw_rect(Rect2(-width / 2, -7, width - 2, 5), Color("#948493"))
	for i in 3:
		var a := Vector2(-width / 2 + 5 + i * width / 3, 7)
		slab.draw_line(a, a + Vector2(6, -8), Color("#ffb341"), 5)
