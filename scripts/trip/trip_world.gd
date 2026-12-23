class_name TripWorld
extends World
## The Road Trip's world: one continuous road through every biome. The route is laid out as
## data at the start; ground, scenery, animals, hazards and skies exist only around the bus.
## stream() is called every frame and does a little of that work each time.

const CHUNK := 3000.0
const AHEAD := 4200.0
const BEHIND := 3000.0

var controller: Node  ## what RouteEvents calls `level`
var gravity := 1.0
var events: Array[RouteEvents] = []
var _chunks := {}  # chunk index -> its nodes
var _walls := Node2D.new()
var _scenery := Node2D.new()
var _grass := Node2D.new()
var _cans := Node2D.new()
var _hazards := Node2D.new()
var _animals := Node2D.new()
var _glow_layer := CanvasLayer.new()
var _front_layer := CanvasLayer.new()
var _weather_layer := CanvasLayer.new()
var _sky := CanvasLayer.new()
var _skies := {}  # look index -> Backdrop
var _airs := {}  # look index -> {"life", "glow", "front"}
var _weathers := {}  # kind -> Weather
var _taken := {}  # fuel can index -> true
var _spent := {}  # gap index -> true: hazards already behind us
var _heard := ""
var _datum := NAN  # slow average of the road's height: keeps the horizon level over long climbs


func build_trip(segments: Array, first: String) -> TripWorld:
	biome_name = first
	tint = CanvasModulate.new()
	add_child(tint)
	_sky.layer = -10
	add_child(_sky)
	terrain = Terrain.new()
	terrain.streaming = true
	terrain.build(segments, first)
	for l in terrain.looks:  # bake the storm skies now, not halfway down the road
		if l.weather != "":
			Clouds.cached(Biomes.get_biome(l.biome), l.weather)
	add_child(_walls)
	add_child(terrain)
	add_child(_scenery)
	add_child(_grass)
	shadow = BusShadow.new()
	shadow.terrain = terrain
	add_child(shadow)
	add_child(_cans)
	add_child(_hazards)
	# The bus is inserted here.
	add_child(_animals)
	_animals.z_index = 5
	_glow_layer.layer = 1
	_glow_layer.follow_viewport_enabled = true
	add_child(_glow_layer)
	_front_layer.layer = 2
	add_child(_front_layer)
	_weather_layer.layer = 3
	add_child(_weather_layer)
	camera = preload("res://scripts/lab/follow_camera.gd").new()
	camera.terrain = terrain
	add_child(camera)
	return self


func _ready() -> void:
	pass  # gravity follows the road, see stream()


func spawn_bus(at := Vector2.INF, fuel := 100.0, vel := Vector2.ZERO) -> Bus:
	if bus:
		bus.queue_free()
	if at == Vector2.INF:
		at = terrain.start_position()
	bus = BusScene.instantiate()
	bus.fuel_capacity = fuel
	bus.setup(at, 0.0, vel)
	add_child(bus)
	move_child(bus, _animals.get_index())
	shadow.bus = bus
	for nodes in _chunks.values():
		for n in nodes:
			if "bus" in n:
				n.bus = bus
	for air in _airs.values():
		air.life.bus = bus
	for w in _weathers.values():
		w.bus = bus
	camera.target = bus.chassis
	camera.snap()
	return bus


## Start again from x: everything near it is rebuilt, everything taken past it is back.
func rewind(x: float) -> void:
	for e in events:
		e.queue_free()
	events.clear()
	for key in _chunks.keys():
		_drop_chunk(key)
	for i in _taken.keys():
		if terrain.pickups[i].x > x:
			_taken.erase(i)
	for i in _spent.keys():
		if terrain.gaps[i].x1 > x:
			_spent.erase(i)
	_datum = NAN
	stream(x, true)


func stream(x: float, now := false) -> void:
	terrain.stream_to(x, now)
	var made := false
	for i in range(int(floorf((x - BEHIND) / CHUNK)), int(floorf((x + AHEAD) / CHUNK)) + 1):
		if not _chunks.has(i) and (now or not made):
			_make_chunk(i)
			made = true
	for key in _chunks.keys():
		if (key + 1) * CHUNK < x - BEHIND - 600.0 or key * CHUNK > x + AHEAD + 2000.0:
			_drop_chunk(key)
	_stream_hazards(x)
	_stream_look(x)


