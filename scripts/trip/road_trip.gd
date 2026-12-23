extends Node2D
## Road Trip: one long drive from the city to the volcano. No countdown, no score card.
## Wreck, and you're back at the last rest stop about a second later.
##
## Testing: -- --bot drives it unattended and reports every wreck by name.
##   --from=N starts at rest stop N, --stop=N ends there, --trace prints the drive.
##   --fresh restarts from a standstill at every stop, --lean gets only the minimum fuel there,
##   --sloppy never tilts to match a slope, --reckless never brakes.

enum State { INTRO, PLAY, WON, FAILED }

## The rule this mode is headed for: true ends the trip on the first wreck.
const ONE_LIFE := false
const SAVE := "user://trip.cfg"
const PERFECT_FUEL := 8.0
const STOP_FUEL := 55.0  ## a rest stop tops you up to at least this
## Landings are the point here, so the bus forgives less the further you get:
## x is the setting in the city, y is the one at the volcano.
const CRASH_IMPACT := Vector2(820, 680)
const CRASH_ANGLE := Vector2(42, 35)
const HARD_IMPACT := 560.0
const HARD_ANGLE := 13.0

var world: TripWorld
var bus: Bus
var state := State.PLAY
var x := 0.0
var clock := 0.0
var wrecks := 0
var combo := 0
var _job = null  # the dashboard asks
var _stop := -1  # index of the last rest stop reached, -1 = the start line
var _stop_fuel := 100.0
var _hints_done := {}
var _keep := {}  # the world's own children; anything else is wreckage
var _stuck := 0.0
var _teeter := 0.0
var _layer: CanvasLayer
var _hint_label: Label
var _hint_tween: Tween
var _fader: ColorRect
var _pause: Control
var _pause_menu: MenuList
var _dash: Dashboard
var _minimap: Minimap
var _bot := false
var _trace := false
var _reckless := false  ## the tester never brakes...
var _sloppy := false  ## ...or only ever tries to keep the bus level
var _fresh := false  ## restarts from a standstill at every rest stop, as a wreck would
var _lean := false  ## every rest stop leaves only the minimum: proves you can't be stranded
var _end_stop := 9999
var _tries := {}
var _report: Array[String] = []

## What the dashboard and minimap watch: the avalanche if there is one, else whatever is shouting.
var events: RouteEvents:
	get:
		var pick: RouteEvents = null
		for e in world.events:
			if e.avalanche:
				return e
			if pick == null or e.warning != "":
				pick = e
		return pick


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # so Esc also closes the pause card; the world itself pauses
	var from := -2
	for a in OS.get_cmdline_user_args():
		if a == "--bot":
			_bot = true
		elif a == "--trace":
			_trace = true
		elif a == "--reckless":
			_reckless = true
		elif a == "--fresh":
			_fresh = true
		elif a == "--lean":
			_lean = true
		elif a == "--sloppy":
			_sloppy = true
		elif a.begins_with("--from="):
			from = int(a.substr(7))
		elif a.begins_with("--stop="):
			_end_stop = int(a.substr(7))
	world = TripWorld.new()
	world.controller = self
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.build_trip(TripRoute.build(), "city@dawn")
	add_child(world)
	if from >= -1:
		_stop = from
	elif not _bot:
		_load()
	_place()
	for c in world.get_children():
		_keep[c] = true
	_build_hud()
	if _stop < 0:
		hint("HOLD  D  TO DRIVE")
	if _bot:
		print("TRIP length=%d px, %d rest stops, %d gaps" % [world.terrain.finish_x, world.terrain.checkpoints.size(), world.terrain.gaps.size()])


func progress() -> float:
	return clampf(x / world.terrain.finish_x, 0.0, 1.0)


## Puts a fresh bus at the last rest stop, with the road around it built.
func _place() -> void:
	x = world.terrain.checkpoints[_stop] if _stop >= 0 else 0.0
	world.bus = null
	world.rewind(x)
	bus = world.spawn_bus(Vector2(x, world.terrain.surface_y(x) - 31), 100.0)
	bus.fuel = _stop_fuel
	_toughen()
	bus.hard_impact = minf(bus.hard_impact, HARD_IMPACT)
	bus.hard_angle = minf(bus.hard_angle, HARD_ANGLE)
	bus.landed.connect(_on_landed)
	bus.crashed.connect(func(_r): _wreck("crash"))
	bus.hazard_hit.connect(func(kind): _wreck(kind))
	world.rewind(x)
	if _minimap:
		_minimap.bus = bus


