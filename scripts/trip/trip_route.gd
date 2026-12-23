class_name TripRoute
## The Road Trip, coast to volcano, written as a list of moves.
##
## Every edge is built from the bus's own physics: `reach` is the share of its natural
## flight the gap uses at speed `v` (0.6 is roomy, 0.95 is tight, past 1.0 needs the rocket).
## So difficulty is set here, not guessed, and it holds in low gravity too.
##
## Each world follows one shape: arrive and look around, learn its trick safely, do it for
## real, meet it with something else, breathe, then one last hard stretch. Rest stops
## (checkpoints) sit where the driving is quiet.

const VERSION := 1  ## bump when the road changes, so old saves start over
const TOP := 440.0  ## flat-out on level ground, px/s
const G := 700.0
const KERB := 15.0  ## height of the lip on ledges and steps

var segs: Array = []
var gravity := 1.0
var tag := ""  ## names the current stretch, for the tester's report
var _h := 0.0  # height gained so far (+ is down)
var _rng := RandomNumberGenerator.new()


static func build() -> Array:
	var r := TripRoute.new()
	r._rng.seed = 99
	r._city()
	r._desert()
	r._jungle()
	r._mountain()
	r._snow()
	r._moon()
	r._border()
	r._volcano()
	return r.segs


# --- The worlds ----------------------------------------------------------------

func _city() -> void:
	tag = "city: first hops"
	cruise(2600)
	crack(56)
	flat(520)
	crack(64)
	flat(700)
	edge(0.45, 22, 0, TOP, "water")  # low enough to survive holding D the whole way over
	flat(800)
	edge(0.5, 40, 0, TOP, "water")
	flat(900)
	edge(0.55, 48, 0, TOP)
	flat(620)
	rest()
	tag = "city: broken overpass"
	climb(120)
	flat(560)
	for k in 3:
		edge(0.6, 0, 46, TOP)
		flat(480)
	cruise(1700)
	edge(0.65, 50, -20, TOP, "water")
	flat(840)
	edge(0.65, 50, 24, TOP, "water")
	flat(700)
	rest()
	look("city@night", 3600, "", "music_city_night")
	cruise(4200)
	tag = "city: the first burn"
	can()
	flat(420)
	edge(1.15, 54, 0, TOP, "water")
	flat(900)
	bumps(3)
	edge(0.7, 50, 0, TOP)
	flat(460)
	edge(0.7, 50, 0, TOP)
	flat(700)
	rest()
	tag = "city: stairwell"
	climb(170)
	flat(260)
	stairs(4, 52, 360, 380)
	flat(300)
	islet(330, 90)
	cruise(1500)
	tag = "city: river piers"
	can()
	flat(380)
	piers(3, 460, 0.7, 40, TOP, "water")
	flat(420)
	edge(1.2, 56, 0, TOP, "water")
	flat(900)
	rest()


func _desert() -> void:
	look("desert@dawn", 5200)
	cruise(6200)
	tag = "desert: open road"
	edge(0.7, 54, 20)
	hillside(110, 420)
	edge(0.75, 54, 0)
	flat(520)
	bowl(110)
	edge(0.8, 52, 0)
	flat(700)
	rest()
	tag = "desert: crumbling bridges"
	bridge(330)
	flat(620)
	bridge(420)
	flat(360)
	edge(0.75, 52, 30)
	flat(300)
	can()
	flat(400)
	bridge(520)
	flat(700)
	rest()
	look("desert@noon", 3600)
	cruise(4300)
	tag = "desert: freight line"
	can()
	flat(400)
	edge(1.3, 56, 0, TOP, "chasm", "train")
	flat(760)
	can()
	flat(420)
	edge(1.4, 56, 30, TOP, "chasm", "train")
	flat(700)
	rest()
	tag = "desert: mesa steps"
	islet(320, 80)
	climb(200)
	drop(110, 1.3)
	flat(340)
	drop(130, 1.3)
	flat(700)
	cruise(1500)
	tag = "desert: canyon run"
	bridge(360)
	flat(300)
	edge(0.8, 54, 0)
	flat(420)
	can()
	flat(330)
	edge(1.45, 58, 0)
	flat(520)
	islet(310, 70)
	bridge(420)
	flat(800)
	rest()
	look("desert", 3200, "sandstorm")
	cruise(3400)
	tag = "desert: sandstorm"
	edge(0.8, 54, 0)
	flat(460)
	edge(0.8, 54, 0)
	flat(380)
	can()
	flat(330)
	edge(1.4, 58, 40)
	hillside(120, 460)
	flat(600)
	rest()


