extends RefCounted
## A trial of the mother probe (probe.gd: a small airship, slow, floating): what flies at first; up and down on its
## air bag by the keys (and its height held when neither asks); its propellers to 60 km/h, Space to a stop, off to
## floating still; a turn where it stands; flown by the mouse (turned to the aim, up or down by it); its ceiling;
## set down anywhere flat (its sink eased over the ground) and up again; broken on a slope flown into; its battery
## (spent by the propellers, filled by the sun); D: the glider and back. It prints the lines, then quits (exit code
## 1 when something is off). With --out <folder>: pictures of it on the way.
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
var G: Script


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


func keys(seconds: float, turn := 0, nose := 0, brake := false) -> Dictionary:   # flown by the keys so long
	var seen := {fastest_sink = 0.0, sink_at_touch = 0.0}
	for i in roundi(seconds * 50.0):
		var was_air: bool = g.state == G.AIR
		var vz: float = g.vz
		g.step(0.02, 0, turn, nose, brake)
		seen.fastest_sink = maxf(seen.fastest_sink, -g.vz)
		if was_air and g.state != G.AIR:
			seen.sink_at_touch = -vz
			break
	return seen


func aimed(seconds: float, hdg: float, up: float) -> void:   # flown by the mouse at an aim so long
	for i in roundi(seconds * 50.0):
		g.step_aim(0.02, 0, hdg, up, false)


func off_by(a: float, b: float) -> float:          # degrees between two headings (radians)
	return absf(rad_to_deg(wrapf(a - b, -PI, PI)))


var _said := ""
func heard(text: String, _keep: bool) -> void:
	_said = text


