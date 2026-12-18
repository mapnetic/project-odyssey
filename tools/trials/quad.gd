extends RefCounted
## A trial of the quadcopter (quad.gd) and the glider that carries it: the glider flown at first, two aboard; D in
## the air: one dropped under the glider, falling, stopped by itself 30 m over the ground (or by Space where it is),
## flown, the glider circling over it on its own (round it, at its height); up
## and down by the keys (its height held when neither asks), full ahead (65 km/h), Space to a stop, a turn where it
## stands; by the mouse (D: the mouse flight on); set down beside the strip and up again; unbroken on a slope flown
## into (for now), up again; its
## battery (25 minutes hovering) and, empty, down where it is (lost, twice: none left); D far from the glider: not taken back but a recovery begun (D again: called off); near
## it: aboard, charging; R: two again. Among the trees (trees.gd): those near a place found as all the records say;
## flown into a tree, it bounces off, gently, never into it; sunk onto one, it stays on it; its obstacle sensors (the
## cockpit's bars): a tree ahead, a crown over it, the ground rising beside it; none for the glider. It prints the lines, then quits (exit code 1 when something is off). With
## --out <folder>: pictures on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var q: Object                           # the quadcopter
var p: Object                           # the glider
var c: Control
var out := ""
var shots: Array = []
var n := -1
var wait := 0
var G: Script
var _said := ""
const Q_FULL := 18.0                    # m/s: the quadcopter full ahead (quad.gd's Q_V_AHEAD)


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


func heard(text: String, _keep: bool) -> void:
	_said = text


# the quadcopter flown by the keys so long (the game's own step besides: the glider circling, the quadcopter lost)
func keys(seconds: float, turn := 0, nose := 0, brake := false) -> Dictionary:
	var seen := {fastest_sink = 0.0, sink_at_touch = 0.0}
	for i in roundi(seconds * 50.0):
		var was_air: bool = q.state == G.AIR
		var vz: float = q.vz
		q.step(0.02, 0, turn, nose, brake)
		game.tend(0.02)
		seen.fastest_sink = maxf(seen.fastest_sink, -q.vz)
		if was_air and q.state == G.GROUND:
			seen.sink_at_touch = -vz
		if not game.quad_out:
			break
	return seen


func aimed(seconds: float, hdg: float, up: float) -> void:   # by the mouse at an aim so long
	for i in roundi(seconds * 50.0):
		q.step_aim(0.02, 0, hdg, up, false)
		game.tend(0.02)


func off_by(a: float, b: float) -> float:          # degrees between two headings (radians)
	return absf(rad_to_deg(wrapf(a - b, -PI, PI)))


func across() -> float:                            # the glider from the quadcopter, across the ground
	return Vector2(p.x - q.x, p.y - q.y).length()