func _jungle() -> void:
	look("jungle@noon", 5200)
	cruise(6000)
	tag = "jungle: mud and momentum"
	mud(220)
	flat(420)
	edge(0.65, 50, 0, 380, "swamp", "none")
	flat(500)
	mud(240)
	can()
	flat(260)
	edge(0.95, 50, 0, 380, "swamp", "none")
	flat(700)
	rest()
	tag = "jungle: swing bridges"
	edge(0.9, 50, 0, TOP, "water", "swing")
	flat(620)
	can()
	flat(360)
	edge(1.35, 54, 0, TOP, "water", "swing")
	flat(520)
	edge(0.85, 50, 30, TOP, "swamp", "swing")
	flat(700)
	rest()
	look("jungle", 3400, "rain")
	cruise(4300)
	tag = "jungle: temple steps"
	climb(230)
	flat(240)
	stairs(5, 64, 300, 350)
	flat(420)
	drop(120, 1.35)
	flat(700)
	rest()
	tag = "jungle: stepping stones"
	islet(320, 70, "swamp")
	piers(3, 340, 0.75, 38, 400, "swamp")
	flat(700)
	islet(300, 60, "swamp")
	can()
	flat(300)
	piers(4, 280, 0.75, 36, 380, "swamp")
	flat(360)
	edge(1.3, 54, 0, TOP, "swamp", "swing")
	flat(800)
	rest()
	look("jungle@night", 3400, "", "music_temple")
	cruise(3600)
	tag = "jungle: night crossing"
	mud(200)
	can()
	flat(320)
	edge(1.15, 52, 0, 400, "swamp", "swing")
	flat(420)
	stairs(3, 70, 260, 340)
	islet(310, 60, "water")
	can()
	flat(330)
	edge(1.5, 58, 0, TOP, "water", "swing")
	flat(900)
	rest()


func _mountain() -> void:
	look("mountain@dawn", 5200)
	cruise(3400)
	climb(260)
	cruise(2600)
	tag = "mountain: match the slope"
	drop(110, 1.4)
	flat(520)
	climb(140)
	drop(150, 1.5)
	flat(560)
	climb(170)
	drop(180, 1.6)
	flat(700)
	rest()
	tag = "mountain: ledges"
	climb(220)
	ledges([[340, 90, 330], [300, 100, 310], [280, 110, 300]])
	flat(760)
	rest()
	look("mountain@noon", 3400)
	cruise(4200)
	tag = "mountain: cable car"
	can()
	flat(380)
	edge(1.4, 56, 0, TOP, "chasm", "cable")
	flat(700)
	climb(180)
	drop(150, 1.6)
	flat(300)
	islet(310, 60)
	edge(0.85, 54, -30)
	flat(700)
	rest()
	tag = "mountain: goat path"
	climb(260)
	ledges([[300, 110, 310], [270, 120, 290], [250, 130, 280], [250, 110, 270]])
	hillside(140, 520)
	can()
	flat(420)
	edge(1.55, 60, 0, TOP, "chasm", "rocks")
	flat(800)
	rest()
	look("mountain", 3400, "rain")
	cruise(3400)
	tag = "mountain: storm pass"
	climb(300)
	drop(170, 1.7)
	flat(240)
	islet(300, 55, "water")
	edge(0.85, 54, 0, TOP, "water", "none")
	hillside(150, 480)
	can()
	flat(340)
	edge(1.5, 58, 40, TOP, "chasm", "rocks")
	flat(420)
	drop(130, 1.6)
	flat(900)
	rest()