func _toughen() -> void:
	bus.crash_impact = lerpf(CRASH_IMPACT.x, CRASH_IMPACT.y, progress())
	bus.crash_angle = lerpf(CRASH_ANGLE.x, CRASH_ANGLE.y, progress())


func _physics_process(delta: float) -> void:
	if get_tree().paused or not is_instance_valid(bus) or bus.chassis == null:
		return
	var at := bus.chassis.global_position
	if state == State.PLAY:
		x = at.x
	world.stream(x)
	if state != State.PLAY:
		return
	clock += delta
	for e in world.events:
		var hazard := e.step(delta)
		if hazard != "":
			_wreck(hazard)
			return
	var zone := ""
	if not bus.airborne:
		for w in bus.wheels:
			var z := world.terrain.zone_at(w.global_position.x)
			zone = z if z != "" else zone
	bus.surface = zone
	var gap := world.terrain.gap_at(x)
	if not gap.is_empty() and at.y > gap.trigger_y:
		bus.hazard(gap.kind, Vector2(x, gap.liquid_y))
		return
	for s in world.terrain.slides:
		if x > s.x and x < s.y - 600.0:
			world.start_avalanche(s.y)
	var stops := world.terrain.checkpoints
	if _stop + 1 < stops.size() and x > stops[_stop + 1]:
		_reach_stop()
	if x > world.terrain.finish_x:
		_arrive()
		return
	_teach()
	_unstick(delta)
	if _bot:
		_drive(delta)


# --- Along the way ----------------------------------------------------------------

func _reach_stop() -> void:
	_stop += 1
	_stop_fuel = maxf(0.0 if _lean else bus.fuel, STOP_FUEL)
	bus.fuel = _stop_fuel
	_toughen()
	Audio.play("star", -6.0)
	Fx.float_text(bus.chassis.global_position + Vector2(0, -60), "REST STOP", UiKit.MINT, 8)
	if _bot:
		print("STOP %d  x=%d  t=%.0f  wrecks=%d  fuel=%d" % [_stop, x, clock, wrecks, bus.fuel])
		if _stop >= _end_stop:
			_finish_report()
		elif _fresh:
			state = State.FAILED
			_reset.call_deferred()
	else:
		_save()


func _on_landed(grade: String, _impact: float, _angle: float) -> void:
	if state != State.PLAY:
		return
	combo = combo + 1 if grade != "hard" else 0
	if grade == "perfect":  # soft landings pay for the next burn
		bus.fuel = minf(bus.fuel_capacity, bus.fuel + PERFECT_FUEL)
	elif grade == "hard":
		bus.passengers.bonk_someone()


## Each control is explained once, just before it's first needed.
func _teach() -> void:
	if _bot or _stop > 6:
		return
	var g := world.terrain.next_gap(x)
	if g.is_empty():
		return
	var away: float = g.x0 - x
	if g.index == 2 and away < 520:
		_teach_once("air", "IN THE AIR,  A / D  TILT THE BUS")
	elif g.tag == "city: the first burn" and away < 560:
		_teach_once("rocket", "HOLD  SHIFT  UP THE RAMP TO FIRE THE ROCKET")
	elif g.tag == "city: stairwell" and away < 900:
		_teach_once("brake", "SPACE  BRAKES.  YELLOW PLATES SHOW A SAFE SPEED")


func _teach_once(id: String, text: String) -> void:
	if not _hints_done.has(id):
		_hints_done[id] = true
		hint(text)


## Beached on a lip: rock, then tip in, rather than sit there forever.
func _unstick(delta: float) -> void:
	var still := absf(bus.get_speed()) < 8.0
	_stuck = _stuck + delta if still and clock > 3.0 else 0.0
	var hanging := bus.wheels.any(func(w): return not world.terrain.gap_at(w.global_position.x).is_empty())
	_teeter = _teeter + delta if hanging and still else 0.0
	if _teeter > 1.6:
		_teeter = 0.0
		var g := world.terrain.next_gap(x - 120.0)
		var over := signf((g.x0 + g.x1) * 0.5 - x)
		bus.chassis.apply_central_impulse(Vector2(over * 60.0, 40.0) * bus.chassis.mass)
		bus.chassis.apply_torque_impulse(over * 1500.0)
	if _bot and _stuck > 15.0:
		_wreck("stuck")
	elif _stuck > 6.0 and _hint_label.text == "":
		hint("R  RETURNS TO THE LAST REST STOP")


