extends Node
## What its load does: how deep its feet go on a meadow, in the mud by the river and on a road, how fast it goes, how often it slips.

var g: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "BAD   ", what)
	bad += int(not ok)


func go(at: Vector2, way: float, t: float, sec: float, gas: float) -> Dictionary:
	var s = g.spider
	g.tons = t
	s.heavy = t / 14.0
	s.ground_.load_ = s.heavy
	s.rng.seed = 7
	g.pos = at; g.yaw = way; s.round_at = Vector2.INF; s.put()
	var dt := 1.0 / Engine.physics_ticks_per_second
	var r := {"in": 0.0, "slips": s.told.slips, "top": 0.0, "far": 0.0, "slid": 0.0}
	var was := []
	for l in s.legs: was.append([l.foot, l.t, l.slide])
	for n in int(sec / dt):
		s.step(dt, gas, 0.0, 0.0, false)
		s.draw()
		r["in"] = maxf(r["in"], s._in())
		r.top = maxf(r.top, s.speed)
		for i in 8:
			var l: Dictionary = s.legs[i]
			r.far = maxf(r.far, l.get("len", 0.0))
			if l.t < 0.0 and was[i][1] < 0.0 and l.slide < 0.0 and was[i][2] < 0.0: r.slid = maxf(r.slid, (l.foot as Vector3).distance_to(was[i][0]))
			was[i] = [l.foot, l.t, l.slide]
	r.slips = s.told.slips - r.slips
	r.gone = at.distance_to(g.pos)
	r.high = s.z - g.place.z_at(g.pos)
	return r


func _open(p: Vector2) -> bool:                              # (no tree, for the whole way)
	var s = g.spider
	for t: float in [0.0, 12.0, 24.0, 36.0]:
		g.pos = p + Vector2(t, 0); s.round_at = Vector2.INF; s._look()
		if not s.round_[1].is_empty() or not s.round_[0].is_empty(): return false
		if g.place.wood and g.place.wood.at(g.pos, 24.0).size() > 0: return false
	return true


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	for i in 20: await get_tree().process_frame
	g.set_physics_process(false)
	var s = g.spider
	if not s.skin.on: s.wear(true)
	var soil = s.ground_
	# a level meadow, the muddiest place, a steep rock
	var meadow := Vector2.INF
	var mud := Vector2.INF
	var steep := Vector2.INF
	var m0 := 0.0
	var l0 := 0.0
	for y in range(-1500, 1700, 25):
		for x in range(-1100, 1300, 25):
			var p := Vector2(x, y)
			s.round_at = Vector2.INF; g.pos = p; s._look()
			if not s.round_[0].is_empty(): continue
			var up: float = (g.place.slope_at(p) as Vector2).length()
			var m := 0.0
			var d := 0.0
			for i in 8:
				var q: Vector2 = p + s.legs[i].rest
				m += soil.mud_at(q) / 8.0
				d += minf(soil.deep_at(q), 1.0) / 8.0
			if m == 0.0 and d > 0.5 and up < 0.2 and _open(p) and (meadow == Vector2.INF or p.length() < meadow.length()): meadow = p
			if m > m0 and up < 0.5: m0 = m; mud = p
			soil.load_ = 0.5
			var lo: float = soil.loose_at(p)
			soil.load_ = s.heavy
			if lo > l0 and up < 0.9 and g.place.surface_at(p) == 0: l0 = lo; steep = p
	print("meadow ", meadow, "  mud ", mud, " ", snappedf(m0, 0.01), "  steep ", steep, " ", snappedf(l0, 0.01))
	var a := await go(meadow, 0.0, 0.0, 6.0, 1.0)
	var b := await go(meadow, 0.0, 14.0, 6.0, 1.0)
	print(a, "\n", b)
	say(b["in"] > a["in"] * 2.5 and b["in"] > 1.2, "meadow: its feet %.2f m in, empty; %.2f m with 14 t" % [a["in"], b["in"]])
	say(b.gone < a.gone * 0.6 and b.gone > 8.0, "and in 6 s it goes %.0f m, %.0f m" % [a.gone, b.gone])
	say(b.high < a.high - 1.0, "its hull %.1f m up, %.1f m" % [a.high, b.high])
	say(maxf(a.slid, b.slid) < 0.001 and maxf(a.far, b.far) < 33.0, "no foot that stands moves; legs %.1f m at most" % maxf(a.far, b.far))
	if m0 > 0.4:
		a = await go(mud, 0.0, 0.0, 12.0, 0.0)
		b = await go(mud, 0.0, 14.0, 12.0, 0.0)
		say(b["in"] > a["in"] * 2.0 and b["in"] > 2.0, "mud, 12 s still: %.2f m in, empty; %.2f m with 14 t" % [a["in"], b["in"]])
		b = await go(mud, PI / 2, 14.0, 12.0, 1.0)
		say(b.gone > 8.0, "and it still comes out: %.0f m in 12 s" % b.gone)
	a = await go(steep, 0.0, 0.0, 14.0, 1.0)
	b = await go(steep, 0.0, 14.0, 14.0, 1.0)
	say(b.slips > a.slips, "steep: %d slips, empty; %d with 14 t" % [a.slips, b.slips])
	print("bad: ", bad)
	get_tree().quit(bad)
