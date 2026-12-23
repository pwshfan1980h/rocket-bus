class_name Terrain
extends Node2D
## Builds a level's road from a list of segments: drivable islands (with
## collision), wooden ramps, and the gaps between them.
##
## Segments (lengths in px, +y is down):
##   {"t": "flat", "len": 400}
##   {"t": "hill", "len": 300, "amp": 20, "waves": 1}   smooth bumps
##   {"t": "slope", "len": 300, "dy": -60}              ease up/down
##   {"t": "landing", "len": 360, "dy": 110}            downhill landing: steepest at the start, levels out
##   {"t": "ramp", "len": 150, "rise": 50}              must be followed by a gap ("kerb": true = a low
##                                                      rock lip that keeps a slow bus level as it leaves)
##   {"t": "kicker", "len": 90, "rise": 20}             little ramp on the road (no gap): free airtime
##   {"t": "stop", "len": 240, "dy": -60, "board": 2, "drop": 1, "name": "MAIN ST"}
##                                                      bus stop on a straight grade (stop inside to board / drop)
##   {"t": "gap", "len": 240, "dy": 0, "kind": "chasm"} kind: chasm|water|swamp|ice|lava
##   {"t": "fuel"}                                      fuel can at this spot
##   {"t": "mud", "len": 200} / {"t": "ice", "len": 200}  flat road with a mud / ice patch
##   {"t": "checkpoint"}                                checkpoint banner at this spot
##   {"t": "finish", "len": 300}                        bus stop + finish line
##   {"t": "look", "biome": "snow@dawn", "blend": 4500}  Road Trip: the world changes to this over the
##                                                      next `blend` px (one island must span it)
##
## Arcade builds every island at once. Road Trip lays the whole route out as points, then
## calls stream_to() so only the islands near the bus have nodes.

const SHADER := preload("res://assets/shaders/terrain.gdshader")
const SURFACE_SHADER := preload("res://assets/shaders/road_surface.gdshader")
const FAR_EDGE := Vector2(9, -14)
const SURFACE_DEPTH := 18.0  ## road + roadbed band drawn over the soil
const RUNWAY := 700.0  # road behind the start line (the bus drives in from here)
const DEPTH := 2600.0  ## ground goes far down so falling never shows sky under the level
const LIQUIDS := ["water", "swamp", "ice", "lava"]
const STOP_PAD := 4.0  ## the stopping area is raised this much above the road
const STOP_PAD_RAMP := 28.0
const STRIP_STEP := 4.0  ## world px per texel of the height strips

var biome: Dictionary
var islands: Array[Dictionary] = []
var gaps: Array[Dictionary] = []
var ramps: Array[Dictionary] = []
var pickups: Array[Vector2] = []
var zones: Array[Dictionary] = []  # {"x0", "x1", "kind": "mud"|"ice"}
var checkpoints: Array[float] = []
var stops: Array[Dictionary] = []  # {"x0", "x1", "board", "drop", "name", "done"}
var signs: Array[Vector2] = []
var slides: Array[Vector2] = []  # Road Trip avalanche runs: start, end
var advice: Array[Vector2] = []  # Road Trip speed plates: x, px/s
var looks: Array[Dictionary] = []  # {"x", "x1", "biome", "weather", "music"}, west to east
var streaming := false
var finish_x := 0.0
var end_x := 0.0
var road_top := 0.0  # highest road point (smallest y)
var road_bottom := 0.0

var _x := 0.0
var _y := 0.0
var _road_y := 0.0  # road height ignoring ramps
var _cur: PackedVector2Array
var _cur_ramps: Array = []
var _time := 0.0
var _barriers: Array[Vector2] = []
var _surface_mats: Array[ShaderMaterial] = []
var _layers: Array[Node2D] = []  # far walls, liquids, ground, details: back to front
var _last_island := 0


