class_name BusShadow
extends Node2D
## A soft shadow on the road straight below the bus. It shrinks and fades as the
## bus climbs and sharpens as it comes down, so you can judge a landing.
## While airborne, a subtle colored rim signals alignment with the road slope
## below (or the upcoming far lip while soaring over a gap): green (perfect),
## cyan (good), amber (hard), red (wreck angle).

const MAX_H := 520.0

var terrain: Terrain
var bus: Bus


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
	var half := roundf(58.0 * (1.0 - t * 0.55))
	var a := 0.42 * (1.0 - t) + 0.08
	for row in 3:  # a flat pixel ellipse: three stacked bars, narrower at the edges
		var w: float = half - (0.0 if row == 1 else 10.0) - t * 6.0
		draw_rect(Rect2(roundf(c.x - w), roundf(ground) - 2 + row, w * 2.0, 1), Color(0, 0, 0, a))
	if bus.airborne and h > 14.0:
		var slope_angle := _slope_at(c.x)
		var col := _angle_color(slope_angle)
		col.a = clampf(0.85 * (1.0 - t * 0.55), 0.25, 0.85)
		var rw := maxf(10.0, half - 4.0)
		draw_rect(Rect2(roundf(c.x - rw), roundf(ground) - 3, rw * 2.0, 2), col)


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
