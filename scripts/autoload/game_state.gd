extends Node
## Progress + settings, saved to user://save.cfg.

const PATH := "user://save.cfg"
## Global game pace. Slows physics, timers and effects together (1.0 = full speed).
const PACE := 0.93

var current_level := 0
var stars := {}  # level index -> 0..3
var best := {}  # level index -> score
var grades := {}  # level index -> best grade ("SS".."FF")
var music_on := true
var sfx_on := true
var gore_on := true
var seen_intro := false
## How much of the world the camera shows: 1.0 = the original framing, 0.5 = twice as wide.
const VIEW_ZOOMS := [1.0, 0.8, 0.67, 0.5, 0.4]
var view_zoom := 1.0
var kit := Fleet.DEFAULT.duplicate()
var view_mode := 0
var views := ["AUTO", "CHASE", "CAB", "SIDE"]
var damage := 0


func rank_points() -> int:
	return total_stars()


func crew(id: int) -> bool:
	return id == kit[6] or id == kit[7]

## Last checkpoint reached this session: {level, x, fuel, clock, landings, cleared}.
var checkpoint := {}


func _ready() -> void:
	Engine.time_scale = PACE
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		stars = cfg.get_value("progress", "stars", {})
		best = cfg.get_value("progress", "best", {})
		grades = cfg.get_value("progress", "grades", {})
		music_on = cfg.get_value("settings", "music", true)
		sfx_on = cfg.get_value("settings", "sfx", true)
		gore_on = cfg.get_value("settings", "gore", true)
		view_zoom = cfg.get_value("settings", "view_zoom", view_zoom)
		view_mode = clampi(cfg.get_value("settings","view_mode",0),0,3)
		var parts = cfg.get_value("garage","kit",[])
		if parts is Array and parts.size() == kit.size():
			for i in kit.size():
				var id := int(parts[i])
				if id >= 0 and id < Fleet.PARTS[i].size() and Fleet.PARTS[i][id][1] <= rank_points():
					kit[i] = id
			if kit[6] == kit[7]:
				kit[7] = 1 if kit[6] == 0 else 0
	apply_audio()


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "stars", stars)
	cfg.set_value("progress", "best", best)
	cfg.set_value("progress", "grades", grades)
	cfg.set_value("settings", "music", music_on)
	cfg.set_value("settings", "sfx", sfx_on)
	cfg.set_value("settings", "gore", gore_on)
	cfg.set_value("settings", "view_zoom", view_zoom)
	cfg.set_value("settings","view_mode",view_mode)
	cfg.set_value("garage","kit",kit)
	cfg.save(PATH)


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
	Audio.set_volumes(1.0 if music_on else 0.0, 1.0 if sfx_on else 0.0)


func record(level: int, score: int, star_count: int, grade := "") -> void:
	stars[level] = maxi(stars.get(level, 0), star_count)
	if grade != "" and Grading.rank(grade) > Grading.rank(grades.get(level, "FF")):
		grades[level] = grade
	best[level] = maxi(best.get(level, 0), score)
	save()


func total_stars() -> int:
	var n := 0
	for k in stars:
		n += stars[k]
	return n