func _snow() -> void:
	look("snow@noon", 5200)
	cruise(6000)
	tag = "snow: thin grip"
	ice(260)
	flat(360)
	edge(0.75, 52, 0, TOP, "ice", "none")
	flat(300)
	ice(300)
	flat(320)
	edge(0.8, 52, 30, TOP, "ice", "none")
	flat(700)
	rest()
	islet(320, 70, "ice")
	rest()
	tag = "snow: ice floes"
	edge(0.85, 50, 0, TOP, "ice", "floe")
	flat(520)
	can()
	flat(340)
	edge(1.35, 54, 0, TOP, "ice", "floe")
	flat(480)
	piers(3, 340, 0.75, 38, 400, "ice")
	flat(700)
	rest()
	look("snow@dawn", 3400)
	cruise(3800)
	tag = "snow: frozen stairs"
	climb(240)
	flat(220)
	stairs(4, 66, 330, 330)
	ice(220)
	flat(380)
	islet(300, 55, "ice")
	drop(150, 1.6)
	flat(700)
	rest()
	look("snow", 3400, "blizzard", "music_blizzard")
	cruise(3400)
	tag = "snow: avalanche"
	segs.append({"t": "avalanche"})
	edge(0.75, 52, 0, TOP, "chasm", "none")
	flat(420)
	edge(0.75, 52, 40, TOP, "chasm", "none")
	hillside(130, 480)
	can()
	flat(300)
	edge(1.25, 56, 0, TOP, "ice", "none")
	flat(420)
	edge(0.8, 52, 0, TOP, "ice", "none")
	flat(460)
	hillside(120, 460)
	can()
	flat(300)
	edge(1.3, 56, 0, TOP, "chasm", "none")
	flat(1400)
	segs.append({"t": "avalanche_end"})
	rest()
	tag = "snow: summit"
	climb(300)
	ledges([[300, 120, 300], [280, 130, 280]])
	flat(300)
	ice(200)
	can()
	flat(360)
	edge(1.6, 62, 0, TOP, "ice", "floe")
	flat(900)
	rest()


func _moon() -> void:
	look("moon", 6000)
	gravity = 0.4
	cruise(7000)
	tag = "moon: light feet"
	edge(0.6, 40, 0, 380, "chasm", "none")
	flat(900)
	edge(0.7, 44, 0, 400, "chasm", "none")
	flat(900)
	edge(0.8, 44, 40, 400, "chasm", "sling")
	flat(900)
	rest()
	tag = "moon: craters"
	bowl(160)
	edge(0.8, 46, 0, 400, "chasm", "none")
	flat(700)
	bowl(190)
	can()
	flat(420)
	edge(1.15, 50, 0, 400, "chasm", "sling")
	flat(1100)
	rest()
	cruise(3600)
	tag = "moon: don't overshoot"
	islet(320, 90, "chasm", 40)
	flat(400)
	piers(3, 620, 0.75, 34, 340)
	flat(700)
	islet(290, 80, "chasm", 40)
	climb(260)
	drop(200, 1.1)
	flat(900)
	rest()
	tag = "moon: dark side"
	can()
	flat(460)
	edge(1.3, 52, 0, 420, "chasm", "sling")
	flat(760)
	piers(4, 520, 0.75, 32, 320)
	flat(500)
	islet(280, 70, "chasm", 40)
	can()
	flat(460)
	edge(1.45, 54, 60, 420, "chasm", "sling")
	flat(1100)
	rest()
	cruise(3000)


func _border() -> void:
	look("border", 6000)
	gravity = 0.75
	cruise(6600)
	tag = "border: gates"
	edge(0.7, 48, 0, 420, "chasm", "none")
	flat(700)
	edge(0.7, 48, 0, 420, "chasm", "gate")
	flat(900)
	edge(0.8, 50, 30, 420, "chasm", "gate")
	flat(900)
	rest()
	tag = "border: islands"
	piers(4, 380, 0.75, 38, 380)
	flat(760)
	can()
	flat(420)
	edge(1.3, 54, 0, 430, "chasm", "none")
	flat(620)
	islet(310, 60)
	piers(4, 300, 0.75, 36, 350)
	flat(500)
	islet(290, 55)
	rest()
	cruise(3000)
	tag = "border: falling away"
	climb(260)
	ledges([[320, 110, 310], [300, 120, 290], [280, 130, 270], [270, 130, 260]])
	flat(700)
	can()
	flat(420)
	edge(1.4, 56, 0, 430, "chasm", "gate")
	flat(900)
	rest()
	tag = "border: the void"
	piers(3, 300, 0.8, 38, 370)
	flat(420)
	can()
	flat(400)
	edge(1.5, 56, 40, 430, "chasm", "none")
	flat(420)
	climb(180)
	drop(170, 1.5)
	islet(290, 50)
	islet(280, 50)
	edge(0.85, 50, 0, 420, "chasm", "gate")
	flat(1000)
	rest()