func _wreck(kind: String) -> void:
	if state != State.PLAY:
		return
	state = State.FAILED
	wrecks += 1
	combo = 0
	bus.controls_enabled = false
	if _bot:
		_log_wreck(kind)
		return
	Fx.shake(5.0)
	await get_tree().create_timer(1.0 if kind == "crash" else 0.8).timeout
	if is_inside_tree():
		_respawn()


func _respawn() -> void:
	if ONE_LIFE and state == State.FAILED:
		_end_card("WRECKED", false)
		return
	state = State.FAILED
	var tw := create_tween()
	tw.tween_property(_fader, "color:a", 1.0, 0.12)
	await tw.finished
	if not is_inside_tree():
		return
	_reset()
	create_tween().tween_property(_fader, "color:a", 0.0, 0.25)


func _reset() -> void:
	for c in world.get_children():
		if not _keep.has(c):
			c.queue_free()
	for g in get_tree().get_nodes_in_group("gore"):
		g.queue_free()
	world.camera.zoom_override = NAN
	_place()
	_keep = {}
	for c in world.get_children():
		if not c.is_queued_for_deletion() and c != bus:
			_keep[c] = true
	_stuck = 0.0
	state = State.PLAY


## Over the finish: the bus drives itself off into the smoke.
func _arrive() -> void:
	state = State.WON
	if _bot:
		_finish_report()
		return
	bus.ai_input = {"right": 0.9, "fire": false}
	bus.passengers.event("finish")
	world.camera.target = null
	world.camera.zoom_override = 0.72 * GameState.view_zoom
	Audio.music("music_results")
	Audio.play("cheer", -6.0)
	forget_trip()
	await get_tree().create_timer(2.6).timeout
	if is_inside_tree():
		_end_card("END OF THE ROAD", true)


# --- Screens ----------------------------------------------------------------------

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 10
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_dash = Dashboard.new()
	_dash.level = self
	_dash.trip = true
	_dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_dash)
	_minimap = Minimap.new().setup(world, bus)
	_minimap.position = Vector2(156, 5)
	_layer.add_child(_minimap)
	var hud := TripHud.new()
	hud.trip = self
	_layer.add_child(hud)
	_hint_label = Label.new()
	_hint_label.position = Vector2(0, 236)
	_hint_label.size = Vector2(480, 8)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.label_settings = PixelFont.settings(8, Color.WHITE, 4)
	_layer.add_child(_hint_label)
	_fader = ColorRect.new()
	_fader.color = Color(0.06, 0.03, 0.1, 0.0)
	_fader.size = Vector2(480, 270)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_fader)


func hint(text: String) -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	_hint_label.modulate.a = 1.0
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_interval(4.5)
	_hint_tween.tween_property(_hint_label, "modulate:a", 0.0, 0.5)
	_hint_tween.tween_callback(func(): _hint_label.text = "")


