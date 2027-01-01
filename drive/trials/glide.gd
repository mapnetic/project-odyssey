extends Node
## Gliding: where it may, how it goes, how it lands.

var g: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "BAD   ", what)
	bad += int(not ok)


func put(p: Vector2, yaw: float) -> void:
	g.pos = p; g.yaw = yaw; g.vel = Vector2.ZERO
	g.spider.round_at = Vector2.INF; g.spider.put()


func fly(p: Vector2, yaw: float, gas: float, brk: float, turn: float) -> Dictionary:
	var s = g.spider
	await get_tree().process_frame
	put(p, yaw)
	for k in 60: s.step(1 / 60.0, 1.0, 0.0, 0.0, false)
	s.glide.change()
	var r := {"why": s.rolls.said if s.glide.now == 0 else "", "jump": 0.0, "far": 0.0, "low": INF, "up": 0.0, "secs": 0.0, "top": 0.0, "ahop": 0.0, "slip": 0.0}
	if s.glide.now == 0: return r
	var was := []
	for l in s.legs: was.append([l.foot, l.t])
	var z: float = s.z
	var flew := false
	var after := 0
	var us := Time.get_ticks_usec()
	for k in 60 * 160:
		s.step(1 / 60.0, gas, brk, turn, false)
		if k % 10 == 0: s.draw()
		flew = flew or s.glide.on()
		r.top = maxf(r.top, s.speed)
		r.up = maxf(r.up, s.glide.height())
		r.ahop = maxf(r.ahop, absf(s.z - z)); z = s.z
		r.low = minf(r.low, s.z - g.place.z_at(g.pos))
		for i in 8:
			var l: Dictionary = s.legs[i]
			var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
			var d := Vector3(l.foot.x - hip.x, l.foot.y - hip.y, l.foot.z - s.z).length()
			if d > r.far: r.far = d; r.when = [k, i, s.glide.now]
			r.jump = maxf(r.jump, (l.foot as Vector3).distance_to(was[i][0]))
			was[i] = [l.foot, l.t]
		if flew and not s.glide.on(): after += 1
		if after > 120: break
	r.secs = s.glide.told.secs
	print("      came down with (height, floor over the ground there, ground there, vz) ", s.glide.told.get("down"), "  ", (Time.get_ticks_usec() - us) / 1000.0 / maxf(r.secs * 60.0, 1.0), " ms a step")
	r.over = after > 120
	r.gone = s.glide.told.far
	r.fell = s.glide.told.fell
	r.at = g.pos
	r.stands = s.legs.all(func(l: Dictionary) -> bool: return absf(l.foot.z - g.place.z_at(Vector2(l.foot.x, l.foot.y))) < 8.0)
	return r


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	g.set_physics_process(false)
	var s = g.spider
	s.crates.fill(4)
	s.glide.change()
	say(s.glide.now == 0, "laden it does not: " + s.rolls.said)
	s.crates.fill(0)
	# the longest drop on open ground
	var best := []
	for y in range(-1300, 1500, 60):
		for x in range(-1000, 1200, 60):
			var p := Vector2(x, y)
			if s.place.wood and s.place.wood.depth(p) > 0.1: continue
			for w in 8:
				var q := p + Vector2.from_angle(w * PI / 4) * 300.0
				var fell: float = g.place.z_at(p) - g.place.z_at(q)
				if absf(q.x) < 1300 and absf(q.y) < 1700: best.append([fell, p, w * PI / 4])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var flown := 0
	var tried := 0
	for n in [0, 40, 150, 400, 900, 1500]:
		var b: Array = best[n]
		var r := await fly(b[1], b[2], [0.0, 1.0, 0.0, 0.5, 0.0, 0.0][n % 6], [0.0, 0.0, 1.0][tried % 3], [0.0, 0.6, -1.0][tried % 3])
		tried += 1
		if r.why != "":
			print("      from ", b[1], ", ", roundi(b[0]), " m lower 300 m on: ", r.why)
			continue
		flown += 1
		say(r.over and r.gone > 50.0, "from %s heading %d: %d m in %.0f s, %d m lower, %d km/h at most, %d m up at most" % [b[1], roundi(rad_to_deg(b[2])), r.gone, r.secs, r.fell, r.top * 3.6, r.up])
		say(r.far < 33.6, "   legs %.1f m at most %s" % [r.far, r.when])
		say(r.jump < 1.75 and r.ahop < 0.6, "   no foot jumps (%.2f m a step), nor the hull (%.2f)" % [r.jump, r.ahop])
		say(r.low > 6.0 and r.stands, "   its hull never under %.1f m, and it stands" % r.low)
	say(flown >= 3, "%d of %d flown" % [flown, tried])
	# out over the edge: it comes back
	var mid := Vector2(g.place.u0 + g.place.size / 2.0, 0.0)
	var outs := 0
	for y in range(-1500, 1600, 100):
		for side: float in [-1.0, 1.0]:
			if outs >= 3: break
			var p := Vector2(mid.x + side * (g.place.size / 2.0 - 400.0), y)
			var yaw := 0.0 if side > 0 else PI
			if g.place.z_at(p) - g.place.z_at(p + Vector2(side * 300.0, 0)) < 90.0: continue
			var o := await fly(p, yaw, 0.0, 0.0, 0.0)
			if o.why != "": continue
			outs += 1
			say(o.over and absf(o.at.x - mid.x) < g.place.size / 2.0 - 30.0, "towards the edge (x %d) from %s: %d m in %d s, it lands at %s" % [mid.x + side * g.place.size / 2.0, p, o.gone, o.secs, o.at])
	say(outs > 0, "%d flown at the edge" % outs)
	# uphill, and among the woods
	var b: Array = best[0]
	var r := await fly(b[1] + Vector2.from_angle(b[2]) * 150.0, b[2] + PI, 0.0, 0.0, 0.0)
	say(r.why != "", "uphill it does not: " + r.why)
	print("bad: ", bad)
	get_tree().quit(bad)
