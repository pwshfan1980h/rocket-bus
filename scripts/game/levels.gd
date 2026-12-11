class_name Levels
## 25 stunt routes and seven jobs. Each level is a short recipe; `_build` turns it into
## a long course (see terrain.gd for the segment format). The same recipe always
## builds the same course (seeded by the title), so tuning = editing numbers here.

# Save IDs never change when the play order changes.
const REGIONS := [[0,1,26,2,27,3], [25,31], [4,28,5,29,6,30,7], [8,9,10,11],
	[12,13,14,15], [16,17,18,19], [20,21,22,23], [24]]
## The ramp alone carries the bus ~200px, so every gap gets this much extra to make the rocket matter.
const GAP_EXTRA := 100.0

# title, biome, jumps, gap kinds, gap length range, landing-height range (+-px),
# fuel tank, options (zone "mud"/"ice", weather, music: a track other than the world's)
const RECIPES := [
	["FIRST DAY", "desert", 3, ["chasm"], [170, 210], 0, 60, {}],
	["OASIS HOP", "desert@noon", 4, ["water", "chasm"], [190, 240], 0, 85, {}],
	["DOUBLE TROUBLE", "desert@dawn", 5, ["chasm", "water"], [210, 260], 20, 135, {}],
	["MESA LEAP", "desert", 6, ["chasm"], [220, 280], 40, 140, {"weather": "sandstorm"}],
	["RIVER RUN", "jungle", 5, ["water", "swamp"], [220, 270], 20, 85, {"weather": "rain"}],
	["SWAMP THING", "jungle@noon", 6, ["swamp", "water"], [230, 280], 30, 125, {"zone": "mud"}],
	["CANOPY CHASE", "jungle", 6, ["chasm", "water", "swamp"], [240, 290], 40, 155, {"zone": "mud", "weather": "rain"}],
	["TEMPLE DROP", "jungle@night", 7, ["chasm", "swamp"], [250, 300], 60, 135, {"zone": "mud", "music": "music_temple"}],
	["SWITCHBACK", "mountain@dawn", 6, ["chasm", "water"], [240, 290], 40, 50, {}],
	["GOAT PATH", "mountain", 7, ["chasm"], [250, 300], 40, 70, {"weather": "rain"}],
	["EAGLE'S NEST", "mountain@noon", 7, ["chasm", "water"], [250, 300], 50, 80, {}],
	["SUMMIT RUN", "mountain", 8, ["chasm"], [260, 310], 50, 70, {"weather": "rain"}],
	["FIRST FROST", "snow@noon", 6, ["ice", "chasm"], [240, 290], 40, 65, {"zone": "ice"}],
	["FROZEN LAKE", "snow@dawn", 7, ["ice"], [250, 300], 50, 85, {"zone": "ice"}],
	["AVALANCHE ALLEY", "snow", 8, ["ice", "chasm"], [250, 300], 50, 70, {"zone": "ice", "weather": "blizzard", "music": "music_blizzard"}],
	["POLAR EXPRESS", "snow", 8, ["ice", "chasm"], [250, 300], 50, 100, {"zone": "ice", "weather": "blizzard", "music": "music_blizzard"}],
	["HOT FOOT", "volcano", 7, ["lava", "chasm"], [280, 340], 50, 60, {}],
	["MAGMA MILE", "volcano@night", 8, ["lava"], [290, 350], 60, 110, {}],
	["ASH CLOUD", "volcano", 8, ["lava", "chasm"], [260, 320], 60, 80, {"weather": "ash"}],
	["THE LAST STOP", "volcano", 9, ["lava", "chasm"], [270, 320], 60, 85, {"weather": "ash", "music": "music_finale"}],
	["ONE SMALL HOP", "moon", 5, ["chasm"], [480, 620], 40, 40, {}],
	["CRATER HOPPER", "moon", 6, ["chasm"], [520, 680], 50, 40, {}],
	["DARK SIDE", "moon", 7, ["chasm"], [560, 740], 60, 40, {}],
	["EARTHRISE", "moon", 8, ["chasm"], [600, 800], 70, 40, {}],
	["ANOMALOUS RIDE", "border", 8, ["chasm"], [260, 320], 50, 40, {}],
]
const CHECKPOINT_EVERY := 3  ## jumps between checkpoints
const FEATURES := ["FREIGHT TRAINS / FALLING ROAD", "SWING BRIDGES / FALLS",
	"ROCKFALL / CABLE CARS", "THIN ICE / AVALANCHE", "VENTS / MAGMA TIDE",
	"ORBITAL SLINGSHOT", "INVERSION GATES"]
const COMET_HEIGHT := 132.0

static var _cache: Array = []


static func count() -> int:
	return RECIPES.size()+Jobs.IDS.size()


