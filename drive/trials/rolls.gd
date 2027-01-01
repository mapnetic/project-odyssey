extends Node
## The walking machine's wheels, tried: --headless --path drive --fixed-fps 60 res://trials/rolls.tscn (exit code: what went wrong)

var bad := 0
var g: Node
var s: RefCounted


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func wait(sec: float) -> void:
	for k in int(sec * Engine.physics_ticks_per_second): await get_tree().physics_frame


func q() -> void:
	key(KEY_Q, true); await get_tree().process_frame; await get_tree().process_frame; key(KEY_Q, false)


func put(at: Vector2, to: Vector2) -> void:
	g.pos = at
	g.yaw = (to - at).angle()
	s.round_at = Vector2.INF
	s.put()
	for i in 8: await get_tree().process_frame


## along these points by the keys alone; the greatest speed, how far from them
func way(pts: PackedVector2Array, sec: float) -> Dictionary:
	var r := {"top": 0.0, "off": 0.0, "low": INF, "high": 0.0, "bad": 0}
	var i := 0
	key(KEY_W, true)
	for k in int(sec * Engine.physics_ticks_per_second):
		while i < pts.size() and pts[i].distance_to(g.pos) < 10.0 + absf(s.speed) * 0.4: i += 1
		if i >= pts.size(): break
		var o := wrapf((pts[i] - g.pos).angle() - g.yaw, -PI, PI)
		key(KEY_A, o > 0.04); key(KEY_D, o < -0.04)
		key(KEY_W, s.speed < (14.0 if absf(o) < 0.12 else 6.0)); key(KEY_S, s.speed > 7.0 and absf(o) > 0.25)
		await get_tree().physics_frame
		r.top = maxf(r.top, s.speed)
		var h: float = s.z - g.place.z_at(g.pos)
		r.low = minf(r.low, h); r.high = maxf(r.high, h)
		if i > 0: r.off = maxf(r.off, Geometry2D.get_closest_point_to_segment(g.pos, pts[i - 1], pts[i]).distance_to(g.pos))
		if k % 1200 == 0: print("  ", g.pos.round(), " %.1f m/s, point %d, %.1f m off, turned %.2f, slope %.2f, hits %d" % [s.speed, i, r.off, o, s.rolls._plane().y, s.rolls.told.hits])
		if not is_finite(s.z) or not g.pos.is_finite(): r.bad += 1
	for k in [KEY_W, KEY_A, KEY_D, KEY_S]: key(k, false)
	r.left = pts.size() - i
	return r


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	for i in 20: await get_tree().process_frame
	if g.spider: g.spider.crates.fill(1)                      # (lightly laden)
	s = g.spider
	g.place.wood.stand(false)                                # (wheels on open ground; the forest: trials/wood.gd)
	var w = s.rolls
	var field := Vector2.INF                                 # room and a gentle slope for 90 m eastward; how much of the map would do for coming down
	var ok_ := 0
	var all := 0
	var why := {}
	for y in range(-900, 300, 40):
		for x in range(-600, 900, 40):
			g.pos = Vector2(x, y); g.yaw = 0.0; s.round_at = Vector2.INF
			all += 1
			var no: String = w.room()
			why[no] = why.get(no, 0) + 1
			if no != "": continue
			ok_ += 1
			if field == Vector2.INF and absf(w._plane().y) < 0.08:
				var free := true
				for k in range(1, 8):
					g.pos = Vector2(x + k * 14, y)
					var pl: Vector3 = w._plane()
					free = free and w._touches(1.0).is_empty() and Vector2(pl.y, pl.z).length() < 0.2
				if free: field = Vector2(x, y)
	print("field ", field, " places to come down: ", ok_, " of ", all, " ", why)
	await put(field, field + Vector2(70, 0))
	var at: Vector2 = g.pos
	key(KEY_W, true)
	await wait(2.0)
	await q()                                                # (walking: it stops by itself first)
	key(KEY_W, false)
	var n := 0.0
	while not w.down() and n < 12.0:
		await wait(0.1)
		n += 0.1
	say(w.down(), "asked while it walks: it stops and is on its wheels after %.1f s %s" % [n, w.said])
	await wait(1.5)
	var h: float = s.z - g.place.z_at(g.pos)
	say(absf(h - w.HIGH) < 0.6 and absf(s.vz) < 0.05 and absf(s.speed) < 0.01, "it stands: its hull %.2f m up, still" % h)
	g.spider.draw()
	var low := INF                                           # (nothing of the folded legs in the ground, none far out)
	var back: Transform3D = s.hull.transform.affine_inverse()        # (across the machine, not the ground: it leans with the slope)
	var out := 0.0
	for l: Array in s.drawn:
		for p: Vector3 in l:
			var on := Vector2(p.x + g.org.x, -p.z + g.org.y)
			low = minf(low, p.y + g.org.z - g.place.z_at(on))
			out = maxf(out, (absf((back * p).z) + 0.11) * w.K)           # (0.11: half a knee)
	var hull := 0.0
	for m: MeshInstance3D in s.hull.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		var box: AABB = m.transform * m.mesh.get_aabb()
		hull = maxf(hull, maxf(-box.position.z, box.end.z) * w.K)
	var wheels: float = w.OUT.x * w.K + 0.65
	say(low > 1.0 and out < 5.0 and hull < 5.0 and wheels < 5.0, "its legs folded: %.1f m over the ground; its width: legs %.2f m, hull %.2f, wheels %.2f" % [low, out * 2, hull * 2, wheels * 2])
	at = g.pos
	key(KEY_W, true); await wait(5.0); key(KEY_W, false)
	say(s.speed > 9.5, "over the meadow: %d km/h after 5 s, %d m" % [s.speed * 3.6, at.distance_to(g.pos)])
	key(KEY_S, true); await wait(1.6); key(KEY_S, false)
	say(s.speed < 3.0, "it brakes: %.1f m/s after 1.6 s" % s.speed)
	await wait(1.5)
	await q(); await wait(6.0)
	h = s.z - g.place.z_at(g.pos)
	say(w.up() and h > 11.0, "back on its legs, %.1f m up" % h)
	# along a road
	var lp: PackedVector2Array = g.place.loop
	var on := 0
	for i in lp.size(): if lp[i].distance_to(Vector2(150, -290)) < lp[on].distance_to(Vector2(150, -290)): on = i
	var pts := PackedVector2Array()
	for i in range(0, 700, 5): pts.append(lp[(on + i) % lp.size()])
	w.want = true; w.t = w.TAKES
	await put(pts[0], pts[2])
	var was: int = w.told.hits
	w.told.off = 0.0
	g.place.lose(false)
	var r := await way(pts, 90.0)
	g.place.lose(true)
	g.place.done.clear()
	print(r, w.told)
	var there := func() -> int:                              # (of the way's points, those with a road to drive on)
		var n_ := 0
		for i in 40: n_ += int(g.place.state_at(pts[i]) == 3)
		return n_
	say(there.call() == 0, "the old road is gone: %d of 40 points" % there.call())
	await put(pts[0], pts[2])
	r = await way(pts.slice(0, 40), 60.0)
	say(there.call() == 0, "the machine itself mends nothing: %d of 40 points" % there.call())
	var slow: float = r.top
	for i in 40: g.place.mark(pts[i], 5.0, 0)                # (as its round drones would: trials/balls.gd)
	g.freight = 0
	await put(pts[0], pts[2])
	r = await way(pts.slice(0, 40), 60.0)
	say(r.top > slow + 1.5, "and faster on it: %d km/h at most, %d before (these keys hold it at 50)" % [r.top * 3.6, slow * 3.6])
	say(r.left < 60 and r.bad == 0 and r.top > 12.0, "along the road through the village by the keys: %d points of 140 left, %d km/h at most, %d hits, the ground under a wheel %.1f m off at most" % [r.left, r.top * 3.6, w.told.hits - was, w.told.off])
	# into a house, into a wood
	for case: String in ["house", "wood"]:
		var to := Vector2.INF
		var from := Vector2.INF
		if case == "house":
			for i in s.homes.size() / 6:
				var c := Vector2(s.homes[i * 6], s.homes[i * 6 + 1])
				if c.distance_to(Vector2(150, -290)) > 600.0 or s.homes[i * 6 + 2] < 5.0: continue
				g.pos = c - Vector2(45, 0); g.yaw = 0.0; s.round_at = Vector2.INF
				if not w._touches(1.0).is_empty(): continue
				g.pos = c - Vector2(28, 0); s.round_at = Vector2.INF
				if w._touches(1.0).is_empty(): to = c; from = c - Vector2(45, 0); break
		else:
			var most := 0
			for k: Vector2i in s.tiles:
				var c: Vector2 = (Vector2(k) + Vector2(0.5, 0.5)) * s.side
				if c.distance_to(Vector2(150, -290)) < 700.0 and s.tiles[k][1] - s.tiles[k][0] > most: most = s.tiles[k][1] - s.tiles[k][0]; to = c; from = c - Vector2(20, 0)
			w.want = false; w.t = 0.0
			await put(to, to + Vector2(9, 0))
			w.said = ""
			await q(); await wait(1.0)
			say(w.up() and w.said != "", "in the thickest wood it does not come down: " + w.said)
			continue
		await put(from, to)
		w.told["in"] = 0.0
		key(KEY_W, true); await wait(6.0); key(KEY_W, false)
		var hit: Array = w._touches(-0.1)
		say(hit.is_empty() and w.told.hits > was, "into a house: stopped or turned aside, %.2f m into it at most, %d hits" % [w.told["in"], w.told.hits - was])
	var steep := Vector2.ZERO
	var up := 0.0
	for y in range(-900, 900, 20):
		for x in range(-900, 900, 20):
			var p := Vector2(x, y)
			var sl: float = g.place.slope_at(p).length()
			if sl > up and sl < 0.8: up = sl; steep = p
	await put(steep, steep + g.place.slope_at(steep))
	w.said = ""
	await q(); await wait(1.0)
	say(w.up() and w.said != "", "on a slope of %d%% neither: %s" % [up * 100, w.said])
	w.want = true; w.t = w.TAKES
	await put(pts[0], pts[2])
	var t := 0
	for i in 600:
		var a := Time.get_ticks_usec()
		s.step(1.0 / 120.0, 0.6, 0.0, 0.3, false)
		t += Time.get_ticks_usec() - a
	print("a step on wheels: %.2f ms" % (t / 600000.0))
	print("bad: ", bad)
	get_tree().quit(bad)