func build(segments: Array, biome_name: String) -> Terrain:
	biome = Biomes.get_biome(biome_name)
	looks = [{"i": 0, "x": -INF, "x1": -INF, "biome": biome_name, "weather": "", "music": ""}]
	_x = -RUNWAY
	_cur = PackedVector2Array([Vector2(_x, 0)])
	_add_flat(RUNWAY)
	for seg in segments:
		match seg.t:
			"flat":
				_add_flat(seg.len)
			"hill":
				var y0 := _y
				_add_curve(seg.len, func(t): return y0 - seg.amp * (1.0 - cos(TAU * seg.get("waves", 1) * t)) / 2.0)
			"landing":
				var y0 := _y
				_add_curve(seg.len, func(t): return y0 + seg.dy * (1.0 - pow(1.0 - t, 2.2)))
				_road_y = _y
			"slope":
				var y0 := _y
				_add_curve(seg.len, func(t): return y0 + seg.dy * (1.0 - cos(PI * t)) / 2.0)
				_road_y = _y
			"ramp":
				var base := _y
				var x0 := _x
				# A curved "kicker": gentle at the bottom, steepest at the lip, so the bus
				# leaves nose-up instead of tipping over the top. Ends at the peak (no flat lip).
				_add_curve(seg.len, func(t): return base - seg.rise * ramp_profile(t))
				var r := {"x0": x0, "x1": x0 + seg.len, "lip_x": _x, "top_y": _y, "base_y": base, "kerb": seg.get("kerb", false)}
				ramps.append(r)
				_cur_ramps.append(r)
				if not r.kerb:
					signs.append(Vector2(x0 - 150, base))
			"kicker":
				var base := _y
				var x0 := _x
				_add_curve(seg.len, func(t): return base - seg.rise * ramp_profile(t))
				var r := {"x0": x0, "x1": x0 + seg.len, "lip_x": _x, "top_y": _y, "base_y": base, "kicker": true, "comet": seg.get("comet", false)}
				ramps.append(r)
				_cur_ramps.append(r)
				_add_point(_x + 3, base)  # straight back down to the road behind the lip
			"gap":
				if _cur_ramps.is_empty() or _cur_ramps[-1].lip_x != _x:
					signs.append(Vector2(_x - 150, _y))  # a drop-off (no ramp) still gets a warning sign
				_close_island()
				var lip_y := _y
				var land_y: float = _road_y + seg.get("dy", 0.0)
				var kind: String = seg.get("kind", "chasm")
				var low := maxf(_road_y, land_y)
				var gap := {
					"x0": _x, "x1": _x + seg.len, "lip_y": lip_y, "road_y": _road_y,
					"land_y": land_y, "kind": kind, "index": gaps.size(),
					"liquid_y": low + 46.0, "event": seg.get("event", "auto"), "v": seg.get("v", 440.0),
					"biome": Biomes.base_name(looks[-1].biome), "tag": seg.get("tag", ""),
				}
				gap.trigger_y = gap.liquid_y - 26.0 if kind in LIQUIDS else low + 170.0
				gaps.append(gap)
				_x += seg.len
				_y = land_y
				_road_y = land_y
				_cur = PackedVector2Array([Vector2(_x, _y)])
			"fuel":
				pickups.append(Vector2(_x, _y - 30))
			"checkpoint":
				checkpoints.append(_x)
			"avalanche":
				slides.append(Vector2(_x, INF))
			"avalanche_end":
				slides[-1].y = _x
			"advice":
				advice.append(Vector2(_x, seg.v))
			"stop":
				var y0 := _y
				var x0 := _x
				var dy: float = seg.get("dy", 0.0)
				var length: float = seg.len
				# A low concrete pad: the road rises STOP_PAD px over a short ramp at each end.
				_add_curve(length, func(t): return y0 + dy * t - STOP_PAD * smoothstep(0.0, 1.0,
						minf(t, 1.0 - t) * length / STOP_PAD_RAMP))
				_road_y = _y
				stops.append({"x0": x0, "x1": _x, "board": seg.get("board", 0), "drop": seg.get("drop", 0),
					"name": seg.get("name", "BUS STOP"), "done": false})
			"mud", "ice":
				zones.append({"x0": _x, "x1": _x + seg.len, "kind": seg.t})
				_add_flat(seg.len)
			"look":
				looks.append({"i": looks.size(), "x": _x, "x1": _x + seg.get("blend", 4000.0), "biome": seg.biome,
					"weather": seg.get("weather", ""), "music": seg.get("music", "")})
			"finish":
				finish_x = _x + 90
				_add_flat(seg.len)
	_add_flat(1600)  # run-out: the bus drives off-screen after the finish
	end_x = _x
	_close_island()
	_add_barrier(-RUNWAY)
	for isl in islands:
		for p in isl.pts:
			road_top = minf(road_top, p.y)
			road_bottom = maxf(road_bottom, p.y)
	_build_nodes()
	return self


