class_name Dashboard
extends Control
## Instruments, a live crew strip and a hazard alert, all on UiKit plates.
const METAL := UiKit.METAL
const GOLD := UiKit.GOLD
const MINT := UiKit.MINT
const HOT := UiKit.HOT
var level: Node
var clock := 0.0
var drain := 1.0
var perk_time := 0.0
var perk_id := 0
var perk_text := ""
var trip := false  ## Road Trip shows less: the road ahead, speed and fuel


func crew_call(id: int, message: String) -> void:
	perk_time = 1.5
	perk_id = id
	perk_text = message


func _process(dt: float) -> void:
	clock += dt
	perk_time -= dt
	queue_redraw()


func _plate(rect: Rect2) -> void:
	UiKit.plate(self, rect)


func _text(pos: Vector2, message: String, col: Color) -> void:
	draw_string(PixelFont.get_font(), pos, message, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


func _draw() -> void:
	if not is_instance_valid(level.bus):
		return
	var bus: Bus = level.bus
	if not trip:
		_plate(Rect2(6, 5, 142, 36))
		_plate(Rect2(211, 33, 90, 11))
	_plate(Rect2(156, 5, 200, 26))
	_plate(Rect2(364, 5, 110, 36))
	for i in 0 if trip else 4:
		var rider: Dictionary = bus.passengers.riders[i]
		var p := Vector2(74 + i * 18, 20)
		draw_rect(Rect2(p, Vector2(15, 18)), Color("#3a294b"))
		if rider.aboard:
			var sprite: Sprite2D = rider.sprite
			var src := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
			var crop := Vector2(src.x, minf(src.y, 10.0))
			var crop_off := Vector2(0.0, 1.0) if src.y > 10.0 else Vector2.ZERO
			var dims := Vector2(11, 14)
			var bounce := roundf(clampf(rider.offset.y, -1, 1))
			draw_texture_rect_region(
				sprite.texture, Rect2(p + Vector2(2, 1 + bounce), dims), Rect2(Vector2(sprite.frame_coords) * src + crop_off, crop)
			)
			for j in mini(rider.bonks, 3):
				draw_rect(Rect2(p.x + 1 + j * 5, p.y + 16, 4, 2), HOT)
		else:
			draw_line(p + Vector2(3, 9), p + Vector2(11, 9), METAL, 2)
	var speed := absf(bus.chassis.linear_velocity.x)
	var c := Vector2(385, 23)
	draw_circle(c, 16, Color("#120e24"))
	draw_arc(c, 14, -PI * 1.12, 0.12 * PI, 24, Color("#958398"), 2)
	for j in 13:
		var v := Vector2.from_angle(lerpf(-PI * 1.12, 0.12 * PI, j / 12.0))
		draw_line(c + v * 11, c + v * 14, HOT if j > 9 else GOLD, 2)
	var a := lerpf(-PI * 1.12, 0.12 * PI, minf(speed / 790, 1.0)) + sin(clock * 54) * speed * 0.00006
	draw_line(c, c + Vector2.from_angle(a) * 11, HOT, 2)
	draw_circle(c, 2, Color.WHITE)
	_text(Vector2(374, 37), "%03d" % roundi(speed * 0.24), Color.WHITE)
	var fuel := bus.fuel_ratio() * drain
	_text(Vector2(411, 17), "FUEL", GOLD)
	_text(Vector2(411, 38), "%03d%%" % roundi(fuel * 100), Color.WHITE)
	for i in 12:
		var col := HOT.lerp(GOLD, 0.5 + sin(clock * 16) * 0.5) if fuel <= 0.25 else MINT if bus.rocket_firing else HOT
		draw_rect(Rect2(411 + i * 5, 20, 4, 9), col if i < ceilf(fuel * 12) else METAL)
	if level.state != level.State.PLAY:
		return
	if level.combo >= 2:
		var combo: int = level.combo
		_plate(Rect2(369, 62, 104, 15))
		_text(
			Vector2(373, 73),
			("WILD" if combo >= 5 else "COMBO") + " x%d" % combo,
			GOLD if combo < 5 else Color.from_hsv(fmod(clock, 1), 0.6, 1.0)
		)
	if perk_time > 0:
		_plate(Rect2(7, 208, 150, 24))
		var frame := int(clock * 7) % 3
		if perk_id == 1:
			draw_texture_rect_region(Bus.TEX_DOG, Rect2(11, 211, 23, 17), Rect2(frame * 12, 0, 12, 9))
		else:
			var y: int = Fleet.FACES[perk_id] * 10
			draw_texture_rect_region(BusPassengers.SHEET, Rect2(13, 210, 16, 20), Rect2(frame * 8, y, 8, 10))
		_text(Vector2(38, 219), Fleet.CREW[perk_id][0], GOLD)
		_text(Vector2(38, 229), perk_text, MINT)
	var warning := ""
	var front := -INF
	if level.events:
		warning = level.events.warning
		front = level.events.front
	elif level._job and level._job.chase:
		front = level._job.chase.front
	if warning != "" or front != -INF:
		_alert(bus.chassis.position, front, warning)


## A blinking plate under the clock: what's coming, and how far behind it is.
func _alert(pos: Vector2, front: float, warning: String) -> void:
	var near := true
	if front != -INF:
		var gap := pos.x - front
		near = gap < 550.0
		warning = "%s %dM" % ["AVALANCHE" if level.events else "MUDSLIDE", maxi(0, roundi(gap * 0.1))]
	var w := warning.length() * 8.0 + 34.0
	var x := roundf(256.0 - w * 0.5)
	var col := UiKit.HOT if near else UiKit.MINT
	UiKit.plate(self, Rect2(x, 50, w, 13), col if near else UiKit.METAL)
	_text(Vector2(x + 17, 61), warning, col)
	if near and fmod(clock, 0.5) > 0.28:
		return
	for side in [x + 7, x + w - 8]:  # hazard triangles
		for k in 4:
			draw_rect(Rect2(side - k, 53 + k * 2, k * 2 + 1, 2), UiKit.GOLD)
		draw_rect(Rect2(side, 55, 1, 3), UiKit.INK)
