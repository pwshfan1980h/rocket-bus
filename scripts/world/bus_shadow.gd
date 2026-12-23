class_name BusShadow
extends Node2D
## A pixel shadow lying on the road deck below the bus: it bends with the hills, is
## darkest under each wheel, breaks at the edge of a gap, and shrinks and fades as the
## bus climbs, so you can judge a landing. A towed trailer casts one too.
## While airborne, a subtle colored rim signals alignment with the road slope
## below (or the upcoming far lip while soaring over a gap): green (perfect),
## cyan (good), amber (hard), red (wreck angle).

const MAX_H := 520.0
const STEP := 8.0  ## the road is built from 8px steps, so sampling finer gains nothing
const SHADE := Color(0.05, 0.015, 0.1)

var terrain: Terrain
var bus: Bus
var towed: Trailer  ## optional: set by the job


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(bus) or bus.chassis == null or bus.is_crashed:
		return
	var c := bus.chassis.global_position
	var ground := terrain.surface_y(c.x)
	if is_nan(ground):
		if bus.airborne:
			_draw_gap_landing_cue(c)
		return
	var h := clampf(ground - c.y - 22.0, 0.0, MAX_H)
	var t := h / MAX_H
	var lean := absf(cos(bus.chassis.rotation))
	_cast(c.x + 1, lerpf(30.0, 54.0, lean) * (1.0 - t * 0.5), h)
	for wheel in bus.wheels:
		_cast(wheel.global_position.x, 15.0, _drop(wheel.global_position) * 7.0)
	if is_instance_valid(towed) and is_instance_valid(towed.body):
		var at: Vector2 = towed.body.global_position
		_cast(at.x, 34.0, maxf(0.0, _drop(at) - 8.0))
	if bus.airborne and h > 14.0:
		var col := _angle_color(_slope_at(c.x))
		col.a = clampf(0.85 * (1.0 - t * 0.55), 0.25, 0.85) * clampf((h - 14.0) / 30.0, 0.0, 1.0)  # not on every bump
		_cue(c.x, maxf(12.0, 40.0 * (1.0 - t * 0.5)), col)


## How far a wheel-sized body at `at` is above the road.
func _drop(at: Vector2) -> float:
	var y := terrain.surface_y(at.x)
	return MAX_H if is_nan(y) else maxf(0.0, y - at.y - Bus.WHEEL_RADIUS - 1.0)


## Road heights under a span, one every STEP px (NAN over a gap).
func _road(x0: float, count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in count + 1:
		out.append(terrain.surface_y(x0 + i * STEP))
	return out


## An ellipse of shade on the deck, seen edge-on: 2px columns that climb from the wheel
## line toward the far kerb. Two tones, with a dithered rim instead of a blur.
func _cast(x: float, half: float, height: float) -> void:
	var fade := 1.0 - clampf(height / MAX_H, 0.0, 1.0)
	if fade <= 0.02 or half < 3.0:
		return
	var x0 := floorf((x - half) / 2.0) * 2.0
	var columns := int(half)
	var road := _road(x0, int(ceilf(half * 2.0 / STEP)) + 1)
	for i in columns:
		var px := i * 2.0
		var k := int(px / STEP)
		var y := lerpf(road[k], road[k + 1], px / STEP - k)
		if is_nan(y):
			continue
		var u := (px + 1.0 - half) / half
		var deep := sqrt(maxf(0.0, 1.0 - u * u)) * minf(11.0, half * 0.4)
		var rim := roundf(deep) + (1.0 if i % 2 == 0 else 0.0)
		var core := roundf(deep * 0.6)
		var left := x0 + px
		y = roundf(y)
		if rim >= 1.0:
			draw_rect(Rect2(left, y - rim, 2, rim + 1), Color(SHADE, 0.3 * fade))
		if core >= 1.0:
			draw_rect(Rect2(left, y - core, 2, core + 1), Color(SHADE, 0.34 * fade * fade))


## The landing cue: a bright line along the road itself, with ticks at both ends.
func _cue(x: float, half: float, col: Color) -> void:
	var x0 := x - half
	var count := int(ceilf(half * 2.0 / STEP))
	var road := _road(x0, count)
	for i in count:
		if is_nan(road[i]) or is_nan(road[i + 1]):
			continue
		draw_line(Vector2(x0 + i * STEP, road[i] - 2), Vector2(x0 + (i + 1) * STEP, road[i + 1] - 2), col, 2.0)
	for i in [0, count]:
		if not is_nan(road[i]):
			draw_rect(Rect2(x0 + i * STEP - 1, road[i] - 6, 2, 5), col)


## While airborne over a gap, show alignment with the far landing slope both on the
## far lip and as a subtle diegetic horizon tick beneath the bus.
func _draw_gap_landing_cue(c: Vector2) -> void:
	var gap := terrain.gap_at(c.x)
	if gap.is_empty():
		return
	var land_x: float = gap.x1 + 36.0
	var slope_angle := _slope_at(land_x)
	var col := _angle_color(slope_angle)
	# Subtle target strip on the far landing lip.
	var x0: float = gap.x1 + 6.0
	var x1: float = gap.x1 + 64.0
	var y0 := terrain.surface_y(x0)
	var y1 := terrain.surface_y(x1)
	if not is_nan(y0) and not is_nan(y1):
		draw_line(Vector2(x0, y0 - 2.0), Vector2(x1, y1 - 2.0), Color(col, 0.65), 2.0)
	# Compact diegetic slope bar beneath the bus so you can match steep landings mid-flight.
	var anchor := c + Vector2(0, 32.0)
	var target_dir := Vector2.from_angle(slope_angle) * 18.0
	var bus_dir := Vector2.from_angle(bus.chassis.rotation) * 14.0
	draw_line(anchor - target_dir, anchor + target_dir, Color(1.0, 1.0, 1.0, 0.28), 2.0)
	draw_line(anchor - bus_dir, anchor + bus_dir, Color(col, 0.85), 2.0)


func _slope_at(x: float) -> float:
	var y_l := terrain.surface_y(x - 18.0)
	var y_r := terrain.surface_y(x + 18.0)
	if is_nan(y_l) or is_nan(y_r):
		return 0.0
	return atan2(y_r - y_l, 36.0)


func _angle_color(slope_angle: float) -> Color:
	var err := absf(rad_to_deg(angle_difference(slope_angle, bus.chassis.rotation)))
	if err < bus.perfect_angle:
		return Color("#7dff6a")
	if err < bus.hard_angle:
		return Color("#d8f8ff")
	if err < bus.crash_angle:
		return Color("#ff9a2e")
	return Color("#ff3b4e")
