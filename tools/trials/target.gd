extends RefCounted
## A trial of the map in use, with keys and a mouse that are not there: the probe flying over the map (the flight's
## view, the cockpit view's window over it), drawn where the map's own formula puts it, the way it has flown growing
## behind it; F letting it go and following it again; a click on the land picking a target (the place on the ground
## under the pointer: back on the map it is the pixel clicked, and nothing nearer the eye hides it), a drag not; the
## target in the cockpit view and on the panel; G keeping the eye on it as the glider flies; a drag of the view
## freeing it; a right click on the map clearing it. It prints the lines, then quits (exit code 1 when something is
## off). With --out <folder>: pictures of the map and the cockpit view on the target.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var m: Control                          # the map
var c: Control                          # the cockpit view
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
var was := Vector3.ZERO
var clicked := Vector2.ZERO             # the map's pixel clicked


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func send(e: InputEvent) -> void:
	if e is InputEventMouse:            # (the window takes the screen's pixels: the game's times its scale)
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


func button(at: Vector2, pressed: bool, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = pressed
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if which == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	e.position = at
	send(e)


func on_map(local: Vector2) -> Vector2:  # a point of the map's part of the window, as the window's
	return m.position + local


func click(at: Vector2, which := MOUSE_BUTTON_LEFT) -> void:
	button(at, true, which)
	button(at, false, which)


func drag(from: Vector2, by: Vector2) -> void:
	button(from, true)
	for k in range(1, 9):
		var e := InputEventMouseMotion.new()
		e.relative = by / 8.0 * game.ui_scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from + by * k / 8.0
		send(e)
	button(from + by, false)


func shot(name: String) -> void:        # (a picture, two frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
		wait = 2


func start(a_game: Node) -> void:
	a_game._set_craft(false)          # (the glider, the drone to be: the mother probe has mother.gd)
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	m = game.rts_map
	c = game.cockpit
	steps = [opened, flying_on, followed, picked, dragged, closed, locked, still_locked, lidar, freed, cleared, no_target,
			reset]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:                      # (the window laid out first)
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


func put(x: float, y: float, agl: float, hdg_deg: float) -> void:   # the glider put somewhere, flying
	var g: Object = game.glider
	game._reset(true)
	g.x = x
	g.y = y
	g.z = game.scene.ground_at(x, y) + agl
	g.hdg = deg_to_rad(hdg_deg)


func opened() -> void:
	print("the map in use (the window %s)" % str(m.size))
	put(4300.0, 900.0, 650.0, 70.0)     # over the valley west of Zarnesti, towards the strip
	game.time_x = 4.0                   # (four times as fast: the way flown grows)
	says("the map shown: the flight's view", m.visible)
	says("the cockpit view's window over it", c.visible and c.get_index() > m.get_index())
	was = Vector3(game.glider.x, game.glider.y, game.glider.z)
	wait = 60


func flying_on() -> void:
	var g: Object = game.glider
	says("the flight goes on", Vector2(g.x - was.x, g.y - was.y).length() > 50.0,
			"%d m flown" % roundi(Vector2(g.x - was.x, g.y - was.y).length()))
	var i: Dictionary = m.info
	var sp := sin(deg_to_rad(i.pitch))
	var cp := cos(deg_to_rad(i.pitch))
	var want := Vector2((g.x - i.u0) / i.mpp, (i.v0 + i.size * sp - (g.y * sp + g.z * cp)) / i.mpp)
	says("the probe drawn where map.json's formula puts it", m.probe_px().distance_to(want) < 0.01,
			"%s, wanted %s" % [m.probe_px(), want])
	says("the way it has flown grows behind it", m.trail.size() >= 3 and m.trail.size() == m.trail_ground.size(),
			"%d points" % m.trail.size())
	shot("target_0_map_whole")


func followed() -> void:
	key(KEY_F)
	says("F: the view lets the probe go", not m.follow)
	key(KEY_F)
	var mid: Vector2 = m.size / 2.0
	var on: Vector2 = m.view_o + m.probe_px() * m.view_s
	says("F again: following the probe, zoomed in, the probe in the middle", m.follow and m.view_s > m.fit * 1.5
			and on.distance_to(mid) < 2.0, "zoom %.2f, the probe at %s" % [m.view_s, on])
	steps.push_front(func() -> void:
		var now: Vector2 = m.view_o + m.probe_px() * m.view_s
		says("a second later it is still kept in the middle", now.distance_to(mid) < 30.0, str(now)))
	wait = 60


func picked() -> void:
	var at: Vector2 = m.size * Vector2(0.68, 0.42)
	clicked = m.to_map(at)
	click(on_map(at))
	var t: Variant = game.target
	says("a click on the land: a target", t != null and m.target == t and c.target == t)
	if t == null:
		return
	says("it is the pixel clicked, back on the map", m.map_px(t.x, t.y, t.z).distance_to(clicked) < 1.0,
			"%s, clicked %s" % [m.map_px(t.x, t.y, t.z), clicked])
	says("on the ground there", absf(t.z - game.scene.ground_at(t.x, t.y)) < 0.5)
	var i: Dictionary = m.info
	var sp := sin(deg_to_rad(i.pitch))
	var cp := cos(deg_to_rad(i.pitch))
	var v: float = t.y * sp + t.z * cp
	var clear := true                   # the ray from the eye, before it: over the ground all the way
	var z: float = t.z + 3.0
	while z < 3500.0:
		var y := (v - z * cp) / sp
		if z <= game.scene.ground_at(t.x, y):
			clear = false
			break
		z += 2.0
	says("nothing nearer the eye hides it (the first ground on the ray)", clear, "%s" % t)
	steps.push_front(func() -> void:      # (the panel, a frame on)
		var row: Label = game.hud["Target"]
		says("on the panel: how far and which way", row.text.contains("°") and row.text.contains("m"), row.text)
		print("    the target: %s; %s; glide to it %s" % [t, row.text, game.hud["Glide to it"].text])
		shot("target_1_map"))
	wait = 1


func dragged() -> void:
	var t: Variant = game.target
	drag(on_map(m.size * Vector2(0.4, 0.4)), Vector2(-90, 10))
	says("a drag: no new target, and the view no longer follows", game.target == t and not m.follow)


func closed() -> void:
	game.time_x = 1.0
	var p: Variant = c.target_on_view()
	print("    the target on the cockpit view before G: %s" % ("in it" if p != null else "out of it (an arrow)"))
	shot("target_2_cockpit")


func locked() -> void:
	key(KEY_G)
	says("G: the eye kept on the target", c.locked)
	wait = 90


func aim_off() -> float:                # degrees between where the eye looks and the target
	var t: Vector3 = game.target
	var to: Vector3 = c._g(t) - c.camera.global_position
	return rad_to_deg((-c.camera.global_transform.basis.z).angle_to(to))


func still_locked() -> void:
	says("the eye on the target (within a degree)", aim_off() < 1.0, "%.2f°" % aim_off())
	var p: Variant = c.target_on_view()
	says("its diamond in the middle of the view", p != null and (p as Vector2).distance_to(c._overlay.size / 2.0) < 6.0,
			str(p))
	game.glider.bank = deg_to_rad(30.0)  # (it turns: the eye stays on it)
	steps.push_front(func() -> void:
		says("turning, the eye still on it (within 3 degrees)", aim_off() < 3.0, "%.2f°" % aim_off())
		game.glider.bank = 0.0
		c.set_full(true)
		shot("target_3_locked")
		wait = 4)
	wait = 60


func lidar() -> void:
	key(KEY_L)
	says("the LiDAR view, still on the target", c.lidar_on and c.locked)
	wait = 10
	steps.push_front(func() -> void:
		key(KEY_L)
		key(KEY_L)
		c.set_full(false))
	steps.push_front(func() -> void: shot("target_4_lidar"))


func freed() -> void:
	var mid: Vector2 = c.get_global_rect().get_center()
	drag(mid, Vector2(60, 0))
	says("the view dragged: free of the target", not c.locked)


func cleared() -> void:
	click(on_map(m.size * Vector2(0.4, 0.3)), MOUSE_BUTTON_RIGHT)
	says("a right click on the map: no target", game.target == null and m.target == null and c.target == null
			and c._target_3d == null)
	steps.push_front(func() -> void:
		says("on the panel: none", game.hud["Target"].text.begins_with("none"), game.hud["Target"].text))
	wait = 1


func no_target() -> void:
	key(KEY_G)
	says("G with no target: asked to pick one, not locked", not c.locked and game._banner_text.begins_with("No target"),
			game._banner_text)


func reset() -> void:
	game._reset(false)
	says("a new flight: a new way flown", m.trail.size() <= 1, "%d points" % m.trail.size())
