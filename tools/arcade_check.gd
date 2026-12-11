extends SceneTree
## Check the player-facing order independently of the bot's numeric save IDs.


func _initialize() -> void:
	var seen := {}
	var index := 0
	var jobs := 0
	var sections := 0
	while index != -1:
		if index < 0 or index >= Levels.count() or seen.has(index):
			push_error("Invalid Arcade route or cycle at %d" % index)
			quit(1)
			return
		seen[index] = true
		var route := Levels.get_level(index)
		var segments: Array = route.segments
		var express := segments.filter(func(s): return s.t == "express")
		var job := route.has("job")
		if job:
			jobs += 1
		sections += express.size()
		if job != express.is_empty() or segments.slice(-6) != Levels.finale():
			push_error("Unexpected camera sections or finish on %s" % route.title)
			quit(1)
			return
		index = Levels.next_level(index)
	if seen.size() != Levels.count() or jobs != Jobs.IDS.size():
		push_error("Arcade skipped one or more routes")
		quit(1)
		return
	print("Arcade order OK. %d routes, %d jobs, %d Express sections." % [seen.size(), jobs, sections])
	quit()