func _add_barrier(x: float) -> void:
	var y := surface_y(x + 10)
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 400)
	cs.shape = rect
	cs.position = Vector2(x + 10, y - 200)
	wall.add_child(cs)
	add_child(wall)
	_barriers.append(Vector2(x, y))


## Rain: the road goes dark and glossy, with puddles that shimmer.
func set_wet(on: bool) -> void:
	for mat in _surface_mats:
		mat.set_shader_parameter("wet", on)


## Which look rules at x: {"from", "to", "t"}. t climbs 0..1 through a blend.
func look_at_x(x: float) -> Dictionary:
	var i := looks.size() - 1
	while i > 0 and looks[i].x > x:
		i -= 1
	if i == 0:
		return {"from": looks[0], "to": looks[0], "t": 1.0}
	var t := clampf((x - looks[i].x) / maxf(1.0, looks[i].x1 - looks[i].x), 0.0, 1.0)
	return {"from": looks[i - 1], "to": looks[i], "t": t}


## The world at x. Inside a blend, `roll` (0..1) picks a side: feed it random numbers
## and cacti thin out as ferns appear.
func biome_at(x: float, roll := 0.5) -> Dictionary:
	if looks.size() == 1:
		return biome
	var l := look_at_x(x)
	return Biomes.get_biome(l.to.biome if roll < l.t else l.from.biome)


## Index of the island under x, or -1 over a gap. The last answer is usually still right.
func island_at(x: float) -> int:
	if _last_island < islands.size():
		var last := islands[_last_island]
		if x >= last.x0 and x <= last.x1:
			return _last_island
	var low := 0
	var high := islands.size() - 1
	while low <= high:
		var mid := (low + high) / 2
		if x < islands[mid].x0:
			high = mid - 1
		elif x > islands[mid].x1:
			low = mid + 1
		else:
			_last_island = mid
			return mid
	return -1


## Road height at x (the island's collision surface), or NAN over a gap.
func surface_y(x: float) -> float:
	var i := island_at(x)
	return NAN if i < 0 else _line_y(islands[i].pts, x)


## Road height ignoring ramps (where decorations may stand).
func ground_y(x: float) -> float:
	var i := island_at(x)
	if i < 0:
		return NAN
	for r in islands[i].ramps:
		if x >= r.x0 - 4 and x <= r.lip_x + 4:
			return NAN
	return _line_y(islands[i].pts, x)


## "mud", "ice" or "" for the road surface at x.
func zone_at(x: float) -> String:
	for z in zones:
		if x >= z.x0 and x <= z.x1:
			return z.kind
	return ""


func gap_at(x: float) -> Dictionary:
	var g := next_gap(x)
	return g if not g.is_empty() and x > g.x0 else {}


## The gap at or after x ({} past the last one).
func next_gap(x: float) -> Dictionary:
	var low := 0
	var high := gaps.size()
	while low < high:
		var mid := (low + high) / 2
		if gaps[mid].x1 <= x:
			low = mid + 1
		else:
			high = mid
	return gaps[low] if low < gaps.size() else {}