func start(a: Node) -> void:
	game = a
	q = a.quad
	p = a.plane
	c = a.cockpit
	G = p.get_script()
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	var sc: Object = a.scene
	q.said.connect(heard)
	a.plane.said.connect(heard)

	print("the glider flown at first, two quadcopters aboard")
	says("the glider flown", a.glider == a.plane and a.hud["name:Glider"].text == "Glider")
	a._reset(true)
	a.refresh()
	says("the panel: two aboard", "2 aboard" in a.hud["Glider"].text, a.hud["Glider"].text)

	print("D in the air: one dropped; it falls, then hovers by itself")
	var z_plane: float = p.z
	key(KEY_ENTER)
	says("the quadcopter flown, dropped under the glider, falling, the glider's speed carried", a.glider == q
			and a.quad_out and q.state == G.AIR and q.falling and p.z - q.z > 5.0 and across() < 1.0 and q.v > 10.0)
	a.refresh()
	says("the panel, the map and the cockpit view its own; the panel: falling", a.hud["name:Glider"].text == "Quadcopter"
			and a.hud["name:Fuel"].text == "Battery" and c.glider == q and a.rts_map.glider == q
			and a.rts_map.other == p and c.other == p and a.hud["Glider"].text.begins_with("diving"), a.hud["Glider"].text)
	var fell := 0.0
	var lowest := INF
	var low_at := 0.0
	var spun := false
	var battery: float = q.fuel
	for i in 60 * 50:                   # (a minute)
		q.step(0.02, 0, 0, 0, false)
		a.tend(0.02)
		fell = maxf(fell, -q.vz)
		spun = spun or q.spinning > 0.0
		if q.agl() < lowest:
			lowest = q.agl()
			low_at = i * 0.02
	check("diving: the fastest (75 m/s at most)", fell, 55.0, 76.0, "m/s")
	says("its rotors started by themselves, its fall stopped: hovering, not broken", spun and not q.falling
			and not q.braking and q.state == G.AIR and absf(q.vz) < 0.1 and a.quad_out, _said)
	check("its lowest over the ground (it stops 30 m over it)", lowest, 26.0, 34.0, "m")
	check("hovering: so far over the ground", q.agl(), 26.0, 34.0, "m")
	check("the battery spent falling and hovering (40 s or so of hovering: 2.7%)", battery - q.fuel, 1.5, 3.5, "%")
	check("a minute later, hovering: the glider circling it, so far", across(), 220.0, 380.0, "m")
	check("at its height (off by)", absf(p.z - z_plane), 0.0, 15.0, "m")
	a.refresh()
	says("the glider seen in the quadcopter's view", c.model.visible)

	print("the quadcopter by the keys")
	q.z += 600.0                        # (flown high over the ground: nothing in its way)
	var z0: float = q.z
	keys(6.0, 0, -1)
	check("↑ held: the rise", q.vz, 4.8, 5.0, "m/s")
	keys(4.0)
	var z1: float = q.z
	keys(5.0)
	check("neither arrow: its height held (5 s)", absf(q.z - z1), 0.0, 0.5, "m")
	says("it rose", z1 > z0 + 25.0, "%d m" % roundi(z1 - z0))
	keys(5.0, 0, 1)
	check("↓ held: the sink", -q.vz, 3.8, 4.0, "m/s")
	keys(3.0)
	q.throttle = 0.5
	keys(8.0)
	check("half ahead: a quarter of the speed", q.v * 3.6, 15.5, 17.0, "km/h")
	q.throttle = 1.0
	keys(14.0)
	check("full ahead: the speed", q.v * 3.6, 64.0, 65.5, "km/h")
	keys(3.0, 0, 0, true)
	check("Space: to a stop in 3 s", q.v * 3.6, 0.0, 0.5, "km/h")
	q.throttle = 1.0
	keys(6.0)
	q.throttle = 0.0
	keys(5.0)
	check("ahead to none: still again in 5 s", q.v * 3.6, 0.0, 1.0, "km/h")
	var h0: float = q.hdg
	keys(1.5, 1)
	check("→ held 1.5 s, standing: turned", rad_to_deg(wrapf(q.hdg - h0, -PI, PI)), 105.0, 125.0, "degrees")
	keys(1.0)

	print("by the mouse")
	h0 = q.hdg
	aimed(3.0, h0 + deg_to_rad(35.0), 0.0)
	check("aimed 35 degrees right: turned to it, off by", off_by(q.hdg, h0 + deg_to_rad(35.0)), 0.0, 1.0, "degrees")
	aimed(4.0, q.hdg, deg_to_rad(20.0))   # (Adrian, 18 Dec 2026: the mouse only turns it; Space, Ctrl: up, down)
	check("aimed 20 degrees up: it holds its height (the mouse only turns it)", absf(q.vz), 0.0, 0.05, "m/s")
	q.rise = 1
	aimed(4.0, q.hdg, 0.0)
	check("Space held: the quickest rise", q.vz, 4.8, 5.0, "m/s")
	q.rise = 0
	aimed(4.0, q.hdg, 0.0)
	check("level: its height held", absf(q.vz), 0.0, 0.1, "m/s")

	print("D far from the glider: not taken back, the Mother coming down to meet it (a recovery)")
	q.x = p.x + 2000.0
	key(KEY_ENTER)
	says("2 km away: still out, a recovery begun, told so", a.quad_out and a.glider == q and a.recovering
			and "RECOVERY" in a._banner_text, a._banner_text)
	key(KEY_ENTER)
	says("D again: the recovery called off", a.quad_out and not a.recovering and "called off" in a._banner_text, a._banner_text)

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
	q.x = fx; q.y = fy; q.z = sc.ground_at(fx, fy) + 80.0; q.vz = 0.0; q.v = 0.0
	var seen := keys(60.0, 0, 1)
	says("↓ held to the ground: set down beside the strip", q.state == G.GROUND and a.quad_out, _said)
	check("its sink eased onto the ground", seen.sink_at_touch, 0.6, 1.4, "m/s")
	keys(1.0, 0, -1)
	says("↑: up again from there", q.state == G.AIR)

	print("D near the glider: aboard")
	q.x = p.x + 300.0; q.y = p.y; q.z = p.z - 80.0
	var charge: float = q.fuel
	key(KEY_ENTER)
	a.refresh()
	says("300 m off, 80 m under it: taken back, the glider flown", not a.quad_out and a.glider == p and c.other == null
			and a.rts_map.other == null and not c.model.visible, a._banner_text)
	for i in 60 * 50:
		p.step(0.02, 0, 0, 0, false)
		a.tend(0.02)
	check("a minute aboard: its battery charged by", q.fuel - charge, 5.5, 6.5, "%")

	print("unbroken; lost")
	a._reset(true)
	key(KEY_ENTER)
	says("D: flown by the mouse", c.aim_on)
	q.falling = false
	q.z = sc.ground_at(q.x, q.y) + 20.0
	q.throttle = 1.0
	var t := 0.0
	while q.state == G.AIR and t < 900.0:
		q.step(0.02, 0, 0, 0, false)
		a.tend(0.02)
		t += 0.02
	says("full ahead into the ridge: unbroken (for now), set down there, still out", a.quad_out and a.glider == q
			and q.state == G.GROUND and a.quads == 2 and "Unbroken" in _said, _said)
	keys(1.0, 0, -1)
	says("↑: up again from there", q.state == G.AIR)
	for lose: int in [1, 0]:
		q.fuel = 2.0
		t = 0.0
		while a.quad_out and t < 600.0:
			q.step(0.02, 0, 0, 0, false)
			a.tend(0.02)
			t += 0.02
		says("its battery run out: down where it was, lost (%d left)" % lose, not a.quad_out and a.quads == lose
				and "battery" in a._banner_text, a._banner_text)
		if lose == 1:
			says("the glider flown again, the mouse flight off again as it was", a.glider == p and not c.aim_on)
			key(KEY_ENTER)
	key(KEY_ENTER)
	says("none left: D tells so", not a.quad_out and "No quadcopter" in a._banner_text)
	a._reset(false)
	says("R: two aboard again", a.quads == 2)

	print("Space while it falls: its rotors on there")
	a._reset(true)
	p.z += 1500.0
	key(KEY_ENTER)
	keys(3.0)
	var at: float = q.agl()
	keys(8.0, 0, 0, true)
	says("Space 3 s after the drop: its fall stopped where it was, far over the ground", not q.falling
			and q.state == G.AIR and absf(q.vz) < 0.3 and q.agl() > 1000.0 and at - q.agl() < 80.0,
			"%d m over the ground, %d m under where Space was pressed" % [roundi(q.agl()), roundi(at - q.agl())])
	key(KEY_ENTER)                          # (near the glider still: back aboard)
	says("taken back aboard from there", not a.quad_out, a._banner_text)
	a._reset(false)

	among_trees(a)

	print("the battery")
	key(KEY_ENTER)
	says("on the strip: set down beside the glider", a.quad_out and q.state == G.GROUND)
	keys(1.0, 0, -1)
	keys(600.0)
	check("10 min hovering: the battery", q.fuel, 58.0, 62.0, "%")
	q.said.disconnect(heard)
	a.plane.said.disconnect(heard)

	if out != "":
		shots = [
			["quad_1_map", func() -> void:
				a._reset(true)
				key(KEY_ENTER)
				a.cockpit.set_full(false)
				for i in 40 * 50:
					q.step(0.02, 0, 0, 0, false)
					a.tend(0.02)],
			["quad_2_up", func() -> void:
				a._set_mouse_flight(true)
				var to := Vector3(p.x - q.x, p.y - q.y, p.z - q.z)
				c.aim_yaw = atan2(to.x, to.y)
				q.hdg = c.aim_yaw
				c.aim_pitch = 0.0
				c._free = Vector2(0.0, atan2(to.z, Vector2(to.x, to.y).length()))
				c.free_look = true
				c.zoom_by(20.0)],              # (the wheel turned in all the way: the glider, 300 m off, seen close)
			["quad_3_low", func() -> void:  # low over the strip's valley, looking along it
				c.free_look = false
				c._free = Vector2.ZERO
				c.zoom_by(-20.0)
				q.x = st.x; q.y = st.y; q.z = sc.ground_at(q.x, q.y) + 30.0
				q.hdg = deg_to_rad(st.heading)
				c.aim_yaw = q.hdg
				c.aim_pitch = 0.0],
		]
	else:
		finish()


