extends RefCounted
## A trial of the cockpit view's LiDAR view (L) and of the eye looking round in it, handled by keys and a mouse that
## are not there: L on the strip (its data read, the calm style, the ground's shape instead of the land's picture,
## the trees and buildings near drawn, the far ones not, the roads on the ground where they are); the view dragged: the eye turns, the window stays; down as
## far as straight under the glider and no further; a double click: ahead again; in the air, looking down; over a
## forest and over Zarnesti; L again: the vivid style; the sensors (the sweep, a scan, the radio link); the quadcopter
## beside a forest: the trees it would hit drawn as white lines (none on the ground, none for the glider); L again:
## the land's picture back. It prints the lines, then quits (exit code 1 when something is off). With --out <folder>: pictures
## of it on the way (the window filling the map).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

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


func send(e: InputEvent) -> void:
	if e is InputEventMouse:        # (the window takes the screen's pixels: the game's times its scale)
		e.position *= game.ui_scale
		e.global_position = e.position
	game.get_viewport().push_input(e)


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		send(e)


func button(at: Vector2, pressed: bool, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.double_click = double
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = at
	send(e)


func drag(from: Vector2, by: Vector2) -> void:
	button(from, true)
	for k in range(1, 9):
		var e := InputEventMouseMotion.new()
		e.relative = by / 8.0 * game.ui_scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from + by * k / 8.0
		send(e)
	button(from + by, false)


func shot(name: String, frames_on := 3) -> void:   # (a picture, frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
	wait = frames_on


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	c = game.cockpit
	steps = [painted, lidar_on, looked_round, looked_down, ahead, in_the_air, air_down, over_forest, over_village, vivid,
			sensors, hulls, lidar_off]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return false


func view_middle() -> Vector2:          # (the LiDAR's window, in front: dragged, the eye it shares turns)
	var f: Control = game.lidar_feed
	return f.global_position + f.size / 2.0


func painted() -> void:
	print("the LiDAR view and the eye looking round (the cockpit's window filling the map)")
	game._reset(false)
	says("the scene has its LiDAR data (lidar.json)", c.lidar.ready_to_show)
	c.set_full(true)
	steps.push_front(func() -> void:
		var e: Vector3 = c._eye()
		var n: MeshInstance3D = c._near
		var cut: Vector4 = (c._painted[0] as ShaderMaterial).get_shader_parameter("near_cut")
		says("round the eye the ground at 20 m, its square round the eye, the whole surface leaving it out",
				n != null and n.visible and n.material_override is ShaderMaterial
				and Rect2(cut.x, cut.y, cut.z - cut.x, cut.w - cut.y).has_point(Vector2(e.x, e.y))
				and cut.z - cut.x > 7000.0 and cut.w - cut.y > 7000.0,
				"x %.0f..%.0f, y %.0f..%.0f" % [cut.x, cut.z, cut.y, cut.w])
		var under := 0
		for k in 400:                   # (the eye and what stands on the surface over the 20 m ground too)
			var x := -4000.0 + 10.0 * k
			var y := -1400.0 + 3.0 * k
			if c._surface_height(x, y) < game.scene.ground_at(x, y) - 1.5:
				under += 1
		says("the surface's height under the eye over the 20 m ground's", under == 0, "%d of 400 places under" % under))
	var far: ArrayMesh = c._beyond.mesh
	var faces := far.surface_get_array_index_len(0) / 3
	says("the land beyond to the horizon (far.json), seen 300 km off", c._far_mat != null
			and c._beyond.material_override == c._far_mat and c.camera.far >= 300000.0,
			"%d triangles" % faces)
	says("and not too much of it for the laptop", faces > 50000 and faces < 400000, "%d triangles" % faces)
	var omu: float = c._far_height(16100.0, -10490.0)
	var moldoveanu: float = c._far_height(-40070.0, 6760.0)
	says("its heights real: Omu (Bucegi, 2505 m), Moldoveanu (Fagaras, 2544 m)", omu > 2350.0 and omu < 2530.0
			and moldoveanu > 2380.0 and moldoveanu < 2570.0, "%.0f m, %.0f m" % [omu, moldoveanu])
	var v: PackedVector3Array = far.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = far.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var x_lo: float = game.scene.g_x0
	var x_hi: float = x_lo + (c._nx - 1) * c._step
	var y_hi: float = game.scene.g_y1
	var y_lo: float = y_hi - (c._ny - 1) * c._step
	var worst := 0.0
	var on_edge := 0
	for k in v.size():                  # (its corners on the scene's edge at the scene's own heights)
		var p := uv[k]
		if (absf(p.x - x_lo) < 0.01 or absf(p.x - x_hi) < 0.01) and p.y >= y_lo and p.y <= y_hi \
				or (absf(p.y - y_lo) < 0.01 or absf(p.y - y_hi) < 0.01) and p.x >= x_lo and p.x <= x_hi:
			if v[k].y > c._coarse_height(p.x, p.y) - c.SKIRT / 2.0:     # (not the skirt's)
				worst = maxf(worst, absf(v[k].y - c._coarse_height(p.x, p.y)))
				on_edge += 1
	says("meeting the scene's edge at its heights", on_edge > 450 and worst < 0.01, "%d corners, %.3f m at most" % [
			on_edge, worst])
	shot("lidar_0_painted", 6)


func lidar_on() -> void:
	key(KEY_L)
	var f: Control = game.lidar_feed
	says("L: the LiDAR's own window, calm", c.lidar_on and c.lidar.loaded and c.lidar.calm and game.lidar_box.button_pressed
			and game.lidar_win.visible and c.lidar.ground_material.get_shader_parameter("calm") == 1.0)
	steps.push_front(func() -> void:
		says("drawn from the camera's eye, in the same world, under the LiDAR's own sky",
				f.live() and f.sub.find_world_3d() == c.sub.find_world_3d() and f.camera.global_transform == c.camera.global_transform
				and f.env.sky == c._calm_sky and not f.env.fog_enabled
				and f.sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS))
	var lidar_layer: int = c.Lidar.LAYER
	var its_own: Array = c._ground_l.filter(func(m: MeshInstance3D) -> bool:
		return m.material_override == c.lidar.ground_material and m.layers == lidar_layer and m.visible)
	says("its ground: the same surface by its points, on its own layer", c._ground_l.size() == c._ground.size()
			and its_own.size() == c._ground.size())
	says("the camera's picture as it was: the land's picture, the land beyond, the strip, the 20 m ground",
			c._beyond.visible and c._strip.visible and c._near.visible and c.camera.cull_mask & lidar_layer == 0
			and range(c._ground.size()).all(func(k: int) -> bool:
				return c._ground[k].material_override == c._painted[k]))
	says("the strip's outline the LiDAR's alone", c._strip_lines.layers == lidar_layer
			and f.camera.cull_mask & 1 == 0)
	game.lidar_win.set_maxed(true)      # (the pictures: the LiDAR's window over the desk)
	steps.push_front(func() -> void:
		var l: Node3D = c.lidar
		says("the chunks near the strip drawn: their trees and buildings", l.chunks_shown > 0 and l.trees_shown > 0
				and l.houses_shown > 0, "%d chunks, %d trees, %d buildings, %d vertices" % [l.chunks_shown, l.trees_shown,
				l.houses_shown, l.vertices_shown])
		says("far ones not (fewer chunks than the scene's %d)" % (l._cnx * l._cny), l.chunks_shown < l._cnx * l._cny / 10))
	var l: Node3D = c.lidar
	var at: Vector4 = l.ground_material.get_shader_parameter("road_at")
	says("the roads read and laid on the ground's shader", l.road_pieces > 100000 and at.w == 1.0
			and l.ground_material.get_shader_parameter("road_parts") is ImageTexture, "%d pieces" % l.road_pieces)
	var found := [l.road_at(6939.6, 4201.95), l.road_at(5777.85, 2456.42), l.road_at(5611.75, 1827.31),
			l.road_at(5322.05, 1624.37), l.road_at(4962.73, 1545.81), l.road_at(6200.0, 500.0)]
	says("where they are: the main road to Rasnov, the railway, a gravel street, a track, a path; none in a field",
			found == [0, 7, 4 + 8, 5 + 8, 6 + 8, -1], str(found))
	shot("lidar_1_strip", 6)


func looked_round() -> void:
	var at: Vector2 = c.position
	drag(view_middle(), Vector2(-300, 0))
	var want: float = 300.0 * deg_to_rad(c.FOV) / game.lidar_feed.size.y
	says("the LiDAR's view dragged 300 px left: the eye turned right by as much of its view (%.1f degrees)" % rad_to_deg(want),
			absf(c.look_yaw - want) < 0.001, "%.1f degrees" % rad_to_deg(c.look_yaw))
	says("the window stayed where it was", c.position == at)
	drag(view_middle(), Vector2(-2000, 0))
	says("all the way round: the turn kept between -180 and 180 degrees", absf(c.look_yaw) <= PI,
			"%.1f degrees" % rad_to_deg(c.look_yaw))
	c.look_yaw = deg_to_rad(110.0)
	c.look_pitch = deg_to_rad(-12.0)
	steps.push_front(func() -> void:
		says("looking away: the heading is the view's (the glider's %d, the view's %d)" % [
				roundi(fposmod(rad_to_deg(game.glider.hdg), 360.0)), roundi(c.view_heading())],
				absf(wrapf(c.view_heading() - rad_to_deg(game.glider.hdg) - 110.0, -180.0, 180.0)) < 3.0)
		says("the nose not in the view, looking 110 degrees right", c.nose_on_view() == null))
	shot("lidar_2_right", 4)


func looked_down() -> void:
	c.look_yaw = 0.0
	c.look_pitch = 0.0
	drag(view_middle(), Vector2(0, -4000))
	says("dragged far up: the eye looks down, to straight under the glider and no further",
			is_equal_approx(c.look_pitch, deg_to_rad(c.LOOK_DOWN)), "%.1f degrees" % rad_to_deg(c.look_pitch))
	c.look_pitch = deg_to_rad(-35.0)
	shot("lidar_3_down", 4)


func ahead() -> void:
	button(view_middle(), true, true)
	button(view_middle(), false)
	wait = 90
	steps.push_front(func() -> void:
		says("a double click in the view: ahead again", c.look_yaw == 0.0 and c.look_pitch == 0.0,
				"%.2f, %.2f degrees" % [rad_to_deg(c.look_yaw), rad_to_deg(c.look_pitch)])
		says("the nose's mark back in the middle", c.nose_on_view() == c._overlay.size / 2.0))


func in_the_air() -> void:
	game._reset(true)
	var g: Object = game.glider
	print("    in the air: %d m above the ground, %d m above the sea" % [roundi(g.agl()), roundi(g.z)])
	shot("lidar_4_air", 8)


func air_down() -> void:
	var l: Node3D = c.lidar
	print("    drawn: %d chunks, %d trees, %d buildings, %d vertices" % [l.chunks_shown, l.trees_shown, l.houses_shown,
			l.vertices_shown])
	c.look_yaw = deg_to_rad(-40.0)
	c.look_pitch = deg_to_rad(-55.0)
	shot("lidar_5_air_down", 8)


func put(x: float, y: float, agl: float, hdg_deg: float) -> void:   # the glider put somewhere, flying
	var g: Object = game.glider
	game._reset(true)
	g.x = x
	g.y = y
	g.z = game.scene.ground_at(x, y) + agl
	g.hdg = deg_to_rad(hdg_deg)


func over_forest() -> void:             # 300 m over the forest south of the strip, looking ahead and down
	put(6487.0, -300.0, 300.0, 180.0)
	c.look_yaw = 0.0
	c.look_pitch = deg_to_rad(-30.0)
	steps.push_front(func() -> void:
		var l: Node3D = c.lidar
		print("    over the forest: %d chunks, %d trees, %d buildings, %d vertices" % [l.chunks_shown, l.trees_shown,
				l.houses_shown, l.vertices_shown]))
	shot("lidar_6_forest", 8)


func over_village() -> void:            # 250 m over Zarnesti's east end, looking at it
	put(6300.0, 1200.0, 250.0, 300.0)
	c.look_yaw = 0.0
	c.look_pitch = deg_to_rad(-28.0)
	steps.push_front(func() -> void:
		var l: Node3D = c.lidar
		print("    over the village: %d chunks, %d trees, %d buildings, %d vertices" % [l.chunks_shown, l.trees_shown,
				l.houses_shown, l.vertices_shown]))
	shot("lidar_7_village", 8)


func vivid() -> void:
	key(KEY_L)
	var l: Node3D = c.lidar
	var chunk_calm := []
	for ch: Dictionary in l._chunks.values():
		for m: Variant in ch.values():
			if m != null:
				chunk_calm.append(m.material_override.get_shader_parameter("calm"))
	says("L again: the vivid style, every chunk's trees and buildings too", c.lidar_on and not l.calm
			and l.ground_material.get_shader_parameter("calm") == 0.0 and chunk_calm.size() > 0
			and chunk_calm.all(func(v: Variant) -> bool: return v == 0.0)
			and game.lidar_feed.env.background_mode == Environment.BG_COLOR, "%d chunks" % chunk_calm.size())
	shot("lidar_8_village_vivid", 8)


func sensors() -> void:                 # the sweep, a scan asked for, what the drone may hit, the radio link
	var g: Object = game.glider
	game.refresh()
	var at: Vector4 = c.drone
	says("the shaders know where the drone is, and that it flies (its obstacles shown)", g.state == 1 and at.w == 1.0
			and Vector3(at.x, at.y, at.z).distance_to(Vector3(g.x, g.z, -g.y)) < 1.0)
	var pulse: float = c.pulse
	says("vivid: the sweep runs out from it by itself", pulse >= 0.0 and pulse <= c.PULSE_EVERY * c.PULSE_SPEED,
			"%d m out" % roundi(pulse))
	c.set_lidar(true, true)
	game.refresh()
	var calm_pulse: float = c.pulse
	key(KEY_B)
	game.refresh()
	var scan: float = c.pulse
	says("calm: none by itself; B, a scan: one", calm_pulse < 0.0 and scan >= 0.0 and scan < 600.0, "%d m out" % roundi(scan))
	c.set_lidar(true, false)
	says("the radio link clear with no quadcopter out", game.link() == 1.0 and not c._static.visible)
	var q: Object = game.quad                  # (the mother low on the far side of the ridge's top from it)
	var look: Vector3 = game.ridge_top
	var sc: Object = game.scene
	var was := [g.x, g.y, g.z]
	q.x = look.x - 2500.0; q.y = look.y + 600.0; q.z = sc.ground_at(q.x, q.y) + 30.0
	g.x = look.x + 2500.0; g.y = look.y - 600.0; g.z = sc.ground_at(g.x, g.y) + 80.0
	game.quad_out = true
	var cut: float = game.link()
	game.refresh()
	says("the ridge between it and the mother: the link cut, static on the picture", cut < 0.2 and c._static.visible
			and float((c._static.material as ShaderMaterial).get_shader_parameter("amount")) > 0.8, "link %.2f" % cut)
	g.z = look.z + 1500.0                      # (and over the ridge: clear again)
	var over: float = game.link()
	game.quad_out = false
	g.x = was[0]; g.y = was[1]; g.z = was[2]
	game.refresh()
	says("the mother over the ridge: clear again", over > 0.99 and not c._static.visible, "link %.2f" % over)


func hulls() -> void:                   # the quadcopter beside a forest: the trees it would hit, as white lines
	var tr: Object = game.scene.trees
	tr.bytes()                          # (read on another thread as the scene opened: waited for)
	var spot := Vector2(-2500.0, 2672.0)    # (a forest west of the strip's valley)
	var best := -1.0
	var t: PackedFloat32Array
	var tid := -1
	for id in tr.near(spot.x, spot.y, 40.0):    # (its tallest conifer)
		var u: PackedFloat32Array = tr.tree(id)
		if u[2] > best and int(u[4]) == 1:
			best = u[2]
			t = u
			tid = id
	var foot: float = game.scene.surface_at(t[0], t[1])
	game._reset(true)
	key(KEY_D)
	var q: Object = game.quad
	q.falling = false; q.spinning = 0.0; q.braking = false; q.state = 1
	q.x = t[0] - t[3] - 18.0; q.y = t[1]; q.z = foot + 0.6 * t[2]; q.hdg = PI / 2.0
	q.v = 0.0; q.vz = 0.0; q.throttle = 0.0; q.knock = Vector3.ZERO
	game.refresh()
	var l: Node3D = c.lidar
	var ids: PackedByteArray = l._hull_ids.get_data()
	var listed := false
	for k in l.hulls_shown:
		listed = listed or ids[k * 4] + ids[k * 4 + 1] * 256 + ids[k * 4 + 2] * 65536 == tid
	says("the quadcopter 18 m from a tree, at its crown's height: the trees it would hit drawn as lines, that tree among them",
			l.hulls_shown > 5 and l.hulls_shown <= l.HULLS_MOST and l._hulls.visible and listed
			and int(l._hull_material.get_shader_parameter("hull_count")) == l.hulls_shown,
			"%d trees (%d vertices)" % [l.hulls_shown, l._vertices[l._hulls.mesh]])
	c.aim_yaw = q.hdg                   # (flown by the mouse: the eye looks where it aims, at the tree)
	c.aim_pitch = atan2(-0.1 * t[2], t[3] + 18.0)
	steps.push_front(func() -> void:
		q.state = 0                     # (set down)
		game.refresh()
		says("set down: none", l.hulls_shown == 0 and not l._hulls.visible)
		q.state = 1
		game._fly(game.plane)           # (the glider there: it flies over the trees, its lines not drawn)
		var g: Object = game.glider
		g.x = q.x; g.y = q.y; g.z = q.z; g.state = 1
		game.refresh()
		says("the glider there: none (it does not meet the trees)", l.hulls_shown == 0 and not l._hulls.visible)
		game._reset(true))
	shot("lidar_9_trees_hit", 4)        # (first: the picture)


func lidar_off() -> void:
	c.look_yaw = 0.0
	c.look_pitch = 0.0
	key(KEY_L)
	says("L a third time: the LiDAR's window put away, drawn no more; the camera's picture as it was", not c.lidar_on
			and not c.lidar.visible and not game.lidar_win.visible and not game.lidar_feed.live()
			and c._ground_l.all(func(m: MeshInstance3D) -> bool: return not m.visible)
			and c._beyond.visible and c._strip.visible and c._near.visible and not game.lidar_box.button_pressed
			and range(c._ground.size()).all(func(k: int) -> bool:
				return c._ground[k].material_override == c._painted[k] and c._painted[k] != c.lidar.ground_material)
			and c._env.sky == c._sky and c._env.fog_enabled)
	steps.push_front(func() -> void:
		says("its view not drawn while it is put away",
				game.lidar_feed.sub.render_target_update_mode == SubViewport.UPDATE_DISABLED))
	var laid: Array = c._painted.filter(func(m: Material) -> bool:
		return m is ShaderMaterial and int(m.get_shader_parameter("pieces")) > 0)
	says("the map's painting laid on the land's picture", laid.size() == c._painted.size(),
			"%d of %d pieces of ground" % [laid.size(), c._painted.size()])
	if DirAccess.dir_exists_absolute(game.scene.dir.path_join("maps_north")):
		var north: Array = c._painted.filter(func(m: Material) -> bool:
			return m is ShaderMaterial and int(m.get_shader_parameter("pieces_n")) > 0)
		says("and the painting from the north (maps_north)", north.size() == c._painted.size()
				and int((c._near.material_override as ShaderMaterial).get_shader_parameter("pieces_n")) > 0,
				"%d pieces of it" % int(c._painted[0].get_shader_parameter("pieces_n")))
	c.set_full(false)
