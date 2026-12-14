extends Control
## The LiDAR's own window (Adrian, 14 Dec 2026: "make separate windows for the SAR and the LiDAR"): the world as the
## sensor has it (lidar.gd: the ground's shape, the trees as points, the buildings, the people), drawn from the
## camera's eye at the same time as the camera's picture, so both are seen at once. The same world as the camera's
## (cockpit.gd's SubViewport: its world_3d shared, nothing loaded twice), another eye: its own SubViewport and camera,
## which draws the LiDAR's layer (lidar.gd LAYER: its ground, trees, buildings, the strip's outline) and what both
## see (the glider, the target, the thermals), under the LiDAR's sky (calm or vivid), no fog. Drawn only while it is
## shown and the LiDAR is on; at the window's pixels (fewer when the camera's view is drawn at fewer); and only every
## EVERY-th frame (Adrian, 14 Dec 2026: "make the LiDAR draw every second frame"): the land drawn twice in a frame was
## too much for a laptop's graphics; between, its last picture stays (its marks with it). Its eye is
## the camera's: dragged, it looks round (both turn); a double click, ahead again; the wheel, zoom.

const Cockpit := preload("res://scripts/cockpit.gd")
const Lidar := preload("res://scripts/lidar.gd")

var cockpit: Cockpit
var sub: SubViewport
var camera: Camera3D
var env: Environment
var ui := 1.0
var _view: TextureRect
var _overlay: Control
var _calm := -1                         # (the sky it was given: 1 calm, 0 vivid)
var _looking := false
var draws := 0                          # (the pictures drawn: for the trials)
var _drawn_at := -1000                  # (the frame its last picture was drawn at)

const EVERY := 2                        # frames: a picture every so many


func setup(a_cockpit: Cockpit, a_ui: float) -> void:
	cockpit = a_cockpit
	ui = a_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not cockpit.ready_to_show:
		return
	sub = SubViewport.new()
	sub.world_3d = cockpit.sub.find_world_3d()   # (the camera's own world: own_world_3d)
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sub)
	camera = Camera3D.new()
	camera.cull_mask = Lidar.LAYER | Cockpit.SEEN
	env = Environment.new()
	camera.environment = env
	sub.add_child(camera)
	_view = TextureRect.new()
	_view.texture = sub.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_marks)
	add_child(_overlay)


func live() -> bool:                    # drawn now
	return sub != null and cockpit.lidar_on and is_visible_in_tree()


## Each frame (main.gd, after the cockpit's refresh): its eye where the camera's is, at its window's size.
func follow() -> void:
	if sub == null:
		return
	var on := live()
	if not on:
		sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_drawn_at = -1000               # (shown again: drawn at once)
		return
	var c := cockpit.lidar.calm
	if int(c) != _calm:
		_calm = int(c)
		cockpit.lidar_environment(env)
	var now := Engine.get_process_frames()
	if now - _drawn_at < EVERY:         # (between: its last picture stays)
		return
	_drawn_at = now
	draws += 1
	sub.render_target_update_mode = SubViewport.UPDATE_ONCE
	var share: float = Cockpit.QUALITY[cockpit.quality][1]
	var px := Vector2i((size * ui * share).round()).max(Vector2i(2, 2))
	if px != sub.size:
		sub.size = px
		cockpit.lidar.set_resolution(px.y)
	sub.msaa_3d = cockpit.sub.msaa_3d
	camera.global_transform = cockpit.camera.global_transform
	camera.fov = cockpit.camera.fov
	camera.near = cockpit.camera.near
	camera.far = cockpit.camera.far
	_overlay.queue_redraw()


func _draw_marks() -> void:
	if live():
		cockpit.draw_sensor(_overlay, camera)


func _gui_input(e: InputEvent) -> void:  # as the camera's view: the eye they share turned, ahead again, zoomed
	if not live():
		return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed:
				cockpit.zoom_by(1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed:
				_looking = false
				mouse_default_cursor_shape = Control.CURSOR_ARROW
			elif e.double_click:
				_looking = false
				cockpit._look_back = true
				cockpit.set_locked(false)
			else:
				_looking = true
				cockpit._look_back = false
				if cockpit.locked:
					cockpit.set_locked(false)
				mouse_default_cursor_shape = Control.CURSOR_DRAG
		accept_event()
	elif e is InputEventMouseMotion and _looking:
		var theirs := maxf(cockpit.size.y - Cockpit.TITLE, 1.0)   # (the place under the pointer kept under it)
		cockpit.look_by(e.relative * theirs / maxf(size.y, 1.0))
		accept_event()


func _exit_tree() -> void:              # (the shared world let go before the camera's viewport goes)
	if sub != null:
		sub.world_3d = null
		camera.environment = null
