extends RefCounted
## A trial of one view at a time (Adrian, 15 Dec 2026: "so that only one rendering appears on the screen at once"):
## the drone's camera filling the screen, the desk (the map) hidden and not drawn; L: the Mother's camera to her SAR
## picture and back; M: the map filling the screen, the camera not drawn (its eye still laid on the map); M again: the
## camera; a quadcopter out: L its LiDAR, in the same view (one picture: its camera shows the LiDAR's world, under
## the LiDAR's sky), Shift+L vivid, L back; the Mother flown again: no LiDAR. Pictures of each with --out.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--harta <folder>] [--out <folder>]

var bad := 0
var game: Node
var c: Control
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key, shift := false) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.shift_pressed = shift
		e.pressed = pressed
		game.get_viewport().push_input(e)


func click_drone(key_name: String) -> bool:   # a click on a drone's button along the top
	var bar: Control = game.drone_bar
	for k: Dictionary in bar.keys:
		if k.key == key_name:
			var at: Vector2 = bar.global_position + (k.rect as Rect2).get_center()
			for pressed: bool in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = pressed
				e.position = at
				e.global_position = at
				game.get_viewport().push_input(e)
			return true
	return false


func shot(name: String) -> void:
	if out != "":
		game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	steps = [camera_screen, sar, back_to_camera, map_screen, camera_again, launch_by_bar, quad_lidar, vivid, lidar_off,
			mother_again, quad_again]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	var g: Object = game.plane
	if frames == 3:
		c = game.cockpit
		print("one view at a time")
		game.set_one_view(true)
		g.x = -2500.0
		g.y = 5200.0
		g.hdg = deg_to_rad(90.0)
		g.state = 1
		g.v = 30.0
	if frames < 60:                     # (the Mother flown east at 4000 m over the ground: her radar scanning)
		g.x += 110.0 * sin(g.hdg)
		g.y += 110.0 * cos(g.hdg)
		g.z = game.scene.ground_at(g.x, g.y) + 4000.0
		g.v = 30.0
		g.vz = 0.0
		game.refresh()
		return true
	game.refresh()
	if wait > 0:
		wait -= 1
		return true
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	wait = 6
	return true


