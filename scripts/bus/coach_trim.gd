class_name CoachTrim
extends Node2D
## Accessories follow the chassis and travel with the fitted roof rack on impact.
var kit: Array
var wear := 0


func _draw() -> void:
	var ink := Color("#251329")
	var paint: Color = Fleet.COLORS[kit[1]]
	var shine := paint.lightened(0.55)
	var pink := Color("#ff287d")
	# A continuous dark frame separates the riders and the road from bright skies.
	draw_line(Vector2(-40, -12), Vector2(40, -12), ink, 2)
	draw_line(Vector2(-39, -10), Vector2(38, -10), shine, 1)
	draw_line(Vector2(-40, -11), Vector2(-40, 17), ink, 2)
	draw_line(Vector2(40, -9), Vector2(40, 4), ink, 2)
	for pane in Bus.WINDOWS:
		var frame := Rect2(Bus.BODY_ORIGIN + pane.position, pane.size)
		draw_rect(frame.grow(0.5), ink, false, 1)
		draw_line(frame.position, frame.position + Vector2(frame.size.x, 0), Color("#102239bb"), 2)
		draw_line(frame.position + Vector2(1, 1), frame.position + Vector2(5, 1), Color("#d2fcffcd"), 1)
		draw_line(frame.end - Vector2(frame.size.x, 0), frame.end, Color("#6d3d53"), 1)
	for x in Bus.WHEEL_X:
		draw_arc(Vector2(x, 22), 13, PI + 0.13, TAU - 0.13, 12, ink, 3)
		draw_arc(Vector2(x, 22), 14, PI + 0.38, PI * 1.61, 8, Color("#c4b3c6"), 1)
	draw_line(Vector2(40, 3), Vector2(56, 8), ink, 2)
	draw_line(Vector2(41, 4), Vector2(54, 8), shine, 1)
	draw_line(Vector2(56, 8), Vector2(56, 15), ink, 2)
	draw_rect(Rect2(50, 8, 5, 4), ink)
	draw_rect(Rect2(51, 8, 3, 3), Color("#fff9c5"))
	draw_rect(Rect2(-40, 10, 3, 6), ink)
	draw_rect(Rect2(-40, 11, 2, 3), Color("#ff264e"))
	for x in [-37, -31, 29, 35]:
		draw_rect(Rect2(x, -11, 3, 2), Color("#fff09a"))
	draw_rect(Rect2(-7, 19, 25, 3), ink)
	draw_line(Vector2(-7, 19), Vector2(18, 19), Color("#b1a8c4"), 1)
	for i in 4:
		draw_rect(Rect2(-36 + i * 9, 7, 5, 2), pink)
	draw_colored_polygon(
		PackedVector2Array(
			[
				Vector2(11, 6),
				Vector2(26, 6),
				Vector2(19, 10),
				Vector2(23, 10),
				Vector2(12, 14),
				Vector2(16, 10),
				Vector2(11, 10)
			]
		),
		pink
	)
	if kit[0] == 1:
		for x in Bus.WHEEL_X:
			draw_arc(Vector2(x, 21), 15, PI + 0.12, TAU - 0.12, 8, ink, 4)
			draw_arc(Vector2(x, 21), 16, PI + 0.12, TAU - 0.12, 8, shine, 1)
		draw_rect(Rect2(55, 5, 4, 14), ink)
		draw_rect(Rect2(56, 5, 2, 14), Color("#cfb7bb"))
		draw_rect(Rect2(45, 15, 14, 3), ink)
	elif kit[0] == 2:
		draw_colored_polygon(PackedVector2Array([Vector2(-40, 4), Vector2(-53, -19), Vector2(-30, -6)]), paint)
		draw_line(Vector2(-51, -16), Vector2(-35, -5), shine, 2)
		draw_arc(Vector2(31, -9), 12, PI, TAU, 10, Color("#8deaff"), 3)
		draw_circle(Vector2(31, -11), 9, Color("#6ddcff66"))
	match kit[5]:
		1:
			draw_colored_polygon(
				PackedVector2Array([Vector2(-15, -20), Vector2(-17, -41), Vector2(-2, -34), Vector2(9, -20)]),
				Color("#369bbc")
			)
			draw_line(Vector2(-17, -41), Vector2(-14, -21), Color("#aafffa"), 2)
		2:
			draw_circle(Vector2(0, -31), 7, Color("#45eac5"))
			draw_rect(Rect2(-15, -30, 30, 5), Color("#826eff"))
			for k in 5:
				draw_rect(Rect2(-13 + k * 6, -29, 3, 2), Color("#dcff36"))
		3:
			draw_circle(Vector2(0, -30), 10, paint)
			draw_circle(Vector2(8, -39), 7, Color("#ffdd27"))
			draw_rect(Rect2(11, -40, 2, 2), ink)
			draw_rect(Rect2(14, -37, 6, 3), Color("#ff6625"))
	for i in wear:
		var a := Vector2(-36 + (i * 17) % 65, 7 + (i * 3) % 7)
		draw_line(a, a + Vector2(6, -3), ink, 2)
		draw_line(a + Vector2(1, 2), a + Vector2(6, -1), Color("#f6cea1"), 1)