func start_position() -> Vector2:
	return Vector2(0, surface_y(0) - 31)


# --- Build helpers -------------------------------------------------------------

func _add_point(x: float, y: float) -> void:
	_x = x
	_y = y
	if x > _cur[-1].x:
		_cur.append(Vector2(x, y))


func _add_flat(length: float) -> void:
	_add_point(_x + length, _y)


func _add_curve(length: float, fn: Callable) -> void:
	var x0 := _x
	var steps := maxi(2, int(length / 8))
	for i in range(1, steps + 1):
		var t := float(i) / steps
		_add_point(x0 + length * t, fn.call(t))


func _close_island() -> void:
	islands.append({"pts": _cur, "x0": _cur[0].x, "x1": _cur[-1].x, "ramps": _cur_ramps})
	_cur_ramps = []


func _build_nodes() -> void:
	for layer_name in ["Gaps", "Liquids", "Ground", "Details"]:
		var layer := Node2D.new()
		layer.name = layer_name
		add_child(layer)
		_layers.append(layer)
	var posts := Node2D.new()
	posts.draw.connect(_draw_barriers.bind(posts))
	add_child(posts)
	if streaming:
		return
	for i in islands.size():
		_spawn_island(i)


## Road Trip: builds the islands around x and drops the ones left behind. One new island
## a call, so nothing hitches, unless `now` (a respawn needs the ground under it).
func stream_to(x: float, now := false) -> void:
	for i in islands.size():
		var isl := islands[i]
		var near: bool = isl.x1 > x - 2600.0 and isl.x0 < x + 4600.0
		if near and not isl.has("nodes"):
			_spawn_island(i)
			if not now:
				return
		elif isl.has("nodes") and (isl.x1 < x - 3400.0 or isl.x0 > x + 6000.0):
			for n in isl.nodes:
				n.queue_free()
			isl.erase("nodes")


## One island: ground, road, collision and details, plus the gap on its far side.
func _spawn_island(index: int) -> void:
	var isl := islands[index]
	var nodes: Array[Node] = []
	isl.nodes = nodes
	var from := biome_at(isl.x0)
	var ground := _ground_line(isl)
	var strip := _height_strip(isl, ground)
	var bottom := road_bottom + DEPTH
	var poly := ground.duplicate()
	if from.get("floating", false):
		bottom = road_bottom + 40.0
		var span: float = isl.x1 - isl.x0
		var steps := maxi(4, int(span / 30.0))
		var dx := span / steps
		for k in range(steps, -1, -1):  # rocky underside, deepest in the middle
			var t := float(k) / steps
			var x: float = lerpf(isl.x0, isl.x1, t)
			var depth := 20.0 + (1.0 - absf(t - 0.5) * 2.0) * minf(220.0, span * 0.25) + float((k * 37) % 17)
			# Hang below the lowest road point nearby, so the underside never cuts up
			# through a steep stretch (e.g. the climb to a ramp lip at the island's end).
			var low := _line_y(ground, x)
			for s in [-dx, -dx * 0.5, dx * 0.5, dx]:
				low = maxf(low, _line_y(ground, clampf(x + s, isl.x0, isl.x1)))
			poly.append(Vector2(x, low + depth))
	else:
		poly.append(Vector2(isl.x1, bottom))
		poly.append(Vector2(isl.x0, bottom))
	if Geometry2D.triangulate_polygon(poly).is_empty():
		push_warning("terrain body triangulation failed: island %d..%d, %d pts" % [isl.x0, isl.x1, poly.size()])
	var mesh := _surface_mesh(ground)
	# The world the island starts in, then each world that creeps over it, in patches.
	var coats := [{"biome": from, "x0": -1e9, "x1": -1e9}]
	for l in looks:
		if l.x >= isl.x0 and l.x < isl.x1 and Biomes.get_biome(l.biome).title != coats[-1].biome.title:
			coats.append({"biome": Biomes.get_biome(l.biome), "x0": l.x - isl.x0, "x1": l.x1 - isl.x0})
	for coat in coats:
		var body := Polygon2D.new()
		body.polygon = poly
		body.material = _ground_material(coat, isl.x0, strip)
		_keep(body, 2, nodes)
	for coat in coats:
		var surface := MeshInstance2D.new()
		var mat := _surface_material(coat)
		mat.set_shader_parameter("wet", streaming and look_at_x(isl.x0).to.weather == "rain")
		_surface_mats.append(mat)
		surface.mesh = mesh
		surface.material = mat
		surface.tree_exiting.connect(func(): _surface_mats.erase(mat))
		_keep(surface, 2, nodes)
	var phys := PhysicsMaterial.new()
	phys.friction = biome_at((isl.x0 + isl.x1) * 0.5).friction
	_keep(_collision(isl, bottom, phys), 2, nodes)
	var details := Node2D.new()
	details.draw.connect(_draw_details.bind(details, isl))
	_keep(details, 3, nodes)
	if index < gaps.size():
		var gap := gaps[index]
		_far_wall(gap, nodes)
		if gap.kind in LIQUIDS:
			var liquid := GapLiquid.new()
			liquid.setup(gap)
			_keep(liquid, 1, nodes)


