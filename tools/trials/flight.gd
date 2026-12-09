extends RefCounted
## A trial of the flight itself, without hands and without waiting: the glider flown step by step through take-off,
## glide, turn, fuel, the air, landing and the crashes; each number against what it should be. It prints the lines,
## then quits (exit code 1 when something is off).
##   godot --headless --path godot -- --trial <this file's full path>

var bad := 0


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.2f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func run(g: Object, seconds: float, throttle := 0, turn := 0, nose := 0, brake := false) -> void:
	for i in roundi(seconds * 50.0):
		g.step(0.02, throttle, turn, nose, brake)


func start(game: Node) -> void:
	var g: Object = game.glider
	var sc: Object = game.scene
	var st: Dictionary = sc.strip
	var h := deg_to_rad(st.heading)
	var G: Script = g.get_script()
	var last := [""]
	g.said.connect(func(text: String, _keep: bool) -> void: last[0] = text)

	print("take-off from the strip, full throttle")
	game._reset(false)
	var x0: float = g.x
	var y0: float = g.y
	var t := 0.0
	while g.state == G.GROUND and t < 100.0:
		g.step(0.02, 1, 0, 0, false)
		t += 0.02
	check("lifts off after", t, 8.5, 10.5, "s")
	check("its roll", Vector2(g.x - x0, g.y - y0).length(), 85.0, 115.0, "m")
	var z0: float = g.z
	run(g, 60.0, 1)
	check("climb over the next minute", (g.z - z0) / 60.0, 4.0, 4.6, "m/s")
	check("fuel left", g.fuel, 19.5, 19.7, "L")

	print("still air: the polar")
	sc.has_air = false
	for item: Array in [["best glide at 105 km/h", 29.2, 37.0, 39.5], ["at 80 km/h", 22.2, 32.0, 34.5], ["at 180 km/h", 50.0, 22.0, 24.0]]:
		game._reset(true)
		g.z = 3500.0; g.vset = item[1]
		run(g, 30.0)
		z0 = g.z
		var d0: float = g.dist
		run(g, 30.0)
		check(item[0], (g.dist - d0) / (z0 - g.z), item[2], item[3], "to 1")
	game._reset(true)
	g.z = 3500.0; g.vset = 24.0
	run(g, 0.6, 0, 1)
	check("a tap on the arrow banks it", rad_to_deg(g.bank), 20.0, 32.0, "degrees")
	run(g, 5.0)
	check("and it stays banked", rad_to_deg(g.bank), 20.0, 32.0, "degrees")
	run(g, 3.0, 0, 1)
	check("the arrow held: full bank", rad_to_deg(g.bank), 49.9, 50.1, "degrees")
	z0 = g.z
	var h0: float = g.hdg
	run(g, 10.0)
	check("sink in the full turn", (z0 - g.z) / 10.0, 1.2, 1.45, "m/s")
	check("its speed", g.v * 3.6, 82.0, 90.0, "km/h")
	run(g, 3.0, 0, -1)
	check("the other arrow held: it stops level", rad_to_deg(g.bank), -0.01, 0.01, "degrees")
	run(g, 0.5)
	run(g, 0.5, 0, -1)
	check("pressed again: it rolls on", rad_to_deg(g.bank), -26.0, -18.0, "degrees")
	game._reset(true)
	g.z = 3500.0; g.vset = 26.0
	run(g, 10.0, 0, 0, 0, true)
	z0 = g.z
	var d1: float = g.dist
	run(g, 10.0, 0, 0, 0, true)
	check("glide with the airbrakes at 95 km/h", (g.dist - d1) / (z0 - g.z), 10.5, 13.0, "to 1")
	game._reset(true)
	g.z = 3000.0; g.vset = 22.2; g.throttle = 1.0
	t = 0.0
	while g.fuel > 0.0 and t < 4000.0:
		g.step(0.02, 1, 0, 0, false)
		t += 0.02
	check("the tank lasts at full throttle", t / 60.0, 59.9, 60.1, "min")
	run(g, 5.0)
	check("then it sinks as a glider", g.vz, -0.75, -0.6, "m/s")
	sc.has_air = true

	print("the air")
	var near: Dictionary = sc.thermals[0]
	for th: Dictionary in sc.thermals:
		if Vector2(th.x - st.x, th.y - st.y).length() < Vector2(near.x - st.x, near.y - st.y).length():
			near = th
	var a: Vector3 = sc.air_at(near.x, near.y, near.z + 600.0)
	check("the thermal nearest the strip, in its core", a.x + a.y + a.z, near.w - 0.1, near.w + 0.1, "m/s")
	a = sc.air_at(near.x + 1200.0, near.y, near.z + 600.0)
	check("1200 m beside it", a.x + a.z, -0.31, -0.25, "m/s")
	a = sc.air_at(near.x, near.y, near.top + 10.0)
	check("over its top", a.x, 0.0, 0.0, "m/s")
	game._reset(true)
	g.x = near.x; g.y = near.y + 49.0; g.hdg = PI / 2.0; g.z = near.z + 600.0; g.v = 24.0; g.vset = 24.0
	run(g, 1.6, 0, 1)
	z0 = g.z
	run(g, 300.0)
	check("circling in it 5 minutes, the engine off", (g.z - z0) / 300.0, near.w - 1.8, near.w - 1.2, "m/s")
	var best := -9.0
	var worst := 9.0
	var x := -9000.0
	while x <= 9000.0:
		var y := -9000.0
		while y <= 9000.0:
			var w: float = sc.air_at(x, y, sc.ground_at(x, y) + 150.0).y
			best = maxf(best, w)
			worst = minf(worst, w)
			y += 120.0
		x += 120.0
	check("the wind's strongest rise 150 m over a slope", best, 2.5, 3.3, "m/s")
	check("and its strongest fall in a lee", worst, -2.7, -1.9, "m/s")

	print("landing")
	game._reset(true)
	var k: float = st.length / 2.0 + 1000.0
	g.x = st.x + k * sin(h); g.y = st.y + k * cos(h); g.hdg = h + PI
	g.z = sc.ground_at(g.x, g.y) + 100.0; g.v = 26.0; g.vset = 26.0; g.top = g.z
	t = 0.0
	while g.state == G.AIR and t < 300.0:
		g.step(0.02, 0, 0, 0, true)
		t += 0.02
	says("an approach with the airbrakes touches down", g.state == G.GROUND, last[0])
	says("on the strip", sc.on_strip(g.x, g.y, 5.0))
	t = 0.0
	while g.v > 0.4 and t < 100.0:
		g.step(0.02, 0, 0, 0, true)
		t += 0.02
	check("the wheel brake stops it in", t, 4.0, 10.0, "s")
	says("and the flight is summed up", last[0].begins_with("Landed on the strip"), last[0])

	print("crashes")
	game._reset(true)
	g.z = sc.ground_at(g.x, g.y) + 150.0
	t = 0.0
	while g.state == G.AIR and t < 100.0:
		g.step(0.02, 0, 0, 1, false)
		t += 0.02
	says("a dive into the ground: unbroken (for now), stopped on it", g.state == G.GROUND and g.v == 0.0
			and "it met the ground" in last[0] and "Unbroken" in last[0], last[0])
	game._reset(true)
	g.x = st.x; g.y = st.y - 600.0; g.z = sc.ground_at(g.x, g.y) + 25.0; g.v = 24.0; g.vset = 24.0
	t = 0.0
	while g.state == G.AIR and t < 100.0:
		g.step(0.02, 0, 1, 0, false)
		t += 0.02
	says("a wing down on the plain: unbroken, stopped", g.state == G.GROUND and g.v == 0.0 and "a wing" in last[0], last[0])

	print("high: started at 6000 m, holding it; PgUp, PgDn, H")
	g.start_alt = 6000.0
	game._reset(true)
	check("in the air at", g.z, 5999.0, 6001.0, "m")
	says("holding it", g.holding() and g.hold_alt == 6000.0)
	run(g, 60.0, 0, 1, 0)
	check("a minute circling, the engine off: its height", g.z, 5995.0, 6005.0, "m")
	for i in 50 * 30:
		g.step_aim(0.02, 0, g.hdg + 0.3, deg_to_rad(40.0), false)   # (the aim high and to the right)
	check("half a minute flown by the mouse, aimed 40 degrees up: its height", g.z, 5995.0, 6005.0, "m")
	game._hold_by(1)
	check("PgUp: to", g.hold_alt, 6500.0, 6500.0, "m")
	t = 0.0
	var fastest := 0.0
	while absf(g.z - 6500.0) > 2.0 and t < 60.0:
		g.step(0.02, 0, 0, 0, false)
		fastest = maxf(fastest, g.vz)
		t += 0.02
	check("there in", t, 4.0, 10.0, "s")
	run(g, 10.0)
	check("and no further", g.z, 6495.0, 6505.0, "m")
	for n in 4:
		game._hold_by(-1)
	check("PgDn four times: to", g.hold_alt, 4500.0, 4500.0, "m")
	t = 0.0
	fastest = 0.0
	while absf(g.z - 4500.0) > 2.0 and t < 120.0:
		g.step(0.02, 0, 0, 0, false)
		fastest = minf(fastest, g.vz)
		t += 0.02
	check("2000 m down in", t, 12.0, 40.0, "s")
	check("at most", -fastest, 100.0, 150.5, "m/s")
	check("its path level on the way", rad_to_deg(g.path), -0.5, 0.5, "degrees")
	game._hold_toggle()
	says("H: flown free", not g.holding())
	run(g, 30.0)
	check("then gliding down as a glider (30 s)", g.z, 4500.0 - 40.0, 4500.0 - 10.0, "m")
	game._hold_toggle()
	check("H again: held", g.hold_alt, 4400.0, 4500.0, "m")
	for n in 30:
		game._hold_by(-1)
	check("never lower than 200 m over the ground", g.hold_alt - sc.ground_at(g.x, g.y), 199.0, 201.0, "m")
	g.start_alt = 0.0

	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d OFF" % bad))
	game.get_tree().quit(1 if bad > 0 else 0)
