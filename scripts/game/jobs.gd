class_name Jobs
## Stable IDs 25..31 in the Arcade save. The route order lives in Levels.
const IDS := ["depot","water","canyon","river","temple","mudslide","home"]

static func build() -> Array:
	var jobs := _all()
	var rows := []
	for id in IDS:
		var job: Dictionary = jobs[id]
		job.job = id
		job.fuel = roundf(job.fuel * 1.35 + 20)
		for seg in job.segments:
			if seg.t == "slope":
				seg.dy *= 1.35
				seg.len *= 1.15
		job.segments.append_array(Levels.finale())
		rows.append(job)
	return rows


static func _all() -> Dictionary:
	return {
		"depot": {
			"title": "FIRST SHIFT", "biome": "city@dawn", "fuel": 65.0, "riders": 1,
			"tags": ["2 STOPS", "SPACE TO HOLD"],
			"segments": [_f(500), _stop(240, 0, 1, 0, "DEPOT"), _f(460), _ramp(150, 50), _gap(250, "chasm"),
				_f(460), _slope(320, -40), _f(120), _stop(260, -34, 2, 0, "HILL ST"), _slope(220, -16), _f(400),
				_ramp(150, 50), _gap(270, "water", 10), _f(520)],
		},
		"water": {
			"title": "WATER RUN", "biome": "desert@noon", "fuel": 72.0, "riders": 2, "trailer": "water",
			"tags": ["TOW: WATER TANK"],
			"segments": [_f(600), _hill(420, 12), _f(380), _ramp(160, 52), _gap(280, "chasm"), _f(520),
				_kicker(), _f(400), _fuel(), _f(300), _ramp(160, 55), _gap(300, "water", 30),
				_landing(380, 90), _f(320), {"t": "checkpoint"}, _f(360), _slope(340, -50), _f(380),
				_ramp(160, 55), _gap(290, "chasm"), _f(560)],
		},
		"canyon": {
			"title": "CANYON STOPS", "biome": "desert@dawn", "fuel": 65.0, "riders": 3,
			"tags": ["3 HILL STOPS"],
			"segments": [_f(600), _slope(300, 60), _stop(260, 70, 0, 1, "MESA VIEW"), _slope(200, 20), _f(380),
				_ramp(150, 50), _gap(290, "chasm"), _f(420), _slope(300, -60), _stop(240, -64, 2, 0, "CLIFF TOP"),
				_slope(200, -20), _f(340), _fuel(), _f(260), _ramp(160, 55), _gap(300, "chasm", 40),
				_landing(360, 80), _f(300), _stop(220, 30, 1, 1, "ROCK GARDEN"), _f(400), _ramp(150, 50),
				_gap(280, "water"), _f(520)],
		},
		"river": {
			"title": "RIVER CROSSING", "biome": "jungle", "weather": "rain", "fuel": 72.0, "riders": 3,
			"trailer": "canoe", "requests": [{"who": "KID", "want": "front_flip", "tip": 1500}],
			"tags": ["TOW: CANOE", "BONUS: FRONT FLIP"],
			"segments": [_f(600), _ramp(160, 52), _gap(290, "water"), _f(360), _kicker(24), _f(420),
				_hill(480, 14), _fuel(), _f(320), _ramp(160, 55), _gap(300, "swamp", 30), _landing(360, 90),
				_f(300), {"t": "checkpoint"}, _f(300), _kicker(26), _f(420), _ramp(160, 55),
				_gap(300, "water"), _f(560)],
		},
		"temple": {
			"title": "TEMPLE SHORTCUT", "biome": "jungle@night", "music": "music_temple", "fuel": 65.0, "riders": 4,
			"requests": [{"who": "GRANDMA", "want": "no_flips", "tip": 1200}],
			"tags": ["2 STOPS", "NIGHT", "BONUS: NO FLIPS"],
			"segments": [_f(600), _slope(300, 70), _stop(260, 80, 0, 2, "TEMPLE GATE"), _slope(200, 20), _f(380),
				_ramp(150, 50), _gap(290, "chasm"), _f(420), _kicker(20), _f(380), _fuel(), _f(260),
				_slope(320, -60), _stop(220, -56, 1, 0, "STATUE"), _slope(200, -20), _f(360),
				_ramp(160, 55), _gap(300, "swamp", 30), _landing(360, 90), _f(520)],
		},
		"mudslide": {
			"title": "MUDSLIDE", "biome": "jungle", "weather": "rain", "music": "music_mudslide", "fuel": 72.0, "riders": 4,
			"chase": {"start": -950.0, "speed": 175.0, "accel": 5.0},
			"tags": ["OUTRUN MUDSLIDE"],
			"segments": [_f(500), _slope(400, 60), _f(300), _ramp(150, 50), _gap(270, "chasm"), _f(420),
				{"t": "mud", "len": 200}, _f(300), _ramp(160, 52), _gap(290, "swamp"), _f(360), _fuel(),
				_f(200), _slope(360, 70), _f(260), _ramp(160, 55), _gap(300, "water", 20), _f(380),
				{"t": "mud", "len": 220}, _f(320), _ramp(160, 55), _gap(290, "chasm"), _f(600)],
		},
		"home": {
			"title": "CAKE EXPRESS", "biome": "city@night", "music": "music_city_night", "fuel": 72.0, "riders": 2, "trailer": "cake",
			"tags": ["TOW: CAKE", "1 STOP", "NIGHT"],
			"segments": [_f(600), _ramp(150, 50), _gap(280, "water"), _f(420), _slope(300, -55),
				_stop(240, -50, 2, 0, "HILL ROAD"), _slope(200, -20), _f(360), _fuel(), _f(260),
				_ramp(160, 55), _gap(300, "chasm", 30), _landing(360, 80), _f(340), {"t": "checkpoint"},
				_f(300), _kicker(20), _f(400), _ramp(160, 55), _gap(290, "water"), _f(600)],
		},
	}


static func _f(length: float) -> Dictionary:
	return {"t": "flat", "len": length}


static func _hill(length: float, amp: float) -> Dictionary:
	return {"t": "hill", "len": length, "amp": amp}


static func _slope(length: float, dy: float) -> Dictionary:
	return {"t": "slope", "len": length, "dy": dy}


static func _landing(length: float, dy: float) -> Dictionary:
	return {"t": "landing", "len": length, "dy": dy}


static func _ramp(length: float, rise: float) -> Dictionary:
	return {"t": "ramp", "len": length, "rise": rise}


static func _gap(length: float, kind: String, dy := 0.0) -> Dictionary:
	return {"t": "gap", "len": length, "kind": kind, "dy": dy}


static func _kicker(rise := 20.0) -> Dictionary:
	return {"t": "kicker", "len": 90.0, "rise": rise}


static func _stop(length: float, dy: float, board: int, drop: int, stop_name: String) -> Dictionary:
	return {"t": "stop", "len": length, "dy": dy, "board": board, "drop": drop, "name": stop_name}


static func _fuel() -> Dictionary:
	return {"t": "fuel"}