static func next_level(index: int) -> int:
	for i in REGIONS.size():
		var row: int = REGIONS[i].find(index)
		if row < 0: continue
		if row+1 < REGIONS[i].size(): return REGIONS[i][row+1]
		if i+1 < REGIONS.size(): return REGIONS[i+1][0]
	return -1


static func get_level(i: int) -> Dictionary:
	if _cache.is_empty():
		for k in RECIPES.size():
			_cache.append(_build(k, RECIPES[k]))
		_cache.append_array(Jobs.build())
	return _cache[clampi(i, 0, count() - 1)]


static func code(i: int) -> String:
	if i >= RECIPES.size(): return "J-%d"%(i-RECIPES.size()+1)
	return "%d-%d" % [i / 4 + 1, i % 4 + 1]


## Turns a recipe into segments: an opening straight, then for each jump a varied run
## (hills, climbs/descents, mud/ice), a flat run-up, the
## ramp and gap, and a landing strip; checkpoints every few jumps; a finish straight.
static func _build(index: int, r: Array) -> Dictionary:
	var title: String = r[0]
	var biome: String = r[1]
	var jumps: int = r[2]
	var kinds: Array = r[3]
	var gap_range: Array = r[4]
	var dy_range: float = r[5]
	var opts: Dictionary = r[7]
	var zone: String = opts.get("zone", "")
	var difficulty := clampf(index / 23.0, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(title)
	var segs: Array = [_f(530 if index == 0 else 330)]
	var height := 0.0
	for j in jumps:
		# Ridge, valley, staircase and rolling pass. Every stage has a rhythm.
		var shape: Array = [[-1,-1,1,1], [1,1,-1,-1], [-1,1,-1,1], [1,-1,-1,1]][index % 4]
		var direction: float = shape[j % 4]
		if absf(height) > 320:
			direction = -signf(height)
		var dy := direction * rng.randf_range(90, 148 + 70 * difficulty)
		if index == 0 and j == 0:
			dy = -60
		var run := maxf(420, absf(dy) * (3.6 if dy < 0 else 3.15))
		segs.append(_s(run, dy))
		height += dy
		if zone != "" and (j + index) % 2 == 0:
			segs.append({"t": zone, "len": 210})
		elif j > 0 and j % 3 == 1:
			segs.append(_h(390, rng.randf_range(22, 38), 1))
		segs.append(_f(180))
		segs.append(_fuel())
		segs.append(_f(285 if dy > 0 else 370))
		var gap_len := rng.randf_range(gap_range[0], gap_range[1])
		var kind: String = kinds[rng.randi() % kinds.size()]
		var drop := j % 3 == 1
		var land_dy := rng.randf_range(70, 100 + dy_range) if drop else rng.randf_range(-minf(dy_range, 32), 26)
		height += land_dy
		var rise := rng.randf_range(50, 64) if not drop else 62.0
		segs.append_array(_j(170, rise, gap_len + (55 if drop else 0), kind, land_dy))
		if j == 2 and index % 4 == 2 and index < 20:
			segs.append_array([_f(320), _fuel(), _f(110)])
			segs.append_array(_j(145, 49, gap_len * 0.72, kind))
		if drop or (j + index) % 3 == 2:
			var fall := rng.randf_range(84, 154)
			height += fall
			segs.append({"t": "landing", "len": 480, "dy": fall})
			segs.append(_f(250))
		else:
			segs.append(_f(540 if index < 20 else 780))
		if j % 4 == 0 and j < jumps - 1:
			segs.append_array([_f(140), {"t":"express","len":2090}, _f(220)])
		if (j + 1) % CHECKPOINT_EVERY == 0 and j < jumps - 1:
			segs.append({"t": "checkpoint"})
			segs.append(_f(220))
	segs.append_array(finale())
	return {"title": title, "biome": biome, "fuel": roundf(float(r[6]) * 1.35 + 20),
		"segments": segs, "tags": [FEATURES[index / 4]],
		"weather": opts.get("weather", ""), "music": opts.get("music", "")}


static func finale() -> Array:
	# A real lip with a continuous lower road, so a missed comet still finishes.
	return [_f(90), _fuel(), _f(270), {"t":"kicker", "len":190, "rise":76, "comet":true},
		_f(146), _end()]


static func _f(length: float) -> Dictionary:
	return {"t": "flat", "len": length}


static func _h(length: float, amp: float, waves := 1) -> Dictionary:
	return {"t": "hill", "len": length, "amp": amp, "waves": waves}


static func _s(length: float, dy: float) -> Dictionary:
	return {"t": "slope", "len": length, "dy": dy}


static func _j(ramp_len: float, rise: float, gap_len: float, kind: String, dy := 0.0) -> Array:
	return [{"t": "ramp", "len": ramp_len, "rise": rise},
		{"t": "gap", "len": gap_len + GAP_EXTRA, "kind": kind, "dy": dy}]


static func _fuel() -> Dictionary:
	return {"t": "fuel"}


static func _end() -> Dictionary:
	return {"t": "finish", "len": 300}