func _volcano() -> void:
	look("volcano", 6000)
	gravity = 1.0
	cruise(6600)
	tag = "volcano: first heat"
	edge(0.8, 54, 0, TOP, "lava", "none")
	flat(560)
	edge(0.85, 54, 0, TOP, "lava", "geyser")
	flat(520)
	can()
	flat(320)
	edge(1.35, 58, 0, TOP, "lava", "geyser")
	flat(760)
	rest()
	tag = "volcano: basalt columns"
	piers(4, 300, 0.8, 40, 390, "lava")
	islet(310, 55, "lava")
	climb(220)
	ledges([[270, 120, 300], [250, 130, 280], [240, 130, 270]], "lava")
	flat(760)
	rest()
	look("volcano@night", 3400)
	cruise(3600)
	tag = "volcano: burning bridges"
	bridge(420, "lava")
	flat(340)
	edge(0.85, 54, 0, TOP, "lava", "geyser")
	flat(160)
	can()
	flat(260)
	bridge(520, "lava")
	islet(300, 50, "lava")
	can()
	flat(320)
	edge(1.5, 60, 0, TOP, "lava", "none")
	flat(760)
	rest()
	tag = "volcano: descent"
	climb(320)
	drop(190, 1.8)
	flat(260)
	drop(170, 1.8)
	flat(260)
	stairs(4, 74, 230, 330, "lava")
	islet(290, 50, "lava")
	can()
	flat(330)
	edge(1.55, 60, 30, TOP, "lava", "geyser")
	flat(760)
	rest()
	look("volcano", 3200, "ash", "music_finale")
	cruise(3000)
	tag = "volcano: everything at once"
	piers(4, 270, 0.8, 40, 380, "lava")
	flat(300)
	bridge(420, "lava")
	flat(260)
	can()
	flat(300)
	edge(1.45, 60, 0, TOP, "lava", "geyser")
	flat(360)
	climb(240)
	ledges([[250, 130, 280], [240, 130, 270]], "lava")
	can()
	flat(300)
	drop(180, 1.8)
	islet(290, 48, "lava")
	islet(280, 48, "lava")
	rest()
	tag = "volcano: the crater"
	can()
	flat(380)
	edge(1.6, 62, 0, TOP, "lava", "none")
	flat(300)
	piers(3, 280, 0.82, 40, 380, "lava")
	islet(280, 45, "lava")
	can()
	flat(300)
	edge(1.65, 64, 0, TOP, "lava", "geyser")
	flat(1100)
	segs.append({"t": "finish", "len": 300})


# --- Moves -----------------------------------------------------------------------

func flat(length: float) -> void:
	segs.append({"t": "flat", "len": length})


func can() -> void:
	segs.append({"t": "fuel"})


## Room afterwards to get back up to speed from a standstill: this is where wrecks restart.
func rest() -> void:
	flat(160)
	segs.append({"t": "checkpoint"})
	flat(560)


func look(biome: String, blend: float, weather := "", music := "") -> void:
	segs.append({"t": "look", "biome": biome, "blend": blend, "weather": weather, "music": music})


## A long eased slope: dy < 0 climbs. Long enough that the wheels stay down at full speed.
func _slope(dy: float, stretch := 1.0) -> void:
	segs.append({"t": "slope", "len": 46.0 * sqrt(absf(dy)) / sqrt(gravity) * stretch, "dy": dy})
	_h += dy


func climb(dy: float) -> void:
	_slope(-dy, 1.35)


## Quiet miles: slow swells that drift the road back toward its usual height.
func cruise(length: float) -> void:
	var left := length
	var down := _h < 0.0
	while left > 300.0:
		var dy := _rng.randf_range(34, 96)
		if absf(_h) > 160.0:
			dy = minf(absf(_h) * 0.45, 150.0)
			down = _h < 0.0
		_slope(dy if down else -dy, _rng.randf_range(1.15, 1.6))
		left -= segs[-1].len
		down = not down
		var rest_len := _rng.randf_range(120, 340)
		flat(rest_len)
		left -= rest_len


## Low swells close together: a loose, bouncy stretch.
func bumps(count: int) -> void:
	segs.append({"t": "hill", "len": 380.0 * count, "amp": 20.0, "waves": count})


func bowl(depth: float) -> void:
	_slope(depth)
	flat(90)
	_slope(-depth)
	flat(240)


func mud(length: float) -> void:
	segs.append({"t": "mud", "len": length})


func ice(length: float) -> void:
	segs.append({"t": "ice", "len": length})


## A split in the road, narrow enough to roll over.
func crack(width: float) -> void:
	_gap(width, 6.0, TOP, "chasm", "none")