func start(a: Node) -> void:
	game = a
	g = a.glider
	c = a.cockpit
	G = g.get_script()
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	var sc: Object = a.scene
	g.said.connect(heard)

	print("the mother probe: what flies at first")
	says("the mother probe flown", a.glider == a.mother and g.kind() == "mother")
	says("the panel named for it", a.hud["name:Glider"].text == "Mother probe" and a.hud["name:Fuel"].text == "Battery"
			and a.hud["name:Throttle"].text == "Propellers" and not a.hud["Glide"].visible)

	print("up and down by the keys")
	a._reset(false)
	says("on the strip, on the ground", g.state == G.GROUND and sc.on_strip(g.x, g.y, 5.0))
	var z0: float = g.z
	keys(1.0, 0, -1)
	says("↑: off the ground", g.state == G.AIR)
	keys(14.0, 0, -1)
	check("↑ held: the rise", g.vz, 2.7, 3.0, "m/s")
	keys(12.0)
	var z1: float = g.z
	keys(5.0)
	check("neither arrow: its height held (5 s)", absf(g.z - z1), 0.0, 1.0, "m")
	keys(8.0, 0, 1)
	check("↓ held: the sink", -g.vz, 2.4, 3.0, "m/s")
	says("it went up, not just bobbed", z1 > z0 + 40.0, "%d m over the strip" % roundi(z1 - z0))

	print("the propellers")
	g.z = sc.ground_at(g.x, g.y) + 300.0
	g.vz = 0.0
	g.throttle = 1.0
	keys(25.0)
	check("full ahead: the speed", g.v * 3.6, 59.0, 60.5, "km/h")
	keys(6.0, 0, 0, true)
	check("Space: to a stop in 6 s", g.v * 3.6, 0.0, 0.5, "km/h")
	keys(20.0)
	g.throttle = 0.0
	keys(15.0)
	check("the propellers off: slowed to floating still in 15 s", g.v * 3.6, 0.0, 2.0, "km/h")
	var h0: float = g.hdg
	keys(5.0, 1)
	check("→ held 5 s, standing still: turned", rad_to_deg(wrapf(g.hdg - h0, -PI, PI)), 100.0, 125.0, "degrees")
	check("standing still all the while", g.v * 3.6, 0.0, 0.5, "km/h")
	keys(2.0)

	print("by the mouse")
	h0 = g.hdg
	aimed(8.0, h0 + deg_to_rad(35.0), 0.0)
	check("aimed 35 degrees right: turned to it, off by", off_by(g.hdg, h0 + deg_to_rad(35.0)), 0.0, 1.0, "degrees")
	aimed(10.0, g.hdg, deg_to_rad(20.0))
	check("aimed 20 degrees up: the quickest rise", g.vz, 2.8, 3.0, "m/s")
	aimed(12.0, g.hdg, deg_to_rad(10.0))
	check("10 degrees up: half", g.vz, 1.4, 1.6, "m/s")
	aimed(12.0, g.hdg, 0.0)
	check("level: its height held", absf(g.vz), 0.0, 0.1, "m/s")
	g.z = 3500.0
	aimed(30.0, g.hdg, deg_to_rad(20.0))
	check("aimed up at 3500 m: under its ceiling (3600)", g.z, 3500.0, 3600.0, "m")
	check("its rise there", g.vz, 0.0, 0.6, "m/s")

	print("set down anywhere, and up again")
	var st: Dictionary = sc.strip
	var h := deg_to_rad(st.heading)
	var fx := 0.0
	var fy := 0.0
	for side: float in [1.0, -1.0, 2.0, -2.0]:          # flat ground beside the strip, off it
		fx = st.x + side * 250.0 * cos(h)
		fy = st.y - side * 250.0 * sin(h)
		if sc.slope_at(fx, fy).z < 5.0 and not sc.on_strip(fx, fy, 30.0):
			break
	g.x = fx; g.y = fy; g.z = sc.ground_at(fx, fy) + 120.0; g.vz = 0.0; g.v = 0.0; g.throttle = 0.0
	var seen := keys(120.0, 0, 1)
	says("↓ held to the ground: set down beside the strip", g.state == G.GROUND and not sc.on_strip(g.x, g.y, 5.0), _said)
	check("its sink eased onto the ground", seen.sink_at_touch, 0.8, 1.6, "m/s")
	check("though it sank faster up high", seen.fastest_sink, 2.5, 3.0, "m/s")
	keys(2.0, 0, -1)
	says("↑: up again from there", g.state == G.AIR)

	print("a slope flown into")
	a._reset(true)
	g.z = sc.ground_at(g.x, g.y) + 30.0
	g.throttle = 1.0
	var t := 0.0
	while g.state == G.AIR and t < 600.0:
		g.step(0.02, 0, 0, 0, false)
		t += 0.02
	says("full ahead into the ridge, its height held: broken on it", g.state == G.CRASHED and "slope" in g.why, g.why)

	print("the battery")
	a._reset(true)
	g.throttle = 1.0
	keys(600.0)
	check("10 min full ahead: the battery", g.fuel, 93.6, 94.6, "%")
	g.throttle = 0.0
	var f0: float = g.fuel
	keys(600.0)
	check("10 min floating: the sun gives back", g.fuel - f0, 2.3, 2.7, "%")
	a.refresh()
	says("the panel: the battery and the sun", "%" in a.hud["Fuel"].text, a.hud["Fuel"].text)

	print("D: the drone and back")
	key(KEY_D)
	says("D: the glider flown, the panel its own", a.glider == a.drone and a.hud["name:Glider"].text == "Glider"
			and a.hud["Glide"].visible and c.glider == a.drone)
	key(KEY_D)
	says("D again: the mother probe", a.glider == a.mother and c.glider == a.mother and a.rts_map.glider == a.mother)
	g.said.disconnect(heard)

	if out != "":
		shots = [
			["mother_1_map", func() -> void:
				a._reset(true)
				a.cockpit.set_full(false)],
			["mother_2_view", func() -> void:
				a._set_mouse_flight(true)],
			["mother_3_lidar", func() -> void:
				a._set_lidar(true, true)],
		]
	else:
		finish()


func finish() -> void:
	print("the mother probe: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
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
