extends Node
## The forest over the place, tried: --headless --path drive --fixed-fps 60 res://trials/wood.tscn (exit code: what went wrong)

var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func frames(n: int) -> void: for i in n: await get_tree().process_frame


func settled(most := 3000) -> void:
	for i in most:
		await get_tree().process_frame
		if i > 5 and not g.wide.laid.is_empty() and not g.wide.laid.values().has(null) and g.wide.wood.job < 0 and g.wide.wood.waits.is_empty(): return
		OS.delay_msec(4)


func light(k: Vector2i) -> float:
	var im: Image = g.wide.wood.squares[k].pic.duplicate()
	im.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return im.get_pixel(0, 0).get_luminance()


func walk(sec: float) -> float:              # straight on, so long: m
	var was: Vector2 = g.pos
	for n in int(sec * Engine.physics_ticks_per_second): g.spider.step(1.0 / Engine.physics_ticks_per_second, 1.0, 0.0, 0.0, false)
	return was.distance_to(g.pos)


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
	await settled()
	var w = g.wide.wood
	var mid := Vector2(w.round_.x, w.round_.y)
	say(w.on and w.count > 3000, "%d trees" % w.count)
	say(g.pos.distance_to(mid) > w.round_.z and g.pos.distance_to(mid) < w.round_.z + 60 and (mid - (g.pos as Vector2)).dot(Vector2.from_angle(g.yaw)) > 0, "it starts before the forest's edge, %d m from its middle, toward it" % g.pos.distance_to(mid))
	print("START ", g.pos, " ", rad_to_deg(g.yaw))
	print("a square laid in %.0f ms at most, %d of them" % [w.told.ms, w.told.laid])
	print("all of them %d ms after the start" % (Time.get_ticks_msec() - t0))
	g.set_physics_process(false)
	# the machine in it: slow; and on open ground
	var s = g.spider
	g.pos = Vector2(190, -330); g.yaw = PI; s.round_at = Vector2.INF; s.put()
	walk(2.0)
	var deep: float = s.deep
	var in_ := walk(8.0)
	say(deep > 0.8 and in_ > 8.0, "in the forest it goes, struggling: %.0f km/h" % (in_ / 8.0 * 3.6))
	g.pos = Vector2(360, -780); g.yaw = 2.4; s.round_at = Vector2.INF; s.put()
	walk(2.0)
	var out_ := walk(8.0)
	say(s.deep == 0.0 and out_ > in_ * 2.5, "outside %.0f km/h" % (out_ / 8.0 * 3.6))
	# a road opened
	g.pos = Vector2(148, -292); s.round_at = Vector2.INF; s.put()
	await settled()
	var k := Vector2i(1, 8)
	var was := light(k)
	var up_: int = Array(w.up).count(1)
	for i in 12:
		w.open(Vector2(150, -330) + Vector2(0, 4) * i)
		await frames(3)
	await settled()
	var now_: int = Array(w.up).count(1)
	say(now_ < up_ and w.at(Vector2(150, -310), 5.0, 0.0).is_empty(), "a lane opened: %d trees fell, in %d pieces, %.0f ms the longest" % [up_ - now_, w.told.pieces, w.told.piece_ms])
	# what is left is exactly what would be laid afresh
	var sq: Dictionary = w.squares[k]
	var pic: PackedByteArray = sq.pic.get_data()
	w._lay(k, sq, Rect2i(0, 0, 768, 768))
	var off := 0
	var again: PackedByteArray = sq.pic.get_data()
	for i in range(0, pic.size(), 41): off = maxi(off, absi(pic[i] - again[i]))
	say(off == 0, "a piece laid anew is as the whole (%d)" % off)
	# all of it felled: today's map
	for i in w.count: if w.up[i]: w.waits.append(i)
	await settled(6000)
	var same := true
	for q: Vector2i in w.squares:
		var z: Dictionary = w.squares[q]
		if z.has("pic"): same = same and z.pic.get_data() == z.bare.get_data() and z.hide.get_data() == z.stands.get_data()
	say(same and not w.up.has(1), "all of it felled: the map as it was, to the dot")
	# G and back
	w.stand(false); g.wide.again()
	for i in 2000:
		await get_tree().process_frame
		OS.delay_msec(2)
		if g.wide.laid[k] != null and not g.wide.laid[k].wooded: break
	say(g.wide.laid[k] != null and not g.wide.laid[k].wooded, "without it")
	w.stand(true); g.wide.again()
	for i in 2000:
		await get_tree().process_frame
		OS.delay_msec(2)
		if g.wide.laid[k] != null and g.wide.laid[k].wooded: break
	say(g.wide.laid[k].wooded and Array(w.up).count(1) == w.count, "and with it again")
	print("bad: ", bad)
	get_tree().quit(bad)
