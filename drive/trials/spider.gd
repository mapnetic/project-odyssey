extends Node
## The walking machine, tried: --headless --path drive --fixed-fps 60 res://trials/spider.tscn (exit code: what went wrong)

var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


## walks from `at` toward `to` for so many seconds; what happened on the way
func go(at: Vector2, to: Vector2, sec: float, hold_yaw := false) -> Dictionary:
	var s = g.spider
	g.pos = at
	g.yaw = (to - at).angle()
	s.round_at = Vector2.INF
	s.put()
	at = g.pos
	var r := {"far": 0.0, "in": 0, "slip": 0.0, "near": INF, "hits": s.told.hits, "way": 0.0, "steps": s.told.steps, "fence": 0, "low": INF, "nowhere": s.told.nowhere, "over": 0, "through": 0}
	var was := []
	for l in s.legs: was.append([l.foot, l.t])
	key(KEY_W, true)
	for k in int(sec * Engine.physics_ticks_per_second):
		if not hold_yaw: key(KEY_A, wrapf((to - g.pos).angle() - g.yaw, -PI, PI) > 0.05); key(KEY_D, wrapf((to - g.pos).angle() - g.yaw, -PI, PI) < -0.05)
		var p0: Vector2 = g.pos
		await get_tree().physics_frame
		r.way += p0.distance_to(g.pos)
		if g.place.free_at(g.pos) < 0.3: r.fence += 1
		r.low = minf(r.low, s.z - g.place.z_at(g.pos))
		for i in 8:
			var l: Dictionary = s.legs[i]
			var f := Vector2(l.foot.x, l.foot.y)
			var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
			r.far = maxf(r.far, Vector3(f.x - hip.x, f.y - hip.y, l.foot.z - s.z).length())
			if l.t < 0.0 and was[i][1] < 0.0: r.slip = maxf(r.slip, (l.foot as Vector3).distance_to(was[i][0]))
			if l.t < 0.0:
				for h: int in s.round_[0]:
					if s._wall(h, f)[0] < 0.0: r.in += 1
			if k % 10 == 0:                                  # (does a leg, as it is drawn, go through a house?)
				var a := Vector3(hip.x, hip.y, s.z)
				var kn: Vector3 = s._knee(a, l.foot, Vector3(0, 0, 1))
				for h: int in s.round_[0]:
					for t: float in [0.2, 0.4, 0.6, 0.8]:
						var q := (l.foot as Vector3).lerp(kn, t)
						if q.z < s._top(h) - 0.5 and s._wall(h, Vector2(q.x, q.y))[0] < -0.2: r.through += 1
			was[i] = [l.foot, l.t]
		for h: int in s.round_[0]: if s._wall(h, g.pos)[0] < 0.0: r.over += 1; r.near = minf(r.near, s.z - s.UNDER - s._top(h))
		if g.pos.distance_to(to) < 5.0: break
	for k in [KEY_W, KEY_A, KEY_D]: key(k, false)
	for k in 60: await get_tree().physics_frame
	r.hits = s.told.hits - r.hits; r.steps = s.told.steps - r.steps; r.nowhere = s.told.nowhere - r.nowhere
	r.left = g.pos.distance_to(to)
	return r


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	if g.spider: g.spider.crates.fill(1)                      # (lightly laden)
	var s = g.spider
	say(g.walks and s != null and s.node.visible and not g.body.visible, "it is the spider, the truck is not seen")
	var reach: float = (s.Mesh_.A + s.Mesh_.LOW) * s.K
	var MEADOW := Vector2.ZERO                               # 90 m with nothing on it, not steep
	var flat := INF
	for y in range(-700, 300, 20):
		for x in range(-500, 500, 20):
			var p := Vector2(x, y)
			var sl: float = absf(g.place.z_at(p) - g.place.z_at(p + Vector2(70, 0)))
			if sl < flat:
				var a: Array = s._near(p + Vector2(20, 0), 25.0)
				var b: Array = s._near(p + Vector2(55, 0), 25.0)
				if a[0].is_empty() and a[1].is_empty() and b[0].is_empty() and b[1].is_empty(): flat = sl; MEADOW = p
	print("meadow ", MEADOW, " wood, slope below")
	var r := await go(MEADOW, MEADOW + Vector2(70, 0), 25.0)
	print(r)
	say(r.left < 6.0 and r.steps > 16, "over the meadow: %d m, %d steps" % [r.way, r.steps])
	say(r.slip < 0.001, "a foot that stands does not slip")
	say(r.far < reach, "no leg longer than it is (%.1f of %.1f m)" % [r.far, reach])
	r = await go(Vector2(60, -260), Vector2(150, -262), 40.0)
	print(r)
	say(r.in == 0 and r.left < 6.0, "among the houses: no foot in one, legs through one %d times, %d hits" % [r.through, r.hits])
	say(r.far < reach, "legs %.1f m at most" % r.far)
	r = await go(Vector2(131, -235), Vector2(125, -320), 40.0)
	print(r)
	say(r.over > 0 and r.near > 0.0 and r.hits == 0 and r.in == 0 and r.left < 6.0, "over the houses: its belly %.1f m over a ridge, legs through one %d times" % [r.near, r.through])
	var tall := 0                                            # the tallest house there is
	for i in s.homes.size() / 6:
		if s.homes[i * 6 + 5] > s.homes[tall * 6 + 5] and absf(s.homes[i * 6]) < 2500.0 and absf(s.homes[i * 6 + 1]) < 2500.0: tall = i
	var c_ := Vector2(s.homes[tall * 6], s.homes[tall * 6 + 1])
	r = await go(c_ - Vector2(45, 0), c_ + Vector2(45, 0), 40.0)
	print(c_, r)
	say(r.over > 0 and r.hits == 0 and r.in == 0 and r.left < 6.0, "over the tallest house, %.1f m: %.1f m over its ridge, legs through one %d times" % [s.homes[tall * 6 + 5], r.near, r.through])
	var wood := Vector2.INF                                  # the thickest wood within 600 m
	var most := 0
	for t: Vector2i in s.tiles:
		var c: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * s.side
		if c.distance_to(g.pos) < 700.0 and s.tiles[t][1] - s.tiles[t][0] > most:
			most = s.tiles[t][1] - s.tiles[t][0]
			wood = c
	r = await go(wood - Vector2(30, 0), wood + Vector2(50, 0), 40.0)
	print(most, " trees in its square ", r)
	say(r.far < reach and r.left < 6.0, "through the thickest wood: %d m, %.0f m short of 80, legs %.1f m" % [r.way, r.left, r.far])
	var steep := Vector2.ZERO
	var up := 0.0
	for y in range(-900, 900, 20):
		for x in range(-900, 900, 20):
			var p := Vector2(x, y)
			var sl: float = g.place.slope_at(p).length()
			if sl > up and sl < 0.8:
				s.round_at = Vector2.INF
				var a: Array = s._near(p, 25.0)
				if a[0].is_empty() and a[1].is_empty(): up = sl; steep = p
	r = await go(steep, steep + (g.place.slope_at(steep) as Vector2).normalized() * 40.0, 25.0)
	print(steep, r)
	say(r.way > 10.0 and r.far < reach and r.low > 6.0, "up a slope of %d%%: %d m, the hull %.1f m over it" % [up * 100, r.way, r.low])
	# on steep rock a foot slips now and then, and looks for a better place; on a meadow none does (Adrian, 31 Dec 2026)
	var had: Dictionary = s.told.duplicate()
	r = await go(Vector2(181, 1531), Vector2(150, 1500), 25.0)
	print(r)
	say(s.told.slips > had.slips and s.told.tries > had.tries and s.told.probes > had.probes and r.way > 10.0 and r.far < reach,
		"on steep rock: %d slips, %d other places tried, %d felt first, in %d steps; %d m, legs %.1f m" % [s.told.slips - had.slips, s.told.tries - had.tries, s.told.probes - had.probes, r.steps, r.way, r.far])
	had = s.told.duplicate()
	r = await go(MEADOW, MEADOW + Vector2(70, 0), 12.0)
	say(s.told.slips == had.slips and s.told.probes == had.probes, "on the meadow none slips")
	for i in 960: await get_tree().physics_frame              # (its last steps after the walk: up to all eight feet)
	had = s.told.duplicate()
	for i in 1500:
		await get_tree().physics_frame
		if OS.has_environment("SEE") and i % 60 == 0: print(i, " ", s.told.steps, " ", s.legs.map(func(l): return snappedf(l.get("off", 0.0), 0.1)), " ", s.speed)
	say(s.told.steps - had.steps in [1, 2, 3], "standing still %d s it shifts a foot %d times" % [1500 / Engine.physics_ticks_per_second, s.told.steps - had.steps])
	g._walks(false)
	say(not g.walks and g.body.visible and not s.node.visible, "the truck can still be had")
	g._walks(true)
	for i in 5: await get_tree().process_frame
	g.pos = Vector2(150, -262); g.spider.put()
	var t := 0
	var top := 0
	for i in 600:
		var a := Time.get_ticks_usec()
		g.spider.step(1.0 / 120.0, 1.0, 0.0, 0.3, false)
		var b := Time.get_ticks_usec() - a
		t += b; top = maxi(top, b)
	var c := Time.get_ticks_usec()
	for i in 100: g.spider.draw()
	print("a step of the machine: %.2f ms, at most %.1f; its drawing asked: %.2f ms" % [t / 600000.0, top / 1000.0, (Time.get_ticks_usec() - c) / 100000.0])
	# its tips go a little into a meadow, not into rock nor a road (Adrian, 30 Dec 2026)
	for q: Array in [["a meadow", Vector2(40, -335), true], ["rock", Vector2(181, 1531), false]]:
		await go(q[1], q[1] + Vector2(12, 0), 1.5)
		var least := INF
		var deepest := 0.0
		for l: Dictionary in g.spider.legs:
			if l.t >= 0.0: continue                          # (in the air)
			if g.place.surface_at(Vector2(l.foot.x, l.foot.y)) != 0:
				say(l["in"] < 0.01, "a foot on a road does not go in: %.2f m" % l["in"])
				continue
			least = minf(least, l["in"])
			deepest = maxf(deepest, l["in"])
		say(least > 0.6 if q[2] else deepest < 0.05, "%s: its tips are %.2f..%.2f m in" % [q[0], least, deepest])
	print("bad: ", bad)
	get_tree().quit(bad)
