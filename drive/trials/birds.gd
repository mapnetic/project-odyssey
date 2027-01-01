extends Node
## The birds that fly up, tried: --headless --path drive --fixed-fps 60 res://trials/birds.tscn (exit code: what went wrong)

var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	for i in 20: await get_tree().process_frame
	var s = g.spider
	var b = s.birds
	say(b.all.is_empty() and not b.body.visible, "none at first, nothing drawn")
	for i in 900: await get_tree().physics_frame
	say(b.told.flights == 0, "none flies up while the machine stands")
	# a walk of three minutes through groves
	var way := [Vector2(150, -100), Vector2(-60, 40), Vector2(-250, -60), Vector2(-150, -300), Vector2(120, -330)]
	g.pos = Vector2(181, -262); s.put()
	var most := 0
	var low := INF
	var fast := 0.0
	var us := 0
	var us_n := 0
	var top := 0
	for k in 180 * Engine.physics_ticks_per_second:
		var to: Vector2 = way[0] - g.pos
		if to.length() < 12.0:
			way.append(way.pop_front())
			continue
		var off := wrapf(to.angle() - g.yaw, -PI, PI)
		s.step(1.0 / Engine.physics_ticks_per_second, 1.0 if absf(off) < 0.6 else 0.25, 0.0, clampf(off * 3.0, -1.0, 1.0), false)
		var t0 := Time.get_ticks_usec()
		b.step(1.0 / Engine.physics_ticks_per_second)
		if k % 2 == 0: b.draw()
		var t1 := Time.get_ticks_usec() - t0
		if not b.all.is_empty(): us += t1; us_n += 1; top = maxi(top, t1)
		for q: Dictionary in b.all:
			if q.wait > 0.0 or q.t < 1.0: continue
			low = minf(low, q.p.z - g.place.z_at(Vector2(q.p.x, q.p.y)))
			fast = maxf(fast, (q.v as Vector3).length())
		most = maxi(most, b.all.size())
		if k % 2000 == 0: await get_tree().process_frame
	print(b.told)
	var f: int = b.told.flights
	say(f >= 3 and f <= 13, "in three minutes among trees they fly up %d times, %d birds" % [f, b.told.birds])
	say(most <= b.MOST and b.told.settled > b.told.birds * 0.7, "%d at once at most; %d came down in other trees" % [most, b.told.settled])
	say(low > 1.0 and fast < 18.0, "never under %.1f m, never over %.0f m/s" % [low, fast])
	print("while they fly: %.3f ms a step, at most %.2f" % [us / 1000.0 / maxi(us_n, 1), top / 1000.0])
	for i in 40 * Engine.physics_ticks_per_second: b.step(1.0 / Engine.physics_ticks_per_second); b.wait = 99.0
	b.draw()
	say(b.all.is_empty() and not b.body.visible and not b.dark.visible, "and all are gone again, nothing drawn")
	print("bad: ", bad)
	get_tree().quit(bad)
