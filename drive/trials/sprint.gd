extends Node
## The machine's sprint, tried: --headless --path drive --fixed-fps 60 res://trials/sprint.tscn (exit code: what went wrong)

var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


## goes from `at` along `way`, asked to run from second a to b, so many seconds
func go(at: Vector2, way: float, a: float, b: float, sec: float) -> Dictionary:
	var s = g.spider
	g.pos = at; g.yaw = way; s.round_at = Vector2.INF; s.put()
	var dt := 1.0 / Engine.physics_ticks_per_second
	var r := {"far": 0.0, "slip": 0.0, "jump": 0.0, "in": 0, "top": 0.0, "on": 0.0, "low": INF, "through": 0, "air": 0, "after": 0.0}
	var was := []
	for l in s.legs: was.append([l.foot, l.t])
	for n in int(sec / dt):
		var t := n * dt
		g.sprints = t >= a and t < b
		s.step(dt, 1.0 if t < b + 3.0 else 0.0, 0.0, 0.0, false)
		var down := 0
		if OS.has_environment("SEE") and n % 30 == 0 and t < 6.0 and g.freight == 0:
			var ls := []
			for q in s.legs: ls.append(roundi(q.get("len", 0.0)))
			print("  %.1f v %.1f k %.1f on %s loose %.2f need-z %.1f z %.1f %s up %.2f want %s" % [t, s.speed, s.run.k, s.run.on, s.loose, s._need() - s.z, s.z - g.place.z_at(g.pos), ls, (g.place.slope_at(g.pos) as Vector2).dot(Vector2.from_angle(g.yaw)), s.run.why()])
		for i in 8:
			var l: Dictionary = s.legs[i]
			var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
			var d_: float = Vector3(l.foot.x - hip.x, l.foot.y - hip.y, l.foot.z - s.z - s.run.bob()).length()
			if d_ > r.far and d_ > 31.0: r.at = [snappedf(t, 0.01), i, l.t >= 0.0, s.run.on, snappedf(s.run.ph, 0.01), snappedf(s.run.k, 0.01), snappedf(s.speed, 0.1), snappedf(s.z - l.foot.z, 0.1)]
			r.far = maxf(r.far, Vector3(l.foot.x - hip.x, l.foot.y - hip.y, l.foot.z - s.z - s.run.bob()).length())
			if l.t < 0.0 and was[i][1] < 0.0: r.slip = maxf(r.slip, (l.foot as Vector3).distance_to(was[i][0]))
			r.jump = maxf(r.jump, (l.foot as Vector3).distance_to(was[i][0]))
			down += int(l.t < 0.0)
			for h: int in s.round_[0]: if l.t < 0.0 and (s._wall(h, Vector2(l.foot.x, l.foot.y))[0] as float) < 0.0: r.in += 1
			was[i] = [l.foot, l.t]
		if s.run.on:
			r.on += dt
			r.air += int(down == 0)
			r.low = minf(r.low, s.z + s.run.bob() - g.place.z_at(g.pos))
			for i: int in [0, 2, 4, 6]: if s.run.hard >= 1.0 and s.legs[i].t < 0.0 and s.legs[i + 1].t < 0.0:
				var d2: float = (s.legs[i].foot as Vector3).distance_to(s.legs[i + 1].foot)
				if d2 > r.get("apart", 0.0): r.apart = d2; r.when = [snappedf(t, 0.01), i, snappedf(s.speed, 0.1), snappedf(s.run.ph, 0.01), s.legs[i].aside, s.legs[i + 1].aside]
		r.top = maxf(r.top, s.speed)
	r.after = s.speed
	r.k = s.run.k
	return r


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	for i in 20: await get_tree().process_frame
	if g.spider: g.spider.crates.fill(1)                      # (lightly laden)
	g.set_physics_process(false)
	var s = g.spider
	var reach: float = (s.Mesh_.A + s.Mesh_.LOW) * s.K
	# the longest run there is on open ground
	var at := Vector2.ZERO
	var way := 0.0
	var best := 0.0
	for y in range(-900, 900, 60):
		for x in range(-900, 900, 60):
			for w in 4:
				var p := Vector2(x, y)
				var n := 0.0
				while n < 420.0:
					g.pos = p + Vector2.from_angle(w * PI / 4.0) * n; g.yaw = w * PI / 4.0; s.speed = 0.0
					s._look()
					if s.run.why() != "": break
					n += 20.0
				n -= 6.0 * absf(g.place.z_at(p) - g.place.z_at(p + Vector2.from_angle(w * PI / 4.0) * n))      # (level, too)
				if n > best: best = n; at = p; way = w * PI / 4.0
	print("a run of ", best, " m from ", at, " to ", at + Vector2.from_angle(way) * best)
	for load_ in 3:
		g.freight = load_
		var r := await go(at, way, 0.5, 9.5, 18.0)
		print(r)
		say(r.on > 5.0 and r.top > s.run.FAST[load_] * 0.85, "load %d: %.0f km/h, %.1f s in a gallop" % [load_, r.top * 3.6, r.on])
		say(r.slip < 0.001 and r.jump < 1.6, "a foot that stands does not slip, none jumps (%.2f m a step at most)" % r.jump)
		say(r.far < reach and r.in == 0, "no leg longer than it is: %.1f of %.1f m" % [r.far, reach])
		say(r.get("apart", 9.0) < 2.5 and (r.air > 0 or load_ == 2), "its feet in pairs, %.1f m apart at most; in the air %d steps" % [r.get("apart", 9.0), r.air])
		say(r.after < 0.5 and r.k == 0.0, "and it stands on eight again")
	g.freight = 0
	var r := await go(Vector2(125, -262), 0.0, 0.2, 4.0, 6.0)
	say(r.on == 0.0 and r.in == 0, "among the houses it does not run: \"%s\"" % s.run.told.why)
	r = await go(Vector2(181, 1531), 0.0, 0.2, 5.0, 7.0)
	say(r.on == 0.0, "nor on rock: \"%s\"" % s.run.told.why)
	var us := Time.get_ticks_usec()
	for i in 1000: s.run.why()
	print("asking if there is room: %.3f ms" % ((Time.get_ticks_usec() - us) / 1e6))
	print("bad: ", bad)
	get_tree().quit(bad)