func _make_chunk(i: int) -> void:
	var span := Vector2(i * CHUNK, (i + 1) * CHUNK)
	var nodes: Array[Node] = []
	_chunks[i] = nodes
	if span.y < -Terrain.RUNWAY or span.x > terrain.end_x:
		return
	span.x = maxf(span.x, -Terrain.RUNWAY + 40)
	if terrain.biome_at(span.x, 1.0).get("wall", false) or terrain.biome_at(span.x, 0.0).get("wall", false):
		var wall := HighwayWall.new().setup(terrain)
		wall.span = span
		_walls.add_child(wall)
		nodes.append(wall)
	var p := Props.new().setup(terrain)
	p.span = span
	p.bus = bus
	_scenery.add_child(p)
	nodes.append(p)
	var w := Weeds.new().setup(terrain)
	w.span = span
	w.bus = bus
	_grass.add_child(w)
	nodes.append(w)
	var glow := Node2D.new()
	_glow_layer.add_child(glow)
	nodes.append(glow)
	var animals := Life.new().setup(terrain, p, glow, terrain.biome_at(span.x + CHUNK * 0.5))
	animals.span = span
	animals.ambient = false
	animals.bus = bus
	_animals.add_child(animals)
	nodes.append(animals)
	for k in terrain.pickups.size():
		var at := terrain.pickups[k]
		if at.x < span.x or at.x >= span.y or _taken.has(k):
			continue
		var can := FuelCan.new()
		can.position = at
		can.collected.connect(func(): _taken[k] = true)
		_cans.add_child(can)
		nodes.append(can)


func _drop_chunk(i: int) -> void:
	for n in _chunks[i]:
		if is_instance_valid(n):
			n.queue_free()
	_chunks.erase(i)


## Moving hazards exist from a little before their gap until the bus is well past it.
func _stream_hazards(x: float) -> void:
	for e in events.duplicate():
		if x > e.until:
			for g in e.gaps:
				_spent[g.index] = true
			events.erase(e)
			e.queue_free()
	var g := terrain.next_gap(x - 200.0)
	while not g.is_empty() and g.x0 < x + 2600.0:
		if g.event != "none" and not _spent.has(g.index) and not events.any(func(e): return g in e.gaps):
			_add_events(g.x1 + 1300.0, [g])
		g = terrain.gaps[g.index + 1] if g.index + 1 < terrain.gaps.size() else {}


func _add_events(until: float, gaps: Array, avalanche := false) -> RouteEvents:
	var e := RouteEvents.new()
	e.level = controller
	e.gaps = gaps
	e.avalanche = avalanche
	e.until = until
	_hazards.add_child(e)
	events.append(e)
	return e


func start_avalanche(until: float) -> void:
	if not events.any(func(e): return e.avalanche):
		_add_events(until, [], true)