func _keep(node: Node, layer: int, nodes: Array[Node]) -> void:
	_layers[layer].add_child(node)
	nodes.append(node)


func _ground_material(coat: Dictionary, x0: float, strip: ImageTexture) -> ShaderMaterial:
	var g: Dictionary = coat.biome.ground
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	for i in 4:
		mat.set_shader_parameter("c%d" % i, Color(g.body[i % g.body.size()]))
	mat.set_shader_parameter("depth_start", road_bottom + 40.0)
	mat.set_shader_parameter("soil", int(g.get("soil", 0)))
	mat.set_shader_parameter("rock", Color(g.get("rock", g.body[0])))
	mat.set_shader_parameter("accent", Color(g.get("accent", "#ffffff")))
	mat.set_shader_parameter("origin", x0)
	mat.set_shader_parameter("surf", strip)
	mat.set_shader_parameter("has_surf", strip != null)
	mat.set_shader_parameter("surf_step", STRIP_STEP)
	mat.set_shader_parameter("surf_base", road_top - 64.0)
	mat.set_shader_parameter("reveal", Vector2(coat.x0, coat.x1))
	return mat


## A 1px strip of road heights (y * 16 in R+G) that terrain.gdshader reads, so strata and
## buried details follow the road.
func _height_strip(isl: Dictionary, line: PackedVector2Array) -> ImageTexture:
	var w := int((isl.x1 - isl.x0) / STRIP_STEP) + 2
	var bytes := PackedByteArray()
	bytes.resize(w * 4)
	for i in w:
		var v := clampi(int((_line_y(line, minf(isl.x0 + i * STRIP_STEP, isl.x1)) - road_top + 64.0) * 16.0), 0, 65535)
		bytes[i * 4] = v >> 8
		bytes[i * 4 + 1] = v & 255
		bytes[i * 4 + 2] = 255
		bytes[i * 4 + 3] = 255
	return ImageTexture.create_from_image(Image.create_from_data(w, 1, false, Image.FORMAT_RGBA8, bytes))


