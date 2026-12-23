class_name Incident
extends Node2D
## A short, bounded, local replay. Record transforms at ghost cadence, never
## GPU readbacks during driving. Only the printed souvenir uses a screenshot.
var level: Node
var frames: Array = []
var photo: ImageTexture
var playing := false
var _elapsed := 0.0
var _impact := -1
var _subjects: Array[Node] = []
var _copies: Array[Node2D] = []
var _camera: Camera2D
var _overlay: CanvasLayer
var _bar: ColorRect
var _inverted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 20
	_camera = Camera2D.new()
	_camera.enabled = false
	add_child(_camera)
	_overlay = CanvasLayer.new()
	_overlay.layer = 22
	add_child(_overlay)
	_overlay.hide()
	var label := Label.new()
	label.text = "REPLAY   0.5x       V BACK     R RETRY"
	label.label_settings = PixelFont.settings(8, Color.WHITE, 2)
	label.position = Vector2(9, 9)
	_overlay.add_child(label)
	_bar = ColorRect.new()
	_bar.position = Vector2(0, 265)
	_bar.size.y = 5
	_bar.color = Color("#ff485b")
	_overlay.add_child(_bar)
	_scan()
	hide()


func _scan() -> void:
	_subjects.clear()
	_subjects.append_array(level.bus.find_children("*", "Sprite2D", true, false))
	_subjects.append_array(level.bus.find_children("*", "Polygon2D", true, false))
	_subjects.append(level.bus.trim)
	if level._job and level._job.trailer:
		_subjects.append(level._job.trailer.body)
		_subjects.append_array(level._job.trailer.wheel.find_children("*", "Sprite2D", true, false))


func impact() -> void:
	_impact = frames.size()
	_scan()
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.21).timeout
	if not is_inside_tree() or level._end_panel:
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var img := get_viewport().get_texture().get_image()
	if img and not img.is_empty():
		img.resize(480, 270, Image.INTERPOLATE_BILINEAR)
		photo = ImageTexture.create_from_image(img)


func _physics_process(dt: float) -> void:
	if get_tree().paused or playing or level._end_panel or level.state in [level.State.INTRO, level.State.WON]:
		return
	_elapsed += dt
	if _elapsed < 1.0 / Ghost.RATE:
		return
	_elapsed -= 1.0 / Ghost.RATE
	var poses := {}
	for n in _subjects:
		if is_instance_valid(n) and n.is_visible_in_tree():
			poses[n] = [n.global_transform, n.frame if n is Sprite2D else 0]
	var cam: Camera2D = level.world.camera
	frames.append([cam.global_position, cam.zoom, poses])
	if _impact < 0 and frames.size() > 2 * Ghost.RATE:
		frames.pop_front()


func play() -> void:
	if frames.is_empty() or playing:
		return
	playing = true
	get_tree().paused = true
	level._end_panel._menu.active = false
	level._hud.layer.hide()
	level.bus.hide()
	level.world.shadow.hide()
	if level._job and level._job.trailer:
		level._job.trailer.hide()
	if level.events and level.events.inversion:
		_inverted = level.events.inversion.visible
		level.events.inversion.hide()
	_camera.enabled = true
	_camera.make_current()
	_overlay.show()
	show()
	_elapsed = 0.0
	_render(0)


func _render(i: int) -> void:
	var frame: Array = frames[i]
	_camera.global_position = frame[0]
	_camera.zoom = frame[1]
	_camera.force_update_scroll()
	_bar.size.x = 480.0 * (i + 1) / frames.size()
	var poses: Dictionary = frame[2]
	for copy in _copies:
		copy.visible = poses.has(copy.get_meta("source"))
	for src in poses:
		if not is_instance_valid(src):
			continue
		if not src.has_meta("proxy"):
			var proxy := _make_copy(src)
			proxy.set_meta("source", src)
			add_child(proxy)
			src.set_meta("proxy", proxy)
			_copies.append(proxy)
		var sprite: Node2D = src.get_meta("proxy")
		sprite.global_transform = poses[src][0]
		if sprite is Sprite2D:
			sprite.frame = poses[src][1]


func _make_copy(src: Node2D) -> Node2D:
	# Reuse the trailer's drawing code without adding a live physics body.
	if src is RigidBody2D:
		var art := Node2D.new()
		art.draw.connect(level._job.trailer._draw_trailer.bind(art))
		return art
	if src is CoachTrim:
		var trim := CoachTrim.new()
		trim.kit = src.kit
		trim.wear = src.wear
		return trim
	return src.duplicate(0) as Node2D


func _process(dt: float) -> void:
	if not playing or Help.is_open():
		return
	_elapsed += dt
	var i := int(_elapsed * Ghost.RATE * 0.5)
	if i >= frames.size():
		stop()
	else:
		_render(i)


func _input(e: InputEvent) -> void:
	if not playing or Help.is_open():
		return
	if e.is_action_pressed("reset"):
		stop()
		level._on_menu_choice("retry")
	elif (
		e.is_action_pressed("pause")
		or e.is_action_pressed("ui_accept")
		or (e is InputEventKey and e.pressed and e.physical_keycode == KEY_V)
	):
		stop()
	else:
		return
	get_viewport().set_input_as_handled()


func stop() -> void:
	playing = false
	_camera.enabled = false
	level.world.camera.make_current()
	if _inverted:
		level.events.inversion.show()
	level._end_panel._menu.active = true
	level._hud.layer.show()
	level.world.shadow.show()
	level.bus.show()
	if level._job and level._job.trailer:
		level._job.trailer.show()
	_overlay.hide()
	hide()
	get_tree().paused = false
