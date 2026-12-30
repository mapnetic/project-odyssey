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
	var r := {"far": 0.0, "in": 0, "slip": 0.0, "near": INF, "hits": s.told.hits, "way": 0.0, "steps": s.told.steps, "fence": 0, "low": INF, "nowhere": s.told.nowhere}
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
			was[i] = [l.foot, l.t]
		for h: int in s.round_[0]: r.near = minf(r.near, s._wall(h, g.pos)[0])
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
	key(KEY_K, true); key(KEY_K, false)
	for i in 5: await get_tree().process_frame
	var s = g.spider
	say(g.walks and s != null and s.node.visible and not g.body.visible, "K: the spider, the truck is not seen")
	var reach: float = s.Mesh_.A + s.Mesh_.LOW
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
	say(r.left < 6.0 and r.steps > 60, "over the meadow: %d m, %d steps" % [r.way, r.steps])
	say(r.slip < 0.001, "a foot that stands does not slip")
	say(r.far < reach, "no leg longer than it is (%.1f of %.1f m)" % [r.far, reach])
	r = await go(Vector2(60, -260), Vector2(150, -262), 40.0)
	print(r)
	say(r.fence > 0 and r.in == 0, "among the houses and over the fences: no foot in a house, %d hits, hull no nearer than %.1f m to a wall" % [r.hits, r.near])
	say(r.far < reach, "legs %.1f m at most" % r.far)
	var n: int = s.hurt.size()
	r = await go(Vector2(131, -250), Vector2(131, -276), 8.0, true)
	print(r)
	say(s.hurt.size() > n and s.tell.text != "", "straight into a house: %s" % s.tell.text)
	say(r.near > 1.0 and r.in == 0, "and it stays outside (%.1f m from its wall)" % r.near)
	var wood := Vector2.INF                                  # the thickest wood within 600 m
	var most := 0
	for t: Vector2i in s.tiles:
		var c: Vector2 = (Vector2(t) + Vector2(0.5, 0.5)) * s.side
		if c.distance_to(g.pos) < 700.0 and s.tiles[t][1] - s.tiles[t][0] > most:
			most = s.tiles[t][1] - s.tiles[t][0]
			wood = c
	var from := wood
	for k in 400:                                            # (from where there is room for it)
		var p := wood + Vector2.from_angle(k * 2.4) * sqrt(k) * 1.5
		var free := INF
		for t: int in s._near(p, 8.0)[1]:
			var o := Vector2(s.trees[t * 3], s.trees[t * 3 + 1]) - p
			free = minf(free, Vector2(maxf(absf(o.x) - 1.9, 0.0), o.y).length())
		if free > 2.4:
			from = p
			break
	r = await go(from, from + Vector2(60, 0), 40.0)
	print(most, " trees in its square ", r)
	say(r.far < reach and r.way > 5.0, "in the thickest wood: %d m in 40 s, %.0f m short of 60" % [r.way, r.left])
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
	say(r.way > 10.0 and r.far < reach and r.low > 1.5, "up a slope of %d%%: %d m, the hull %.1f m over it" % [up * 100, r.way, r.low])
	key(KEY_K, true); key(KEY_K, false)
	for i in 5: await get_tree().process_frame
	say(not g.walks and g.body.visible and not s.node.visible, "K: the truck again")
	key(KEY_K, true); key(KEY_K, false)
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
	print("bad: ", bad)
	get_tree().quit(bad)
