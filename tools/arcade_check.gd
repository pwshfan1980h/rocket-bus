extends SceneTree
## Check the player-facing order independently of the bot's numeric save IDs.


func _initialize() -> void:
	# Let the Controls autoload register the gamepad actions first.
	await process_frame
	for action in ["ui_accept", "ui_cancel"]:
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A if action == "ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action, button):
			push_error("Missing gamepad binding for " + action)
			quit(1)
			return
	var seen := {}
	var index := 0
	var jobs := 0
	while index != -1:
		if index < 0 or index >= Levels.count() or seen.has(index):
			push_error("Invalid Arcade route or cycle at %d" % index)
			quit(1)
			return
		seen[index] = true
		var route := Levels.get_level(index)
		var segments: Array = route.segments
		var job := route.has("job")
		if job:
			jobs += 1
		if segments.any(func(s): return s.t == "express") or segments.slice(-6) != Levels.finale():
			push_error("Unexpected segments or finish on %s" % route.title)
			quit(1)
			return
		index = Levels.next_level(index)
	if seen.size() != Levels.count() or jobs != Jobs.IDS.size():
		push_error("Arcade skipped one or more routes")
		quit(1)
		return
	print("Arcade order OK. %d routes, %d jobs." % [seen.size(), jobs])
	quit()
