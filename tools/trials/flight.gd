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
	check("lifts off after", t, 5.5, 7.0, "s")
	check("its roll", Vector2(g.x - x0, g.y - y0).length(), 50.0, 75.0, "m")
	var z0: float = g.z
	run(g, 60.0, 1)
	check("climb over the next minute", (g.z - z0) / 60.0, 13.5, 14.8, "m/s")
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

	print("high: started at %d m" % roundi(game.START_ALT) + ", flown free (as an airplane); PgUp, PgDn only a debug hand")
	g.start_alt = game.START_ALT
	game._reset(true)
	check("in the air at", g.z, game.START_ALT - 1.0, game.START_ALT + 1.0, "m")
	says("flown free: no height held", not g.lifting() and not ("hold_alt" in g) and not game.has_method("_hold_toggle"))
	run(g, 60.0, 0, 1, 0)
	check("a minute circling, the engine off: gliding down", game.START_ALT - g.z, 30.0, 150.0, "m")
	z0 = g.z
	var highest: float = g.z
	for i in 50 * 10:
		g.step_aim(0.02, 0, g.hdg, deg_to_rad(40.0), false)   # (the aim high, ahead)
		highest = maxf(highest, g.z)
	check("flown by the mouse, aimed 40 degrees up, the engine off: it climbs, its speed traded (10 s)", highest - z0,
			8.0, 60.0, "m")
	z0 = g.z
	run(g, 60.0, 1)
	check("the engine full a minute: it climbs", g.z - z0, 700.0, 950.0, "m")
	z0 = g.z
	for i in 50 * 30:
		g.step_aim(0.02, 0, g.hdg, deg_to_rad(-30.0), false)   # (aimed down, the engine still full)
	check("aimed 30 degrees down, the engine full: it goes down (30 s)", z0 - g.z, 300.0, 2000.0, "m")
	check("never past its never-exceed", g.v, 0.0, G.V_NE, "m/s")
	g.throttle = 0.0                    # (X: the engine off)
	var to: float = snappedf(g.z, 500.0) + 500.0
	game._lift_by(1)
	check("PgUp (debug): taken to", g.lift_to, to, to, "m")
	t = 0.0
	while g.lifting() and t < 60.0:
		g.step(0.02, 0, 0, 0, false)
		t += 0.02
	check("there in", t, 3.0, 12.0, "s")
	check("at", g.z, to - 1.0, to + 1.0, "m")
	says("then flown free again", not g.lifting())
	run(g, 30.0)
	check("then gliding down from there, as a glider (30 s; fast after the dive)", to - g.z, 10.0, 150.0, "m")
	to = snappedf(g.z, 500.0) - 2000.0
	for n in 4:
		game._lift_by(-1)
	check("PgDn four times: taken to", g.lift_to, to, to, "m")
	t = 0.0
	var fastest := 0.0
	var steepest := 0.0
	while g.lifting() and t < 120.0:
		g.step(0.02, 0, 0, 0, false)
		fastest = minf(fastest, g.vz)
		steepest = maxf(steepest, absf(rad_to_deg(g.path)))
		t += 0.02
	check("2000 m down in", t, 12.0, 40.0, "s")
	check("at most", -fastest, 100.0, 150.5, "m/s")
	check("its path level on the way", steepest, 0.0, 0.5, "degrees")
	says("then flown free again", not g.lifting() and absf(g.z - to) < 1.0)
	for n in 30:
		game._lift_by(-1)
	check("never taken lower than 200 m over the ground", g.lift_to - sc.ground_at(g.x, g.y), 199.0, 201.0, "m")

	print("two kinds only: the main drone flies (no point of her own); the map from before; a quadcopter")
	game._reset(true)
	var look: Vector3 = game.ridge_top
	var start: Vector4 = game._start
	says("in the air at the start, %d m up, flying north, flown free" % roundi(game.START_ALT), g.state == G.AIR
			and absf(g.z - game.START_ALT) < 1.0
			and Vector2(g.x - start.x, g.y - start.y).length() < 1.0 and absf(wrapf(g.hdg, -PI, PI)) < 0.01
			and not g.lifting())
	check("the ridge's top (the highest the finest render shows)", look.z, 2150.0, 2240.0, "m")
	check("the start south of it by", look.y - start.y, 3500.0, 7500.0, "m")
	check("on the line the map's camera looks along (down)", rad_to_deg(atan2(game.START_ALT - look.z, look.y - start.y)), 34.9, 35.1, "degrees")
	says("no point of her own, no P", not ("on_station" in game) and not game.has_method("_to_station")
			and not ("station" in game.rts_map) and not ("lens_on" in game.cockpit))
	says("the map: the map from before, following her", game.rts_map.caption.size() == 2
			and "MAP FROM BEFORE" in game.rts_map.caption[0] and game.rts_map.follow, " / ".join(game.rts_map.caption))
	var c: Object = game.cockpit
	game.refresh()
	says("her window: the live view", c._view.visible and c.sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	var north0: float = g.y
	for i in 50 * 120:
		game.glider.step(0.02, 0, 0, 0, false)
	check("two minutes by herself: flown on north", g.y - north0, 2500.0, 6000.0, "m")
	check("gliding down meanwhile, as a glider (no height held)", game.START_ALT - g.z, 50.0, 150.0, "m")
	game._launch_quad()
	says("a quadcopter out: flown, she circles over it", game.glider == game.quad and game.quad_out)
	game._lose_quad("a trial")
	says("the quadcopter gone: hers again", game.glider == g)

	print("the mother never into the fog (Adrian, 12 Dec; the bible): as in the game, her floor over its top")
	var c2: Object = game.cockpit
	g.floor_at = c2.fog_top_at
	game._reset(true)
	var over := INF
	var fell := 0.0
	for i in 50 * 240:                  # (aimed 30 degrees down, the engine full: four minutes)
		g.step_aim(0.02, 1, g.hdg, deg_to_rad(-30.0), false)
		over = minf(over, g.z - c2.fog_top_at(g.x, g.y))
		fell = maxf(fell, game.START_ALT - g.z)
	check("dived four minutes: down onto it", fell, 2000.0, 4000.0, "m")
	check("never nearer its top than", over, G.FLOOR_OVER - 0.5, INF, "m")
	says("said so", "stays over the sea of clouds" in last[0], last[0])
	z0 = g.z
	for i in 50 * 20:
		g.step_aim(0.02, 1, g.hdg, deg_to_rad(30.0), false)
	check("then aimed up: it climbs off it (20 s)", g.z - z0, 50.0, 1000.0, "m")
	for n in 30:
		game._lift_by(-1)
	check("PgDn (debug) never takes her under it either", g.lift_to - g.floor_z(), -0.5, 0.5, "m")
	var key_r := InputEventKey.new()
	key_r.keycode = KEY_R
	key_r.pressed = true
	game._unhandled_key_input(key_r)
	says("R in the game: back to the start in the air, not the strip (it is under the fog)", g.state == G.AIR
			and absf(g.z - game.START_ALT) < 1.0)
	g.floor_at = Callable()
	g.start_alt = 0.0
	game._reset(false)
	says("R: the strip", g.state == G.GROUND)

	print("the ground at 2 m where Blender drew it: on the ridge, under the wheels, round the eye")
	says("the scene has it", not sc.fine.is_empty(), "%d tiles of %d m" % [sc.fine.get("tiles", []).size(),
			roundi(sc.fine_tile * sc.fine_cell)])
	var top := -INF
	var most := 0.0
	var mean := 0.0
	var n := 0
	for dy in range(-300, 301, 10):
		for dx in range(-300, 301, 10):
			var f: float = sc.fine_at(look.x + dx, look.y + dy)
			if f < 0.0:
				continue
			var off: float = absf(f - sc.ground_at(look.x + dx, look.y + dy))
			top = maxf(top, f)
			most = maxf(most, off)
			mean += off
			n += 1
	says("all round the ridge's top", n == 61 * 61, "%d of %d points" % [n, 61 * 61])
	check("its summit at 2 m", top, 2150.0, 2260.0, "m")
	check("the 2 m ground off the 20 m one: at most", most, 5.0, 80.0, "m")
	check("on the mean", mean / maxf(n, 1), 0.3, 6.0, "m")
	check("on the strip it is the game's own", absf(sc.surface_at(st.x, st.y) - sc.ground_at(st.x, st.y)), 0.0, 0.3, "m")
	check("the glider on the strip stands on it", g.z - sc.surface_at(g.x, g.y), G.GEAR_M - 0.01, G.GEAR_M + 0.01, "m")
	g.x = look.x; g.y = look.y - 150.0   # (in the fog's top, 9 m in: both worlds drawn; over it, the land is not)
	g.z = c.fog_top_at(g.x, g.y) - 10.0
	game.refresh()
	var sq: Vector3 = c.fine_square()
	says("the cockpit draws it round the eye (the painted 3D)", sq.z > 900.0 and g.x > sq.x + 300.0
			and g.x < sq.x + sq.z - 300.0 and g.y < sq.y - 300.0 and g.y > sq.y - sq.z + 300.0
			and c._fine.material_override == c._fine_painted and c._fine_mesh.w == 1, "%d m across" % roundi(sq.z))
	var core := Vector3(sc.g_x0 + c._fine_core_at.x * sc.fine_cell, sc.g_y1 - c._fine_core_at.y * sc.fine_cell,
			(c.FINE_CORE - 1) * sc.fine_cell)
	says("at 2 m nearest it, at 4 m beyond", c._fine_core.visible and core.z > 450.0 and g.x > core.x + 150.0
			and g.x < core.x + core.z - 150.0 and g.y < core.y - 150.0 and g.y > core.y - core.z + 150.0
			and core.x >= sq.x + 100.0 and core.x + core.z <= sq.x + sq.z - 100.0 and core.y <= sq.y - 100.0
			and core.y - core.z >= sq.y - sq.z + 100.0, "the core %d m across" % roundi(core.z))
	var win: Vector2i = c._fine_win
	var there := 0
	var ahead := 0
	for r in range(-1, c.FINE_WIN + 1):
		for q in range(-1, c.FINE_WIN + 1):
			var key := Vector2i(win.y + r, win.x + q)
			if sc._fine_there.has(key):
				there += 1
				ahead += 1 if sc._fine_read.has(key) or sc._fine_asked.has(key) else 0
	says("the tiles round it read ahead, on other threads", there > 9 and ahead == there, "%d of %d" % [ahead, there])
	var west: float = g.x
	for step in 40:
		g.x = west + 20.0 * (step + 1)
		g.z = c.fog_top_at(g.x, g.y) - 10.0
		game.refresh()
		OS.delay_msec(5)
	sq = c.fine_square()
	says("800 m on, it has come along", g.x > sq.x + 300.0 and g.x < sq.x + sq.z - 300.0 and sc._fine_asked.size() < 25,
			"%d m in from its west edge" % roundi(g.x - sq.x))
	g.x = west
	game.refresh()
	c.set_lidar(true)
	game.refresh()
	says("and in the LiDAR's own (its window), meeting the whole surface", c.fine_square().z > 900.0
			and c._fine_l != null and c._fine_l.visible and c._fine_l.material_override == c.lidar.fine_material
			and c._fine.material_override != c.lidar.fine_material)
	c.set_lidar(false)
	game._reset(false)

	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d OFF" % bad))
	game.get_tree().quit(1 if bad > 0 else 0)