## The trees, where a forest is west of the strip's valley: found near a place by their grid as all the records say;
## the quadcopter flown into one (a conifer, at its crown's middle; a broadleaf), sunk onto one's top.
func among_trees(a: Node) -> void:
	print("among the trees")
	var tr: Object = a.scene.trees
	tr.bytes()                          # (read on another thread as the scene opened: waited for)
	says("the trees read as the scene opened (the LiDAR's records)", tr.ready() and tr.count > 1000000,
			"%d trees" % tr.count)
	var spot := Vector2(-2500.0, 2672.0)
	var found: PackedInt32Array = tr.near(spot.x, spot.y, 40.0)
	var b: PackedByteArray = tr.bytes()
	var all := 0
	for id in tr.count:                 # (all the records: those whose crowns reach within 40 m)
		var o: int = id * tr.RECORD
		var x: float = tr._x0 + b.decode_u16(o) * tr._unit
		if absf(x - spot.x) < 60.0:
			var y: float = tr._y1 - b.decode_u16(o + 2) * tr._unit
			if Vector2(x - spot.x, y - spot.y).length() < 40.0 + b[o + 5] * 0.05:
				all += 1
	says("the trees near a place, found by their grid: as all the records say", found.size() > 10 and found.size() == all,
			"%d within 40 m (%d by all the records)" % [found.size(), all])
	for kind: String in ["conifer", "broadleaf"]:
		var way := clear_way(tr, found, kind == "conifer")   # (a tree of its kind and a way to it clear of the others)
		var t: PackedFloat32Array = tr.tree(int(way.w))
		var foot: float = a.scene.surface_at(t[0], t[1])
		var to := Vector2(way.x, way.y)
		a._reset(true)
		key(KEY_ENTER)
		q.falling = false; q.spinning = 0.0; q.braking = false; q.state = G.AIR
		q.x = t[0] - to.x * (t[3] + 18.0); q.y = t[1] - to.y * (t[3] + 18.0); q.z = foot + way.z
		q.hdg = atan2(to.x, to.y)
		q.v = 8.0; q.vz = 0.0; q.throttle = sqrt(8.0 / Q_FULL); q.knock = Vector3.ZERO; q.trees_hit = 0
		_said = ""
		var nearest := INF
		var first := Vector2.ZERO
		for i in 8 * 50:
			q.step(0.02, 0, 0, 0, false)
			a.tend(0.02)
			nearest = minf(nearest, tr.outside(t, foot, Vector3(q.x, q.y, q.z)).w)
			if q.trees_hit == 1 and first == Vector2.ZERO:
				first = q.hit
		says("flown into a %s (%d m tall) at 29 km/h: it bounces off, gently, never into it, still flying" % [kind,
				roundi(t[2])], first.x > 6.0 and first.y > 0.25 * first.x and first.y < 0.35 * first.x
				and nearest > q.Q_RADIUS - 0.05 and q.state == G.AIR and a.quad_out and "bounced off a tree" in _said,
				"into it at %.1f m/s, off it at %.1f; %d times in 8 s (the rotors pushing on); %.2f m from its crown at the nearest" % [
				first.x, first.y, q.trees_hit, nearest])
		q.x = t[0] - to.x * (t[3] + 6.0); q.y = t[1] - to.y * (t[3] + 6.0); q.z = foot + way.z
		q.hdg = atan2(to.x, to.y); q.v = 0.0; q.vz = 0.0; q.knock = Vector3.ZERO
		var seen: PackedFloat32Array = q.obstacles(15.0)
		var k := posmod(roundi(q.hdg / TAU * q.Q_SENSE_WAYS), q.Q_SENSE_WAYS)
		var gap: float = tr.outside(t, foot, Vector3(q.x, q.y, q.z)).w - q.Q_RADIUS
		says("its sensors: the %s 6 m ahead, as far as it is" % kind, seen.size() == q.Q_SENSE_WAYS + 2
				and absf(seen[k] - gap) < 0.05 and gap > 5.0 and gap < 7.0, "%.2f m (%.2f)" % [seen[k], gap])
		if kind == "broadleaf":         # (under its crown, 2 m under it, 3 m from its trunk)
			var under: float = t[5]     # (its crown's lowest: a rounded underside)
			q.x = t[0] - to.x * 3.0; q.y = t[1] - to.y * 3.0; q.z = foot + under - 2.0
			seen = q.obstacles(15.0)
			var over: float = tr.outside(t, foot, Vector3(q.x, q.y, q.z)).w - q.Q_RADIUS
			says("under its crown: over it, as far as it is", absf(seen[q.Q_SENSE_WAYS] - over) < 0.05
					and over > 1.4 and over < 4.0, "%.2f m (%.2f)" % [seen[q.Q_SENSE_WAYS], over])
		q.x = t[0] + 0.3; q.y = t[1]; q.z = foot + t[2] + 10.0; q.v = 0.0; q.vz = 0.0; q.throttle = 0.0
		q.knock = Vector3.ZERO
		nearest = INF
		for i in 6 * 50:                # (sunk onto its top, ↓ held)
			q.step(0.02, 0, 0, 1, false)
			a.tend(0.02)
			nearest = minf(nearest, tr.outside(t, foot, Vector3(q.x, q.y, q.z)).w)
		if kind == "broadleaf":         # (a cone's top is a point: it slides off it, down between the trees)
			says("sunk onto a broadleaf's top: it stays on it, never into it", q.state == G.AIR and nearest > q.Q_RADIUS - 0.05
					and q.z > foot + t[2] - 2.0, "%.1f m over its top, %.2f m from its crown at the nearest" % [
					q.z - foot - t[2], nearest])
		else:
			says("sunk onto a conifer's top: never into it", q.state == G.AIR and nearest > q.Q_RADIUS - 0.05,
					"%.2f m from its crown at the nearest" % nearest)
	var at := Vector2(spot.x - 100.0, spot.y - 40.0)    # (2 m over a slope: the ground rising to it uphill)
	var sl: Vector3 = a.scene.slope_at(at.x, at.y)
	q.x = at.x; q.y = at.y; q.z = a.scene.surface_at(at.x, at.y) + 2.0
	var seen: PackedFloat32Array = q.obstacles(15.0)
	var up := posmod(roundi(atan2(sl.x, sl.y) / TAU * q.Q_SENSE_WAYS), q.Q_SENSE_WAYS)
	@warning_ignore("integer_division")
	var down: int = (up + q.Q_SENSE_WAYS / 2) % q.Q_SENSE_WAYS
	var flat_far := 1.5 / tan(deg_to_rad(sl.z))         # (as far as a plane slope would rise 1.5 m)
	says("2 m over a slope (%d degrees): the ground in its way uphill, not downhill" % roundi(sl.z), seen[up] < 15.0
			and seen[up] > 0.3 * flat_far and seen[up] < 3.0 * flat_far and seen[down] > seen[up],
			"uphill %.1f m (a plane slope: %.1f), downhill %.1f" % [seen[up], flat_far, seen[down]])
	a.refresh()
	c._sensed_at = -1.0
	a.refresh()
	var shown: PackedFloat32Array = c.obstacles
	a._reset(true)
	a.refresh()
	says("the cockpit's bars: the quadcopter's sensors read, none flying the glider", shown.size() == q.Q_SENSE_WAYS + 2
			and shown[up] < 15.0 and c.obstacles.is_empty())
	a._reset(false)


