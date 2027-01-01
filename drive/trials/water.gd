extends Node
## The stream that rises and falls, tried: --headless --path drive --fixed-fps 60 res://trials/water.tscn (exit code: what went wrong)

var bad := 0


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func _ready() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	for i in 30: await get_tree().process_frame
	var w = g.wide.water
	if not w:
		say(false, "there is a stream")
		get_tree().quit(1)
		return
	var home: Vector2 = g.pos
	g.spider.to_water()
	for i in 900:
		await get_tree().process_frame
		OS.delay_msec(4)
		if i > 200 and not g.wide.laid.values().has(null) and g.wide.jobs.is_empty(): break
	say(g.pos.distance_to(g.spider.bank) < 25.0, "F8 sets it by the stream")
	# how much of the land lies under it, and how deep, as it rises
	var was := 0
	var most := Vector2.ZERO
	var depth := 0.0
	var wide_ := []
	for f in 7:
		w.put(f * 0.5)
		var n := 0
		for y in range(0, w.size.y, 2):
			for x in range(0, w.size.x, 2):
				var p := Vector2(w.box.x + (x + 0.5) * w.cell, w.box.y - (y + 0.5) * w.cell)
				var d: float = w.depth(p)
				n += int(d > 0.05)
				if f == 6 and d > depth and w.run(p).length() > 1.0:
					depth = d
					most = p
		if f: say(n >= was, "higher, no less land is under it: %.2f ha at %.1f" % [n * 16.0 / 1e4, f * 0.5])
		was = n
		wide_.append(n)
	say(wide_[6] > wide_[0] * 1.3, "the flood is wider than low water: %.1f times" % (float(wide_[6]) / maxf(wide_[0], 1.0)))
	if w.gates != Vector2.INF:
		w.linked = false
		w.put(0.0)
		w.change()
		say(w.to == 0.0, "the gates do not answer from afar")
		say(w.met(w.gates + Vector2(200, 0)) == "" and w.met(w.gates + Vector2(20, 0)) != "", "but near their house, then from anywhere")
		var f := Vector2(g.place.d.ford[0], g.place.d.ford[1])
		var low: float = w.across(f)
		w.put(3.0)
		say(low < w.FORD and w.across(f) > w.FORD + 0.8, "the ford: %.1f m, with the gates open %.1f" % [low, w.across(f)])
	w.put(0.0)
	w.change()
	for i in 60: await get_tree().process_frame
	say(w.now > 0.05 and w.now < 0.3, "O: it rises, slowly")
	say(w.at(0.0) > 0.0 and w.at(w.long) == 0.0, "at its lower end nothing is seen of it yet (%.0f m down)" % w.long)
	w.change()
	say(w.to == 3.0, "no turning back before it has come all the way")
	w.live(200.0)
	say(w.at(w.long) == 3.0 and not w.busy(), "then it is a flood everywhere")
	w.change()
	w.live(200.0)
	say(w.now == 0.0 and w.at(w.long) == 0.0, "O again: it falls")
	# in the deep of it the machine is slow and is pushed
	w.put(3.0)
	g.pos = most
	g.vel = Vector2.ZERO
	g.spider.put()
	g.at = Vector2(most.x, most.y * 0.573576436 + g.place.z_at(most) * 0.819152044)
	var at: Vector2 = g.pos
	for i in 240: await get_tree().process_frame
	var run: Vector2 = w.run(most)
	say(g.spider.wet > w.FORD, "it stands in %.1f m of water" % g.spider.wet)
	say((g.pos - at).dot(run.normalized()) > 0.3, "which takes it along: %.1f m in 4 s" % (g.pos - at).dot(run.normalized()))
	say(w.pace(g.spider.wet) < 0.9 and w.pace(0.5) == 1.0, "slowed there, not at a ford")
	for i in 1500:
		await get_tree().process_frame
		OS.delay_msec(4)
		if i > 60 and not g.wide.laid.values().has(null) and g.wide.jobs.is_empty(): break
	var told := 0
	for q: Variant in g.wide.laid.values():
		if q != null and q.mat.get_shader_parameter("water_t") != null: told += int(q.mat.get_shader_parameter("flow") == w.told())
	say(told > 2, "%d squares show it" % told)
	g.spider.to_water()
	for i in 5: await get_tree().process_frame
	say(g.pos.distance_to(home) < 3.0, "F8 again: back where it was")
	print("bad ", bad)
	get_tree().quit(bad)