## Sky, light, music, weather and gravity, all read off the road under the camera.
func _stream_look(x: float) -> void:
	var here := terrain.look_at_x(x)
	var t: float = smoothstep(0.0, 1.0, here.t)
	var from := Biomes.get_biome(here.from.biome)
	var to := Biomes.get_biome(here.to.biome)
	var light: Color = (from.modulate as Color).lerp(to.modulate, t)
	var road := terrain.surface_y(x)
	if not is_nan(road):
		_datum = road if is_nan(_datum) else lerpf(_datum, road, 0.004)
	var wanted := [here.to.i]
	if here.t < 1.0:
		wanted.append(here.from.i)
	elif here.to.i + 1 < terrain.looks.size() and terrain.looks[here.to.i + 1].x < x + 1500.0:
		wanted.append(here.to.i + 1)  # ready a little early, so the border never hitches
	for i in wanted:
		if not _skies.has(i):
			_make_sky(i)
	for i in _skies.keys():
		if not i in wanted:
			_skies[i].queue_free()
			_skies.erase(i)
			continue
		_skies[i].fade = t if i == here.to.i else (1.0 if i < here.to.i else 0.0)
		if not is_nan(_datum):
			_skies[i].base_y = _datum
	for i in _airs.keys():
		var air: Dictionary = _airs[i]
		var amount := 0.0
		if air.title == to.title:
			amount = 1.0 if from.title == to.title else t
		elif air.title == from.title:
			amount = 1.0 - t
		elif air.region_x < x:  # its world is behind us
			for n in [air.life, air.glow, air.front]:
				n.queue_free()
			_airs.erase(i)
			continue
		air.life.strength = amount
		air.life.modulate.a = amount
		air.glow.modulate.a = amount
	var wind := 0.0
	for kind in [here.from.weather, here.to.weather]:
		if kind != "" and not _weathers.has(kind):
			var w := Weather.new().setup(kind, terrain, null)
			w.bus = bus
			_weather_layer.add_child(w)
			_weathers[kind] = w
	for kind in _weathers.keys():
		var w: Weather = _weathers[kind]
		w.amount = (1.0 - t if here.from.weather == kind else 0.0) + (t if here.to.weather == kind else 0.0)
		if w.amount <= 0.0 and here.t >= 1.0:
			w.queue_free()
			_weathers.erase(kind)
			continue
		wind += w.headwind * w.amount
		if kind == "rain":
			light = light.darkened(0.2 * w.amount).lerp(Color(1.4, 1.4, 1.6), w.flash * 0.8 * w.amount)
	tint.color = light
	if is_instance_valid(bus):
		bus.headwind = wind
		bus.impact_style = {"JUNGLE": "mud", "MOUNTAINS": "gravel", "SNOW": "snow", "VOLCANO": "sparks",
				"MOON": "moondust", "BORDERWORLD": "spores"}.get((to if t > 0.5 else from).title, "dust")
	var pull: float = lerpf(from.get("gravity", 1.0), to.get("gravity", 1.0), t)
	if not is_equal_approx(pull, gravity) or _heard == "":
		gravity = pull
		set_space_gravity(get_world_2d(), pull)
	var playing: Dictionary = here.to if here.t > 0.4 else here.from
	if playing.biome + playing.music != _heard:
		_heard = playing.biome + playing.music
		var b := Biomes.get_biome(playing.biome)
		Audio.music(playing.music if playing.music != "" else b.music, 5.0)
		Audio.ambience(b.ambience)


## The mural pans once across a whole world, however many times of day it goes through.
func _make_sky(i: int) -> void:
	var look := terrain.looks[i]
	var region := Biomes.base_name(look.biome)
	var first := i
	while first > 0 and Biomes.base_name(terrain.looks[first - 1].biome) == region:
		first -= 1
	var last := i
	while last + 1 < terrain.looks.size() and Biomes.base_name(terrain.looks[last + 1].biome) == region:
		last += 1
	var start := maxf(terrain.looks[first].x, -Terrain.RUNWAY)
	var end: float = terrain.looks[last + 1].x1 if last + 1 < terrain.looks.size() else terrain.end_x
	var sky := Backdrop.new().setup(look.biome)
	sky.route_start = start
	sky.route_length = end - start
	_sky.add_child(sky)
	if look.weather != "":
		sky.set_weather(look.weather)
	_skies[i] = sky
	for k in _skies.keys():  # later worlds roll in over earlier ones
		if k > i:
			_sky.move_child(_skies[k], -1)
	var b := Biomes.get_biome(look.biome)
	for air in _airs.values():
		if air.title == b.title:
			return
	var glow := Node2D.new()
	_glow_layer.add_child(glow)
	var life_here := Life.new().setup(terrain, Props.new(), glow, b)
	life_here.props.free()
	life_here.props = null
	life_here.local = false
	life_here.bus = bus
	life_here.strength = 0.0
	_animals.add_child(life_here)
	var front := Foreground.new().setup(terrain, b)
	var entry := terrain.looks[first]  # silhouettes wait until their world is half here
	front.span = Vector2(maxf((entry.x + entry.x1) * 0.5, 0.0), end)
	_front_layer.add_child(front)
	_airs[i] = {"title": b.title, "life": life_here, "glow": glow, "front": front, "region_x": end}