func camera_screen() -> void:
	var whole: Rect2 = game.get_viewport_rect()
	var bar: Control = game.drone_bar
	says("the drones' buttons along the top: the Mother's flown, QUAD-1 to launch, the others dim", bar.visible
			and bar.position.y == 0.0 and bar.size.x == whole.size.x and bar.keys.size() >= 5 and bar.keys[0].key == "mother"
			and not (bar.keys[0].act as Callable).is_valid() and bar.keys[1].key == "quad1"
			and (bar.keys[1].act as Callable).is_valid(), "%d buttons" % bar.keys.size())
	var under := Rect2(0.0, bar.HEIGHT, whole.size.x, whole.size.y - bar.HEIGHT)
	says("the Mother's camera filling the screen under them, for good", c.visible and c.full and c.fixed
			and Rect2(c.position, c.size).is_equal_approx(under), "%s in %s" % [Rect2(c.position, c.size), under])
	says("the desk and the map hidden: not drawn", not game.desk.visible and not game.desk.is_visible_in_tree()
			and not game.rts_map.is_visible_in_tree())
	says("its picture drawn", c.sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	steps.push_front(func() -> void: shot("screens_0_camera"))


func sar() -> void:
	key(KEY_L)
	steps.push_front(func() -> void:
		var c_ := c
		says("L: her SAR picture, in the same view", c_.radar_wanted and c_.radar_view,
				"wanted %s, view %s, radar %s" % [c_.radar_wanted, c_.radar_view, c_.radar != null])
		says("no sky, no sun, no haze: the background the unscanned ground's own colour (it is not seen)",
				c_.camera.environment == c_._radar_env and c_._radar_env.background_mode == Environment.BG_COLOR
				and not c_._radar_env.fog_enabled)
		shot("screens_1_sar"))


func back_to_camera() -> void:
	key(KEY_L)
	steps.push_front(func() -> void:
		says("L again: her camera in real light, under the sky", not c.radar_wanted and not c.radar_view
				and c.camera.environment == null))


func map_screen() -> void:
	key(KEY_M)
	says("M: the map filling the screen, under the drones' buttons", game.map_screen and game.desk.visible
			and game.rts_map.is_visible_in_tree() and game.map_win.maxed and game.drone_bar.visible
			and game.desk.position.y == game.drone_bar.HEIGHT)
	says("the camera hidden, not drawn", not c.visible and c.sub.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	var map: Control = game.map_win
	var on_it := func(win: Control) -> bool:
		return win.visible and Rect2(map.position, map.size).encloses(Rect2(win.position, win.size)) \
				and win.get_index() > map.get_index()
	says("the map alone, fixed, no bars (the drones' bar is over it); on it only the SAR's strip; no fleet, alerts, \
timeline, flight", on_it.call(game.sar_win) and map.fixed and game.desk.bare
			and is_equal_approx(game.desk.work_area().end.y, game.desk.size.y) and not game.fleet_win.visible
			and not game.alerts_win.visible and not game.timeline_win.visible and not game.flight_win.visible)
	var ai: Node = game.rts_map.ai
	if ai != null:
		var keys: Array = ai._ground_keys
		says("the layers' panel on its left: SAR or the final render, the AI's products", ai._panel.visible
				and ai._panel.position.x < 50.0 and keys.size() == 2 and ai.products.size() == 5)
		(keys[1] as Button).pressed.emit()
		says("FINAL RENDER: the map from before", not game.rts_map.radar_on() and (keys[1] as Button).button_pressed)
		(keys[0] as Button).pressed.emit()
		says("SAR: the Mother's radar", game.rts_map.radar_on() and (keys[0] as Button).button_pressed)
		ai._refresh_panel()
		var box: CheckBox = ai._strip_box
		box.button_pressed = false
		says("SAR STRIP off in the layers: the strip put away", box.visible and not game.sar_win.visible)
		box.button_pressed = true
		says("and on again", game.sar_win.visible)
	steps.push_front(func() -> void:
		game.show_seen()
		says("no camera's view laid on the map (only the SAR strip, Adrian 18 Dec)", game.rts_map.seen.is_empty())
		if out != "":                   # (the picture: the map from before, not the radar's, mostly dark yet)
			key(KEY_H)
			steps.push_front(func() -> void:
				shot("screens_2_map")
				key(KEY_H)))


func camera_again() -> void:
	key(KEY_M)
	says("M again: the camera, the map hidden", not game.map_screen and c.visible and not game.desk.visible
			and c.sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS)


func launch_by_bar() -> void:
	says("QUAD-1's button: LAUNCH", click_drone("quad1"))
	steps.push_front(func() -> void:
		says("launched and flown, its camera on the screen", game.quad_out and game.glider == game.quad and c.visible))


func quad_lidar() -> void:
	game._set_mouse_flight(false)
	var q: Object = game.quad
	q.falling = false
	q.spinning = 0.0
	q.state = 1
	q.x = 6300.0
	q.y = 1200.0
	q.z = game.scene.ground_at(q.x, q.y) + 250.0
	q.hdg = deg_to_rad(300.0)
	q.v = 0.0
	q.vz = 0.0
	c.look_yaw = 0.0
	c.look_pitch = deg_to_rad(-28.0)
	key(KEY_L)
	var lidar_layers: int = c.LIDAR_LAYERS
	says("the quadcopter flown, L: its LiDAR in its own camera's view", game.glider == game.quad and c.lidar_on
			and c.lidar.calm and c.camera.cull_mask == lidar_layers and c.camera.environment != null
			and not c.camera.environment.fog_enabled)
	says("the camera's picture the LiDAR's alone (its world's layer, not the painted land's)",
			c.camera.cull_mask & 1 == 0 and c._ground_l.all(func(m: MeshInstance3D) -> bool: return m.visible))
	steps.push_front(func() -> void: shot("screens_3_lidar"))
	wait = 20


func vivid() -> void:
	key(KEY_L, true)
	says("Shift+L: vivid", c.lidar_on and not c.lidar.calm
			and c.camera.environment.background_mode == Environment.BG_COLOR)


func lidar_off() -> void:
	key(KEY_L)
	says("L: its camera again, the painted land", not c.lidar_on and c.camera.environment == null
			and c.camera.cull_mask == c.CAMERA_LAYERS)
	key(KEY_L)                          # (on again: the Mother flown next turns it off)


var left_at := Vector3.ZERO


func mother_again() -> void:
	var q: Object = game.quad
	left_at = Vector3(q.x, q.y, q.z)
	key(KEY_M)                          # (from the map's screen: the button brings the camera back too)
	steps.push_front(func() -> void:
		click_drone("mother")
		steps.push_front(func() -> void:
			says("the Mother's button: she is flown, her camera on the screen", game.glider == game.plane
					and not game.map_screen and c.visible)
			says("no LiDAR (hers are the camera and the SAR)", not c.lidar_on)
			says("the quadcopter out still, on the map", game.quad_out and game.rts_map.aside == game.quad)
			wait = 60))


func quad_again() -> void:
	var q: Object = game.quad
	says("left to itself, it hovered where it was (a second)", Vector3(q.x, q.y, q.z).distance_to(left_at) < 3.0
			and q.state == 1, "%.1f m" % Vector3(q.x, q.y, q.z).distance_to(left_at))
	click_drone("quad1")
	steps.push_front(func() -> void:
		says("QUAD-1's button: it is flown again, the Mother circling", game.glider == game.quad and game.rts_map.aside == null)
		shot("screens_4_bar"))
