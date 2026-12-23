extends Node
## Progress + settings, saved to user://save.cfg.

const PATH := "user://save.cfg"
## Global game pace. Slows physics, timers and effects together (1.0 = full speed).
const PACE := 0.93
const VOL_STEPS := [0.0, 0.25, 0.5, 0.75, 1.0]

var current_level := 0
var stars := {}  # level index -> 0..3
var best := {}  # level index -> score
var best_time := {}  # level index -> fastest finish time (seconds)
var grades := {}  # level index -> best grade ("SS".."FF")
var music_vol := 1.0
var sfx_vol := 1.0
var music_on := true
var sfx_on := true
var gore_on := true
var seen_intro := false
var seen_unlocks := -1
## How much of the world the camera shows: 1.0 = the original framing, 0.5 = twice as wide.
const VIEW_ZOOMS := [1.0, 0.8, 0.67, 0.5, 0.4]
var view_zoom := 1.0
var kit := Fleet.DEFAULT.duplicate()
var damage := 0


func rank_points() -> int:
	return total_stars()


func crew(id: int) -> bool:
	return id == kit[6] or id == kit[7]


func has_new_unlocks() -> bool:
	return Fleet.unlocked(rank_points()) > seen_unlocks


func mark_garage_seen() -> void:
	var cur := Fleet.unlocked(rank_points())
	if cur != seen_unlocks:
		seen_unlocks = cur
		save()


## Last checkpoint reached this session: {level, x, fuel, clock, landings, cleared}.
var checkpoint := {}


func _ready() -> void:
	Engine.time_scale = PACE
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		stars = cfg.get_value("progress", "stars", {})
		best = cfg.get_value("progress", "best", {})
		best_time = cfg.get_value("progress", "best_time", {})
		grades = cfg.get_value("progress", "grades", {})
		music_vol = _parse_vol(cfg.get_value("settings", "music_vol", cfg.get_value("settings", "music", 1.0)))
		sfx_vol = _parse_vol(cfg.get_value("settings", "sfx_vol", cfg.get_value("settings", "sfx", 1.0)))
		music_on = music_vol > 0.0
		sfx_on = sfx_vol > 0.0
		gore_on = cfg.get_value("settings", "gore", true)
		view_zoom = cfg.get_value("settings", "view_zoom", view_zoom)
		seen_unlocks = int(cfg.get_value("garage", "seen_unlocks", Fleet.unlocked(rank_points())))
		var parts = cfg.get_value("garage", "kit", [])
		if parts is Array and parts.size() == kit.size():
			for i in kit.size():
				var id := int(parts[i])
				if id >= 0 and id < Fleet.PARTS[i].size() and Fleet.PARTS[i][id][1] <= rank_points():
					kit[i] = id
			if kit[6] == kit[7]:
				kit[7] = 1 if kit[6] == 0 else 0
	if seen_unlocks < 0:
		seen_unlocks = Fleet.unlocked(rank_points())
	apply_audio()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "stars", stars)
	cfg.set_value("progress", "best", best)
	cfg.set_value("progress", "best_time", best_time)
	cfg.set_value("progress", "grades", grades)
	cfg.set_value("settings", "music", music_on)
	cfg.set_value("settings", "sfx", sfx_on)
	cfg.set_value("settings", "music_vol", music_vol)
	cfg.set_value("settings", "sfx_vol", sfx_vol)
	cfg.set_value("settings", "gore", gore_on)
	cfg.set_value("settings", "view_zoom", view_zoom)
	cfg.set_value("garage", "kit", kit)
	cfg.set_value("garage", "seen_unlocks", seen_unlocks)
	cfg.save(PATH)


func step_music() -> float:
	music_vol = _next_vol(music_vol)
	music_on = music_vol > 0.0
	apply_audio()
	save()
	return music_vol


func step_sfx() -> float:
	sfx_vol = _next_vol(sfx_vol)
	sfx_on = sfx_vol > 0.0
	apply_audio()
	save()
	return sfx_vol


static func vol_label(v: float) -> String:
	return "OFF" if v <= 0.001 else "%d%%" % roundi(v * 100.0)


func _next_vol(v: float) -> float:
	var idx := 0
	for k in VOL_STEPS.size():
		if absf(VOL_STEPS[k] - v) < absf(VOL_STEPS[idx] - v):
			idx = k
	# Step down from 100% -> 75% -> 50% -> 25% -> OFF -> 100%.
	return VOL_STEPS[posmod(idx - 1, VOL_STEPS.size())]


static func _parse_vol(raw) -> float:
	if raw is bool:
		return 1.0 if raw else 0.0
	return clampf(float(raw), 0.0, 1.0)


## Steps to the next wider (dir < 0) or closer (dir > 0) framing; returns the new one.
func step_zoom(dir: int) -> float:
	var i := 0
	for k in VIEW_ZOOMS.size():  # nearest preset to the current value
		if absf(VIEW_ZOOMS[k] - view_zoom) < absf(VIEW_ZOOMS[i] - view_zoom):
			i = k
	view_zoom = VIEW_ZOOMS[clampi(i - dir, 0, VIEW_ZOOMS.size() - 1)]
	save()
	return view_zoom


func apply_audio() -> void:
	Audio.set_volumes(music_vol, sfx_vol)


func record(level: int, score: int, star_count: int, grade := "", run_time := INF) -> void:
	stars[level] = maxi(stars.get(level, 0), star_count)
	if grade != "" and Grading.rank(grade) > Grading.rank(grades.get(level, "FF")):
		grades[level] = grade
	best[level] = maxi(best.get(level, 0), score)
	if run_time < INF and run_time > 0.0:
		best_time[level] = minf(float(best_time.get(level, INF)), run_time)
	save()


func total_stars() -> int:
	var n := 0
	for k in stars:
		n += stars[k]
	return n
