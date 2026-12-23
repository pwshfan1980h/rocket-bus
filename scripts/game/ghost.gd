class_name Ghost
extends Node2D
## Your best attempt at this level (this session only), replayed as a see-through
## bus when you retry. Level records every run with record(); the best one is kept.

const RATE := 30.0  ## samples per second of run clock
const STRIDE := 7  ## floats per sample: chassis x, y, rotation, wheel0 x, y, wheel1 x, y
const PIECES := ["bus_lower_r", "bus_lower_f", "bus_upper_r", "bus_upper_f", "bus_door", "bus_hood",
	"bus_roof_r", "bus_roof_f", "bus_rack", "bus_sign", "bus_bumper_f"]

## level key -> {"frames": PackedFloat32Array, "rank": float}
static var best := {}

var frames: PackedFloat32Array
var clock_ref: Callable  ## returns the current run clock
var _body: Node2D
var _wheels: Array[Sprite2D] = []


## rank: higher is better (finished runs beat unfinished; then faster / further).
static func offer(key: String, run: PackedFloat32Array, rank: float) -> void:
	if run.size() < STRIDE * 10:
		return
	if not best.has(key) or rank > best[key].rank:
		best[key] = {"frames": run, "rank": rank}


static func sample(bus: Bus, into: PackedFloat32Array) -> void:
	var c := bus.chassis
	into.append_array([c.global_position.x, c.global_position.y, c.rotation,
		bus.wheels[0].global_position.x, bus.wheels[0].global_position.y,
		bus.wheels[1].global_position.x, bus.wheels[1].global_position.y])


func _ready() -> void:
	modulate = Color(0.7, 0.95, 1.0, 0.38)
	_body = Node2D.new()
	add_child(_body)
	var rocket := Sprite2D.new()
	rocket.texture = Bus.TEX_ROCKET
	rocket.centered = false
	rocket.position = Bus.ROCKET_POS
	_body.add_child(rocket)
	for piece in PIECES:
		var s := Sprite2D.new()
		s.texture = preload("res://assets/sprites/route_99.svg") if piece == "bus_sign" else load("res://assets/sprites/%s.png" % piece)
		s.centered = false
		s.position = Bus.CANVAS_ORIGIN
		_body.add_child(s)
	for i in 2:
		var w := Sprite2D.new()
		w.texture = Bus.TEX_WHEEL
		add_child(w)
		_wheels.append(w)
	var tag := Label.new()
	tag.text = "BEST"
	tag.label_settings = PixelFont.settings(8, Color.WHITE, 0)
	tag.position = Vector2(-14, -40)
	_body.add_child(tag)


func _process(_delta: float) -> void:
	var n := frames.size() / STRIDE
	if n <= 0:
		visible = false
		return
	var sample_f: float = clock_ref.call() * RATE
	visible = sample_f < float(n)
	if not visible:
		return
	var i := clampi(int(floorf(sample_f)), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var frac := clampf(sample_f - float(i), 0.0, 1.0)
	var k0 := i * STRIDE
	var k1 := j * STRIDE
	_body.position = Vector2(lerpf(frames[k0], frames[k1], frac), lerpf(frames[k0 + 1], frames[k1 + 1], frac))
	_body.rotation = lerp_angle(frames[k0 + 2], frames[k1 + 2], frac)
	for w in 2:
		var prev := _wheels[w].position
		var idx := 3 + w * 2
		_wheels[w].position = Vector2(
			lerpf(frames[k0 + idx], frames[k1 + idx], frac),
			lerpf(frames[k0 + idx + 1], frames[k1 + idx + 1], frac)
		)
		_wheels[w].rotation += (_wheels[w].position.x - prev.x) / Bus.WHEEL_RADIUS
