class_name FuelCan
extends Area2D
## Bobbing jerry can. Driving (or flying) through it tops up the rocket.

signal collected

const AMOUNT := 48.0

var _time := 0.0
var _taken := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # the bus
	monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22
	shape.shape = circle
	add_child(shape)
	var light := PointLight2D.new()
	light.texture = preload("res://assets/sprites/light_radial.png")
	light.color = Color(1, 0.3, 0.3)
	light.energy = 0.8
	light.texture_scale = 0.8
	add_child(light)
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _on_body(body: Node) -> void:
	if _taken:
		return
	var bus := body.get_parent() as Bus
	if bus == null or bus.is_crashed:
		return
	_taken = true
	bus.fuel = minf(bus.fuel_capacity, bus.fuel + AMOUNT)
	Audio.play("fuel_pickup", -2.0)
	Fx.float_text(global_position + Vector2(0, -16), "+FUEL", Color("#ff5a5a"))
	collected.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.8, 1.8), 0.15)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)


func _draw() -> void:
	var y := roundf(sin(_time * 3.0) * 2.0)
	var body := Color("#e03030")
	var ink := Color("#3a0a1c")
	var ring := 0.5 + 0.5 * sin(_time * 4.0)
	draw_circle(Vector2(0, y), 14 + ring * 2, Color(1, 0.55, 0.25, 0.07 + 0.06 * ring))
	draw_arc(Vector2(0, y), 13 + ring * 2, 0, TAU, 20, Color(1, 0.9, 0.4, 0.25 + 0.4 * ring), 1.0)
	draw_rect(Rect2(-7, -8 + y, 14, 16), ink)
	draw_rect(Rect2(-5, -12 + y, 11, 5), ink)
	draw_rect(Rect2(-6, -7 + y, 12, 14), body)
	draw_rect(Rect2(-6, -7 + y, 2, 14), body.lightened(0.35))
	draw_rect(Rect2(4, -7 + y, 2, 14), body.darkened(0.3))
	draw_rect(Rect2(-6, -7 + y, 12, 1), body.lightened(0.5))
	draw_rect(Rect2(-4, -11 + y, 3, 4), Color("#ffcc26"))  # cap
	draw_rect(Rect2(0, -11 + y, 5, 1), body.lightened(0.2))  # handle
	draw_rect(Rect2(4, -11 + y, 1, 4), body)
	for k in 4:  # a flame stencilled on the side
		draw_rect(Rect2(-k * 0.5 - 0.5, -4 + k * 2 + y, 1 + k, 2), Color("#ffd86a") if k > 1 else Color("#fff0c0"))
