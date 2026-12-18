extends RefCounted
## A trial of the flight by the mouse (V, as War Thunder's mouse aim): V fills the picture with the cockpit view, the
## eye in the glider's seat, and hands it to the aim; the mouse's moves turn the aim (never far round from the
## glider's way), its right button looks round, its wheel zooms; then
## the glider flown towards an aim step by step: the take-off, a turn, a climb, a pull straight up with the engine off
## (never a stall), a dive (never past the never-exceed), a turn about, a landing on the strip, G to the target;
## V again: the map. And the air left out (no thermals). It prints the lines, then quits (exit code 1 when something
## is off). With --out <folder>: pictures of the view on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var g: Object
var c: Control
var out := ""
var shots: Array = []
var n := -1
var wait := 0


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.2f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		game.get_viewport().push_input(e)


func mouse_move(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by
	e.screen_relative = by
	e.position = game.size / 2.0
	game.get_viewport().push_input(e)


func mouse_button(which: MouseButton, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = pressed
	e.position = game.size / 2.0
	game.get_viewport().push_input(e)


# flown towards an aim (heading degrees, path degrees) for so many seconds; the lowest margin over the stall, the
# highest speed, the steepest path and bank on the way
func fly(seconds: float, aim_hdg: float, aim_path: float, throttle := 0, brake := false) -> Dictionary:
	var G: Script = g.get_script()
	var seen := {least_margin = INF, fastest = 0.0, steepest_up = -INF, steepest_down = INF, bank = 0.0}
	for i in roundi(seconds * 50.0):
		g.step_aim(0.02, throttle, deg_to_rad(aim_hdg), deg_to_rad(aim_path), brake)
		if g.state == G.AIR:
			var vmin: float = G.V_STALL * sqrt(1.0 / cos(g.bank)) * 1.04
			seen.least_margin = minf(seen.least_margin, g.v - vmin)
			seen.fastest = maxf(seen.fastest, g.v)
			seen.steepest_up = maxf(seen.steepest_up, rad_to_deg(g.path))
			seen.steepest_down = minf(seen.steepest_down, rad_to_deg(g.path))
			seen.bank = maxf(seen.bank, absf(rad_to_deg(g.bank)))
	return seen


func off_by(a: float, b: float) -> float:          # degrees between two headings (radians)
	return absf(rad_to_deg(wrapf(a - b, -PI, PI)))


func start(a: Node) -> void:
	game = a
	g = a.glider
	c = a.cockpit
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	var G: Script = g.get_script()
	var sc: Object = a.scene
	var st: Dictionary = sc.strip
	var h := deg_to_rad(st.heading)

	print("the air left out")
	says("no thermals, no wind on the slopes", not sc.has_air and sc.air_at(st.x, st.y, st.z + 500.0) == Vector3.ZERO)
	says("none drawn, no box for them", not a.show_air and not a.air_box.visible)

	print("V: flown by the mouse")
	game._reset(false)
	var was_full: bool = c.full
	key(KEY_V)
	says("the cockpit view fills the picture, the aim on", c.aim_on and c.full and a.mouse_box.button_pressed)
	check("the aim starts where the glider points", off_by(c.aim_yaw, g.hdg), 0.0, 0.01, "degrees")
	c.refresh(false)
	var cam: Camera3D = c.camera
	var at := Vector3(g.x, g.z, -g.y)
	says("the eye in the seat: the glider not seen from outside", not c.model.visible)
	check("the eye from the glider", cam.position.distance_to(at), 0.0, 3.0, "m")
	check("looking along its nose, off by", rad_to_deg((-cam.basis.z).angle_to(c.aim_dir())), 0.0, 0.5, "degrees")
	g.bank = deg_to_rad(40.0)
	c.refresh(false)
	check("banked 40 degrees right: the view tilted with it (the horizon up on the right)",
			rad_to_deg(asin(-cam.basis.x.y)), 39.0, 41.0, "degrees")
	check("and still looking where the aim points, off by", rad_to_deg((-cam.basis.z).angle_to(c.aim_dir())), 0.0, 0.5, "degrees")
	g.bank = 0.0
	c.refresh(false)
	var yaw0: float = c.aim_yaw
	mouse_move(Vector2(100, 0))
	check("the mouse moved 100 px right: the aim turns right", rad_to_deg(wrapf(c.aim_yaw - yaw0, -PI, PI)), 12.0, 13.2, "degrees")
	mouse_move(Vector2(0, -50))
	check("and 50 px up: the aim up", rad_to_deg(c.aim_pitch), 6.0, 6.6, "degrees")
	mouse_button(MOUSE_BUTTON_RIGHT, true)
	var aim_before: float = c.aim_yaw
	mouse_move(Vector2(-300, 0))
	says("the right button held: the eye looks round, the aim stays", c.free_look and is_equal_approx(c.aim_yaw, aim_before))
	mouse_button(MOUSE_BUTTON_RIGHT, false)
	says("let go: the aim again", not c.free_look)
	mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	check("the wheel zooms in", c.view_fov, 46.0, 47.0, "degrees")
	mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true)
	mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true)
	mouse_move(Vector2(3000, 0))
	check("moved far right: the aim round from the heading at most", off_by(c.aim_yaw, g.hdg), 34.9, 35.01, "degrees")
	mouse_move(Vector2(0, -3000))
	check("and far up: over the path at most", rad_to_deg(c.aim_pitch - g.path), 24.9, 25.01, "degrees")
	mouse_move(Vector2(-3000, 3000))
	check("and far left: the other way", rad_to_deg(wrapf(c.aim_yaw - g.hdg, -PI, PI)), -35.01, -34.9, "degrees")
	g.hdg = fposmod(g.hdg + deg_to_rad(30.0), TAU)
	c.refresh(false)
	check("the glider turned away from it: the aim pulled round with it", rad_to_deg(wrapf(c.aim_yaw - g.hdg, -PI, PI)), -35.01, -34.9, "degrees")

	print("the take-off and the climb")
	game._reset(false)
	var t := 0.0
	while g.state == G.GROUND and t < 60.0:
		g.step_aim(0.02, 1, h + PI, 0.0, false)
		t += 0.02
	check("lifts off after", t, 5.0, 8.0, "s")
	var z0: float = g.z
	fly(5.0, rad_to_deg(h + PI), 0.0, 1)
	says("aimed level just after it, it still climbs away", g.state == G.AIR and g.z > z0 + 8.0, "%d m up in 5 s" % roundi(g.z - z0))
	fly(10.0, rad_to_deg(h + PI), 15.0, 1)
	z0 = g.z
	var s := fly(20.0, rad_to_deg(h + PI), 15.0, 1)
	check("aimed 15 degrees up, full throttle: the climb", (g.z - z0) / 20.0, 6.0, 15.0, "m/s")
	check("and the speed kept over the stall's", s.least_margin, 2.0, 99.0, "m/s")

	print("in the air")
	game._reset(true)
	g.z = sc.ground_at(g.x, g.y) + 1500.0
	var h0: float = g.hdg
	s = fly(25.0, rad_to_deg(h0) + 90.0, 0.0, 1)
	check("aimed 90 degrees right: the heading after 25 s, off the aim by", off_by(g.hdg, h0 + PI / 2.0), 0.0, 3.0, "degrees")
	check("the steepest bank on the way", s.bank, 35.0, 70.1, "degrees")
	check("and level again on the aim", absf(rad_to_deg(g.bank)), 0.0, 3.0, "degrees")
	g.throttle = 0.0; g.v = 30.0
	s = fly(30.0, rad_to_deg(g.hdg), 75.0)
	check("pulled straight up, the engine off: the steepest path", s.steepest_up, 10.0, 60.01, "degrees")
	check("never a stall: the least margin over it", s.least_margin, 0.0, 99.0, "m/s")
	s = fly(40.0, rad_to_deg(g.hdg), -75.0)
	check("dived straight down: the steepest path", s.steepest_down, -60.01, -20.0, "degrees")
	check("never past the never-exceed: the fastest", s.fastest * 3.6, 150.0, 220.01, "km/h")
	g.z = sc.ground_at(g.x, g.y) + 1500.0
	h0 = g.hdg
	s = fly(40.0, rad_to_deg(h0) + 180.0, 0.0, 1)
	check("aimed behind it: turned about, off the aim by", off_by(g.hdg, h0 + PI), 0.0, 3.0, "degrees")
	check("never a stall on the way", s.least_margin, 0.0, 99.0, "m/s")

	print("a landing on the strip")
	game._reset(true)
	var k: float = st.length / 2.0 + 1000.0
	g.x = st.x + k * sin(h); g.y = st.y + k * cos(h); g.hdg = h + PI
	g.z = sc.ground_at(g.x, g.y) + 100.0; g.v = 27.0; g.vset = 27.0; g.top = g.z
	t = 0.0
	var aim_x: float = st.x + (st.length / 2.0 - 200.0) * sin(h)    # aimed at a point 200 m past the strip's end
	var aim_y: float = st.y + (st.length / 2.0 - 200.0) * cos(h)
	var aim_z: float = sc.ground_at(aim_x, aim_y)
	while g.state == G.AIR and t < 200.0:
		var to := Vector2(aim_x - g.x, aim_y - g.y).length()
		var path := atan2(aim_z - g.z, maxf(to, 1.0)) if g.agl() > 6.0 else deg_to_rad(-1.0)   # flattened over the ground
		g.step_aim(0.02, -1, h + PI, path, true)
		t += 0.02
	says("aimed at the strip, the airbrakes out: it touches down", g.state == G.GROUND, g.why)
	var along: float = (g.x - st.x) * sin(h) + (g.y - st.y) * cos(h)
	says("on the strip", sc.on_strip(g.x, g.y, 5.0), "%d m from its middle along it" % roundi(along))

	print("G: to the target")
	game._reset(true)
	g.z = sc.ground_at(g.x, g.y) + 1200.0
	var tx: float = g.x + 4000.0 * sin(g.hdg + 2.0)
	var ty: float = g.y + 4000.0 * cos(g.hdg + 2.0)
	a._set_target(Vector3(tx, ty, sc.ground_at(tx, ty)))
	says("the target picked: the Mother sent there by itself", g.goto != null)
	a.take_by_hand()                    # (flown by hand: G keeps the aim on it, the mouse flies her)
	key(KEY_G)
	says("the aim on the target", c.locked)
	for i in 30 * 50:
		c.refresh(false)        # (the aim follows the target as the cockpit view is drawn)
		g.step_aim(0.02, 1, c.aim_yaw, c.aim_pitch, false)
	check("after 30 s it heads for it, off by", off_by(g.hdg, atan2(tx - g.x, ty - g.y)), 0.0, 4.0, "degrees")
	mouse_move(Vector2(40, 0))
	says("the mouse moved sideways: the target let go", not c.locked)

	print("V again: the map")
	key(KEY_V)
	says("the aim off, the cockpit view as it was", not c.aim_on and c.full == was_full and not a.mouse_box.button_pressed)
	key(KEY_V)
	key(KEY_ESCAPE)
	says("Esc: the console, the aim off", not c.aim_on and a.console.visible)
	a._open_feed()

	if out != "":
		shots = [
			["mouse_0_strip", func() -> void:
				game._reset(false)
				a._set_mouse_flight(true)],
			["mouse_1_turn", func() -> void:
				game._reset(true)
				g.z = sc.ground_at(g.x, g.y) + 700.0
				a._set_mouse_flight(true)
				c.aim_yaw = g.hdg + deg_to_rad(70.0); c.aim_pitch = deg_to_rad(-10.0)
				for i in 60:
					g.step_aim(0.02, 0, c.aim_yaw, c.aim_pitch, false)],
			["mouse_2_lidar", func() -> void:
				a._set_lidar(true, false)],
			["mouse_3_zoom", func() -> void:
				a._set_lidar(false)
				c.zoom_by(5.0)],
		]
	else:
		finish()


func finish() -> void:
	print("mouse flight: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	game.get_tree().quit(1 if bad > 0 else 0)


func tick(_a: Node, _d: float) -> bool:
	if shots.is_empty():
		return true
	if wait > 0:
		wait -= 1
		game.refresh(1.0)
		if wait == 0:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(shots[n][0] + ".png"))
		return true
	n += 1
	if n >= shots.size():
		finish()
		return true
	shots[n][1].call()
	game.refresh(1.0)
	wait = 4
	return true