## RouteEvents calls this for the inversion gates.
func _hint(text: String) -> void:
	hint(text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and state != State.WON:
		_toggle_pause()
	elif state == State.PLAY and event.is_action_pressed("reset"):
		_respawn()
	elif state == State.PLAY and (event.is_action_pressed("zoom_in") or event.is_action_pressed("zoom_out")):
		GameState.step_zoom(1 if event.is_action_pressed("zoom_in") else -1)


func _toggle_pause() -> void:
	if Help.is_open():
		return
	if _pause:
		get_tree().paused = false
		_pause.queue_free()
		_pause = null
		return
	get_tree().paused = true
	Audio.play("ui_back", -6.0)
	_pause = _card("PAUSED", UiKit.MINT, [["resume", "RESUME"], ["stop", "LAST REST STOP"],
		["music", "MUSIC  " + GameState.vol_label(GameState.music_vol)], ["sfx", "SFX    " + GameState.vol_label(GameState.sfx_vol)],
		["help", "HELP"], ["again", "NEW TRIP"], ["arcade", "ARCADE"]])


func _card(title: String, edge: Color, entries: Array, lines: Array = []) -> Control:
	var root := Control.new()
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.08, 0.6)
	dim.size = Vector2(480, 270)
	root.add_child(dim)
	var h := 52.0 + (entries.size() + lines.size()) * 14 + (8 if not lines.is_empty() else 0)
	var top := roundf((270.0 - h) * 0.5)
	UiKit.panel(root, Rect2(100, top, 280, h), edge)
	var rows := [[title, 16, edge, top + 10]]
	for i in lines.size():
		rows.append([lines[i], 8, UiKit.PAPER, top + 38 + i * 14])
	for row in rows:
		var l := Label.new()
		l.text = row[0]
		l.position = Vector2(100, row[3])
		l.size = Vector2(280, row[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.label_settings = PixelFont.settings(row[1], row[2], 4 if row[1] > 8 else 0)
		root.add_child(l)
	_pause_menu = MenuList.new().setup(entries, 8, 14)
	_pause_menu.position = Vector2(240, top + 38 + lines.size() * 14 + (8 if not lines.is_empty() else 0))
	root.add_child(_pause_menu)
	_pause_menu.chosen.connect(_choose)
	return root


func _end_card(title: String, won: bool) -> void:
	_card(title, UiKit.GOLD if won else UiKit.HOT, [["again", "DRIVE IT AGAIN" if won else "NEW TRIP"], ["arcade", "ARCADE"]],
			["%.1f KM" % (x / 5000.0), "%d:%02d ON THE ROAD" % [int(clock) / 60, int(clock) % 60], "%d WRECKS" % wrecks])


func _choose(id: String) -> void:
	match id:
		"resume":
			_toggle_pause()
		"stop":
			_toggle_pause()
			_respawn()
		"music":
			GameState.step_music()
			_pause_menu.set_text("music", "MUSIC  " + GameState.vol_label(GameState.music_vol))
		"sfx":
			GameState.step_sfx()
			_pause_menu.set_text("sfx", "SFX    " + GameState.vol_label(GameState.sfx_vol))
		"help":
			Help.open()
		"again":
			_pause_menu.active = false
			forget_trip()
			Transition.go("res://scenes/roadtrip.tscn")
		"arcade":
			_pause_menu.active = false
			Transition.go("res://scenes/main_menu.tscn")


func help_topic() -> String:
	return "trip"


# --- Saving your place --------------------------------------------------------------

func _save() -> void:
	var cfg := ConfigFile.new()
	for pair in [["version", TripRoute.VERSION], ["stop", _stop], ["fuel", _stop_fuel], ["clock", clock], ["wrecks", wrecks]]:
		cfg.set_value("trip", pair[0], pair[1])
	cfg.save(SAVE)


func _load() -> void:
	var saved := saved_trip()
	if saved.is_empty():
		return
	_stop = mini(saved.stop, world.terrain.checkpoints.size() - 1)
	_stop_fuel = saved.fuel
	clock = saved.clock
	wrecks = saved.wrecks


static func forget_trip() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


## {} when there is no trip to continue.
static func saved_trip() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK or cfg.get_value("trip", "version", 0) != TripRoute.VERSION:
		return {}
	return {"stop": int(cfg.get_value("trip", "stop", -1)), "fuel": float(cfg.get_value("trip", "fuel", 100.0)),
		"clock": float(cfg.get_value("trip", "clock", 0.0)), "wrecks": int(cfg.get_value("trip", "wrecks", 0))}


# --- The tester ---------------------------------------------------------------------

## Drives like a careful person: slows for tight edges, burns only when short, and matches
## the slope it's about to land on. If it can get through, the road is fair.
func _drive(_delta: float) -> void:
	var c := bus.chassis
	var p := c.global_position
	var v := c.linear_velocity
	var t := world.terrain
	var pull := 700.0 * world.gravity
	var g := t.next_gap(p.x - 10.0)
	var right := 1.0
	var fire := false
	var brake := false
	if g.is_empty():
		bus.ai_input = {"right": 1.0, "fire": false}
		return
	if bus.airborne:
		var over: bool = p.x > g.x0 - 60.0
		var next := t.islands[mini(g.index + 1, t.islands.size() - 1)]
		var size: float = next.x1 - next.x0
		var goal: float = g.x1 + clampf(size * 0.3, 45.0, 120.0)
		var land_y: float = t.surface_y(goal) if over else t.surface_y(p.x)
		if is_nan(land_y):
			land_y = g.land_y
		var fall := maxf(0.0, land_y - 31.0 - p.y)
		var time := (-v.y + sqrt(maxf(0.0, v.y * v.y + 2.0 * pull * fall))) / pull
		var lands := p.x + v.x * time
		if over:
			var t_lip := maxf(0.0, (g.x1 + 34.0 - p.x) / maxf(v.x, 1.0))
			var clears: bool = p.x > g.x1 + 34.0 or p.y + v.y * t_lip + pull * 0.5 * t_lip * t_lip < g.land_y - 36.0
			fire = p.x < g.x1 + 20.0 and (lands < goal or not clears)
			lands = clampf(lands, g.x1 + 24.0, next.x1 - 24.0)
		var y0 := t.surface_y(lands - 16.0)
		var y1 := t.surface_y(lands + 16.0)
		var slope := 0.0 if is_nan(y0) or is_nan(y1) else atan2(y1 - y0, 32.0)
		if _sloppy:
			slope = 0.0
		if fire:
			slope = minf(slope, -0.12)
		var err := wrapf(c.rotation - slope, -PI, PI)
		right = -clampf(err * 2.4 + c.angular_velocity * 2.5, -1.0, 1.0)
	else:
		var speed := bus.get_speed()
		var away: float = maxf(0.0, g.x0 - p.x - 30.0)
		var icy := t.zone_at(p.x) == "ice"
		if g.v < 430.0 and not _reckless:
			var allowed := sqrt(g.v * g.v + 2.0 * (150.0 if icy else 400.0) * away)
			brake = speed > allowed + 8.0
			right = 0.0 if brake else (1.0 if speed < allowed - 6.0 else 0.25)
		var width: float = g.x1 - g.x0
		var lip := 0.0
		for r in t.islands[t.island_at(p.x)].ramps if t.island_at(p.x) >= 0 else []:
			if p.x > r.x0 - 40.0 and p.x < r.x1:
				lip = r.base_y - r.top_y
		if lip > 0.0 and g.event != "bridge":
			var angle := atan(1.6 * lip / 160.0)
			var up := speed * sin(angle)
			var far := speed * cos(angle) * (up + sqrt(maxf(0.0, up * up + 2.0 * pull * (lip + g.land_y - g.road_y)))) / pull
			fire = far < width + 40.0
		elif speed < 170.0 and bus.fuel > 70.0 and away > 300.0 and c.rotation < -0.1:
			fire = true
	bus.ai_input = {"right": right, "fire": fire, "brake": brake}
	if _trace and Engine.get_physics_frames() % 12 == 0:
		print("TRACE x=%d y=%d v=(%d,%d) rot=%.0f air=%s fire=%s brake=%s fuel=%d gap=%d..%d" % [p.x, p.y, v.x, v.y,
				rad_to_deg(c.rotation), bus.airborne, fire, brake, bus.fuel, g.x0, g.x1])


func _log_wreck(kind: String) -> void:
	var g := world.terrain.next_gap(x - 700.0)
	if not g.is_empty() and x > g.x1 + 60.0:
		var after := world.terrain.next_gap(x - 260.0)
		g = after if not after.is_empty() and after.x0 < x + 200.0 else g
	var ll := bus.last_landing
	var line := "WRECK %-30s %-8s x=%d (gap %d: %d wide, dy %d, v %d, %+d past lip) fuel=%d %s" % [g.get("tag", "?"), kind, x, g.get("index", -1),
			g.x1 - g.x0, g.land_y - g.road_y, g.v, x - g.x1, bus.fuel,
			"imp=%d ang=%d" % [ll.get("impact", 0), ll.get("angle", 0)] if kind == "crash" else ""]
	print(line)
	_report.append(line)
	_tries[_stop] = _tries.get(_stop, 0) + 1
	if _tries[_stop] >= 4:
		print("SKIP past rest stop %d" % (_stop + 1))
		_report.append("SKIPPED stretch after stop %d" % _stop)
		_stop += 1
		if _stop >= world.terrain.checkpoints.size() - 1 or _stop >= _end_stop:
			_finish_report()
			return
	_stop_fuel = maxf(_stop_fuel, STOP_FUEL)
	_reset.call_deferred()


func _finish_report() -> void:
	state = State.WON
	print("TRIP REPORT  x=%d of %d  time=%.0fs (%.1f real min)  wrecks=%d" % [x, world.terrain.finish_x, clock, clock / GameState.PACE / 60.0, wrecks])
	for l in _report:
		print("  " + l)
	Audio.stop_all()
	get_tree().quit()