## Surface with ramps flattened back to road level (what the dirt body follows).
func _ground_line(isl: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in isl.pts:
		var y: float = p.y
		for r in isl.ramps:
			if p.x > r.x0 and p.x <= r.lip_x:
				y = r.base_y
		out.append(Vector2(p.x, y))
	return out


## Negative depths cover the receding road deck. Zero stays at wheel contact.
func _surface_mesh(line: PackedVector2Array) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var offsets := [FAR_EDGE, Vector2.ZERO, Vector2(0, SURFACE_DEPTH)]
	for i in line.size() - 1:
		for j in 2:
			for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var pos := line[i + corner.x]
				var offset: Vector2 = offsets[j + corner.y]
				verts.append(pos + offset)
				uvs.append(Vector2(pos.x - line[0].x, offset.y))  # from the island's start: stays exact far down the road
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _surface_material(coat: Dictionary) -> ShaderMaterial:
	var spec: Dictionary = coat.biome.ground.surface
	var line: String = coat.biome.ground.line
	var mat := ShaderMaterial.new()
	mat.set_shader_parameter("reveal", Vector2(coat.x0, coat.x1))
	mat.shader = SURFACE_SHADER
	mat.set_shader_parameter("style", spec.style)
	mat.set_shader_parameter("stripe", Color(line) if line != "" else Color.TRANSPARENT)
	for key in ["top", "road", "road_d", "fleck", "bed", "bed_d"]:
		mat.set_shader_parameter(key, Color(spec[key]))
	mat.set_shader_parameter("glow", Color(spec.get("glow", "#00000000")))
	mat.set_shader_parameter("road_depth", float(spec.road_depth))
	mat.set_shader_parameter("bed_depth", float(spec.bed_depth))
	mat.set_shader_parameter("curb", spec.get("curb", false))
	return mat


func _collision(isl: Dictionary, bottom: float, phys: PhysicsMaterial) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.physics_material_override = phys
	var owner_id := body.create_shape_owner(body)
	var pts: PackedVector2Array = isl.pts
	var i := 0
	while i < pts.size() - 1:
		# Merge runs of equal slope into one convex strip.
		var j := i + 1
		var slope := (pts[j].y - pts[i].y) / maxf(0.001, pts[j].x - pts[i].x)
		while j + 1 < pts.size():
			var s2 := (pts[j + 1].y - pts[j].y) / maxf(0.001, pts[j + 1].x - pts[j].x)
			if absf(s2 - slope) > 0.002:
				break
			j += 1
		var shape := ConvexPolygonShape2D.new()
		shape.points = PackedVector2Array([pts[i], pts[j], Vector2(pts[j].x, bottom), Vector2(pts[i].x, bottom)])
		body.shape_owner_add_shape(owner_id, shape)
		i = j
	return body


func _draw_details(n: Node2D, isl: Dictionary) -> void:
	var ground := _ground_line(isl)
	_rails(n, ground)
	# Cliff faces at the island ends.
	for end: float in [isl.x0, isl.x1]:
		var here := biome_at(end)
		var g: Dictionary = here.ground
		var dark := Color(g.body[0]).darkened(0.45)
		var top := _line_y(ground, end)
		var dir := 1.0 if end == isl.x0 else -1.0
		var count := 2 if here.get("floating", false) else 22
		for k in count:
			var y := top + 11 + k * 16
			var width := 8.0 + float((k * 13 + absi(int(end))) % 11)
			var x := end if dir > 0 else end - width
			var rock := Color(g.body[k % g.body.size()])
			n.draw_rect(Rect2(x, y, width, 16), dark)
			n.draw_rect(Rect2(x + 1, y + 1, width - 2, 12), rock.darkened(0.24))
			n.draw_rect(Rect2(x + 1, y + 1, width - 2, 2), rock.lightened(0.18))
			n.draw_rect(Rect2(end if dir > 0 else end - 3, y + 3, 3, 12), rock)
	for r in isl.ramps:
		_draw_ramp(n, r)
	for z in zones:
		if z.x0 < isl.x0 or z.x0 > isl.x1:
			continue
		var mud: bool = z.kind == "mud"
		var x: float = z.x0
		while x < z.x1:
			var y := _line_y(ground, x)
			var edge := minf(x - z.x0, z.x1 - x)
			var thick := clampf(edge / 10.0, 0.0, 3.0)
			if thick > 0.0:
				n.draw_rect(Rect2(x, y - thick + 1, 4, thick + 2), Color("#5a3a1e") if mud else Color("#bfe6ff"))
				if not mud and int(x) % 20 == 0:
					n.draw_rect(Rect2(x + 1, y - thick, 2, 1), Color.WHITE)
				elif mud and int(x) % 16 == 0:
					n.draw_rect(Rect2(x + 1, y - thick - 1, 2, 1), Color("#7a5230"))
			x += 4


func _draw_barriers(n: Node2D) -> void:
	for b in _barriers:
		n.draw_rect(Rect2(b.x, b.y - 40, 20, 40), Color("#2a2430"))
		for k in 5:
			n.draw_rect(Rect2(b.x, b.y - 40 + k * 8, 20, 4), Color("#ffc828"))


static func ramp_profile(t: float) -> float:
	return pow(t, 1.6)


## A lip of the local rock, worn pale along the top.
func _draw_kerb(n: Node2D, r: Dictionary) -> void:
	var s: Dictionary = biome_at(r.x0).ground.surface
	var top := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		top.append(Vector2(lerpf(r.x0, r.x1, t), r.base_y - (r.base_y - r.top_y) * ramp_profile(t)))
	for i in 8:
		var a := top[i]
		var b := top[i + 1]
		n.draw_colored_polygon(PackedVector2Array([a + FAR_EDGE, b + FAR_EDGE, b, a]), Color(s.road).lightened(0.05 * (i % 2)))
		n.draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, r.base_y + 6), Vector2(a.x, r.base_y + 6)]), Color(s.bed) if i % 2 else Color(s.bed_d))
		n.draw_line(a, b, Color(s.top), 2)
		n.draw_line(a + FAR_EDGE, b + FAR_EDGE, Color(s.top), 1)
	for k in 3:  # paint on the very edge
		n.draw_rect(Rect2(r.x1 - 5, r.top_y + 3 + k * 6, 5, 3), Color("#ffc828"))