func _gap(length: float, dy: float, v: float, kind: String, event: String) -> void:
	segs.append({"t": "gap", "len": length, "dy": dy, "kind": kind, "v": v, "event": event, "tag": tag})
	_h += dy


## How far the bus flies off a lip of height `lip` at speed v before it's `dy` below the road.
func flight(v: float, lip: float, dy: float, run := 160.0) -> float:
	var g := G * gravity
	var angle := atan(1.6 * lip / run)
	var speed := sqrt(maxf(v * v - g * lip, 10000.0))
	var up := speed * sin(angle)
	return speed * cos(angle) * (up + sqrt(maxf(0.0, up * up + 2.0 * g * (lip + dy)))) / g


## The basic question. lip: ramp height (0 = the road just ends). dy: landing below (+) or above.
func edge(reach: float, lip: float, dy: float, v := TOP, kind := "chasm", event := "none") -> void:
	if lip > 0.0:
		segs.append({"t": "ramp", "len": 160.0, "rise": lip})
	_gap(maxf(60.0, flight(v, lip, dy) * reach - 24.0), dy, v, kind, event)


func bridge(length: float, kind := "chasm") -> void:
	_gap(length, 0.0, TOP, kind, "bridge")


## The careful jump: a small island with its own ramp out. At the posted speed you land on the
## flat and roll up the ramp; flat out, you meet the ramp's face instead. `room` is the slack.
func islet(v: float, room := 60.0, kind := "chasm", lip := 50.0) -> void:
	segs.append({"t": "advice", "v": v})
	flat(460)
	edge(0.8, lip, 0, v, kind)
	flat(maxf(90.0, flight(v, lip, 0) - segs[-1].len + room * 0.6))
	segs.append({"t": "ramp", "len": 110.0, "rise": 34.0})
	_gap(maxf(58.0, flight(v * 0.95, 34, 14, 110.0) * 0.72 - 24.0), 14.0, v, kind, "none")
	flat(460)


## Falling onto a hillside. steep: how sharply it drops away at the top.
func drop(dy: float, steep: float) -> void:
	flat(260)
	segs.append({"t": "advice", "v": 330.0})
	flat(300)
	edge(0.7, 0, dy, 330)
	hillside(dy, dy * 2.2 / tan(deg_to_rad(20.0 * steep)))


func hillside(dy: float, length: float) -> void:
	segs.append({"t": "landing", "len": length, "dy": dy})
	_h += dy
	flat(220)


## Broken steps, down and down. Too fast and you skip one, and land badly on the next.
func stairs(count: int, dy: float, tread: float, v: float, kind := "chasm") -> void:
	segs.append({"t": "advice", "v": v})
	flat(300)
	for k in count:
		_shelf(dy, tread, v, kind, 0.45 if dy > 60.0 else 0.0)


## Level islands with a kick at the end of each.
func piers(count: int, length: float, reach: float, lip: float, v: float, kind := "chasm") -> void:
	if v < 420.0:
		segs.append({"t": "advice", "v": v})
	flat(300)
	for k in count + 1:
		edge(reach, lip, 0, v, kind)
		if k < count:
			flat(length - 160.0)


## Land short and stop: each ledge is [length, drop to the next, speed to leave it at].
func ledges(list: Array, kind := "chasm") -> void:
	segs.append({"t": "advice", "v": list[0][2]})
	flat(320)
	for l in list:
		_shelf(l[1], l[0], l[2], kind, 0.58)
	_kerb(0.62, 60, list[-1][2], kind)
	flat(300)


## A step down onto a rock shelf. `tilt` is how much of the drop is the shelf's own sloping
## face: a slow bus always arrives nose first, so tall drops need something to meet it.
func _shelf(dy: float, length: float, v: float, kind: String, tilt: float) -> void:
	_kerb(0.62 + tilt * 0.3, dy * (1.0 - tilt), v, kind)
	if tilt > 0.0:
		segs.append({"t": "landing", "len": 210.0, "dy": dy * tilt * 1.15})
		_h += dy * tilt * 1.15
		length -= 150.0
	flat(length)


## A slow edge. Without a lip the nose drops first and no one could save it.
func _kerb(reach: float, dy: float, v: float, kind: String) -> void:
	segs.append({"t": "ramp", "len": 90.0, "rise": KERB, "kerb": true})
	_gap(maxf(60.0, flight(v, KERB, dy, 90.0) * reach - 24.0), dy, v, kind, "none")