## Among the trees found, the tallest of a kind with a way to it clear of the others (from one of 8 sides, level, at
## its crown's widest): the way (x, y), the height over its foot, its record.
func clear_way(tr: Object, found: PackedInt32Array, conifer: bool) -> Vector4:
	var kinds: Array = []
	for id in found:
		var u: PackedFloat32Array = tr.tree(id)
		if (int(u[4]) == 1) == conifer and int(u[4]) != 2:
			kinds.append(Vector2(-u[2], id))
	kinds.sort()
	for k: Vector2 in kinds:
		var t: PackedFloat32Array = tr.tree(int(k.y))
		var foot: float = game.scene.surface_at(t[0], t[1])
		var up: float = t[5] + (0.2 * (t[2] - t[5]) if conifer else 0.5 * (t[2] - t[5]))   # (its crown's widest)
		for side in 8:
			var to := Vector2(sin(side * PI / 4.0), cos(side * PI / 4.0))
			var clear := true
			for step in 50:             # (from 20 m out to its crown's edge)
				var at := Vector2(t[0], t[1]) - to * (t[3] + 0.5 + 20.0 * (1.0 - step / 50.0))
				for id in tr.near(at.x, at.y, 2.0):
					if id != int(k.y):
						var o: PackedFloat32Array = tr.tree(id)
						if tr.outside(o, game.scene.surface_at(o[0], o[1]), Vector3(at.x, at.y, foot + up)).w < 2.0:
							clear = false
				if not clear:
					break
			if clear:
				return Vector4(to.x, to.y, up, k.y)
	return Vector4(1.0, 0.0, 10.0, found[0])


func finish() -> void:
	print("the quadcopter: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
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