func _draw_ramp(n: Node2D, r: Dictionary) -> void:
	if r.get("kerb", false):
		_draw_kerb(n, r)
		return
	var plank := Color("#ffab29")
	if r.get("comet", false):
		plank = Color("#41fff8")
		var gate := Vector2(finish_x, surface_y(finish_x) - Levels.COMET_HEIGHT)
		n.draw_dashed_line(gate, gate + Vector2(0, -190), Color("#fffba7"), 3, 9)
		n.draw_rect(Rect2(gate, Vector2(120, 20)), Color("#30143c"))
		n.draw_rect(Rect2(gate, Vector2(120, 3)), Color("#ff4aa8"))
		n.draw_string(PixelFont.get_font(), gate + Vector2(9, 15), "^ COMET +2500", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffda41"))
		for i in 4:
			var pos := Vector2(r.x0 - 130 + i * 31, r.base_y - 20)
			n.draw_polyline(PackedVector2Array([pos + Vector2(-8, -10), pos, pos + Vector2(-8, 10)]), plank, 5)
	var ink := Color("#201830")
	var steel := Color("#827293")
	var top := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		top.append(Vector2(lerpf(r.x0, r.x1, t), r.base_y - (r.base_y - r.top_y) * ramp_profile(t)))
	var poly := top.duplicate()
	poly.append(Vector2(r.x1, r.base_y))
	n.draw_colored_polygon(poly, ink)
	# Riveted trestles, diagonal braces, lit lip and paired takeoff arrows.
	for i in range(4, 17, 2):
		var foot := Vector2(top[i].x, r.base_y)
		var head := top[i] + Vector2(0, 3)
		n.draw_line(head, foot, steel, 4)
		n.draw_line(head + Vector2.LEFT, foot + Vector2.LEFT, plank, 1)
		n.draw_line(foot, top[i-2], steel.darkened(0.24), 3)
		n.draw_line(foot, top[i-2], steel, 1)
		n.draw_rect(Rect2(foot - Vector2(4, 3), Vector2(8, 3)), ink)
	for i in 16:
		var a := top[i]
		var b := top[i+1]
		n.draw_colored_polygon(PackedVector2Array([a, b, b + FAR_EDGE, a + FAR_EDGE]), Color("#40344e") if i % 2 else Color("#35283f"))
		n.draw_line(a + FAR_EDGE, b + FAR_EDGE, plank, 3)
		n.draw_line(a, b, ink, 6)
		n.draw_line(a, b, plank, 3)
		n.draw_rect(Rect2(a - Vector2.ONE, Vector2(2, 2)), Color("#fff3c6"))
		if i % 3 == 1:
			var p := a.lerp(b, 0.45) + FAR_EDGE * 0.5
			var tangent := (b - a).normalized()
			n.draw_polyline(PackedVector2Array([p - FAR_EDGE * 0.29, p + tangent * 5, p + FAR_EDGE * 0.29]), plank, 3)
	for y in range(int(r.top_y), int(r.base_y), 6):  # hazard stripes on the lip
		n.draw_rect(Rect2(r.lip_x - 4, y, 4, 3), Color("#ffc828"))
		n.draw_rect(Rect2(r.lip_x - 4, y + 3, 4, 3), Color("#1a1420"))


## The far side of a gap: the ground's own strata, set back in shadow, with a
## ragged top edge so it doesn't read as a cut-out.
func _far_wall(gap: Dictionary, nodes: Array[Node]) -> void:
	var here := biome_at(gap.x0)
	if here.get("floating", false):
		return  # nothing between floating islands but the void
	# It starts below the LOWER side, so drop-offs still show scenery above.
	var top := maxf(gap.road_y, gap.land_y) + 14.0
	var mat := _ground_material({"biome": here, "x0": -1e9, "x1": -1e9}, gap.x0, null)
	mat.set_shader_parameter("depth_start", top + 60.0)
	mat.set_shader_parameter("dim", 0.56)
	var poly := PackedVector2Array()
	var x: float = gap.x0
	while x < gap.x1:
		var y := top + float((int((x - gap.x0) / 14.0) * 37) % 13)
		poly.append(Vector2(x, y))
		x = minf(x + 14.0, gap.x1)
		poly.append(Vector2(x, y))
	poly.append(Vector2(gap.x1, road_bottom + DEPTH))
	poly.append(Vector2(gap.x0, road_bottom + DEPTH))
	var wall := Polygon2D.new()
	wall.polygon = poly
	wall.material = mat
	_keep(wall, 0, nodes)


## Height of a left-to-right line at x. Binary search: the minimap, weather and shadow
## ask for hundreds of these a frame.
func _line_y(line: PackedVector2Array, x: float) -> float:
	var i := maxi(line.bsearch(Vector2(x, -INF)), 1)
	if i >= line.size():
		return line[-1].y
	var a := line[i - 1]
	var b := line[i]
	return lerpf(a.y, b.y, (x - a.x) / maxf(0.001, b.x - a.x))


## Occasional rails at the far edge leave the wheel contact line unobstructed.
func _rails(n: Node2D, line: PackedVector2Array) -> void:
	var x := line[0].x + 5
	var prev := Vector2.INF
	while x + 20 < line[-1].x:
		if int(x / 420) % 3 == 1 and not is_nan(ground_y(x)):
			var foot := Vector2(x, _line_y(line, x)) + FAR_EDGE
			var tip := foot - Vector2(0, 14)
			var rim := Color(biome_at(x).ground.surface.top)
			n.draw_line(foot, tip, Color("#32223d"), 4)
			n.draw_line(foot, tip, rim, 1)
			if prev != Vector2.INF:
				n.draw_line(prev, tip, Color("#30233c"), 6)
				n.draw_line(prev - Vector2(0, 2), tip - Vector2(0, 2), rim.lightened(0.35), 2)
			n.draw_rect(Rect2(tip - Vector2(3, 2), Vector2(6, 4)), Color("#ff884d"))
			n.draw_rect(Rect2(tip - Vector2(2, 2), Vector2(4, 2)), Color("#ffef96"))
			prev = tip
		else:
			prev = Vector2.INF
		x += 38
