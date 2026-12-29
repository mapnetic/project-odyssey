extends "res://trials/plain.gd"
## The archive's map, uncovered as one scans: godot --headless --path drive --fixed-fps 60 res://trials/archive.tscn   (exit code 1: BAD)


func share() -> float:                                       # of the place, what is there as it is
	var k := 0
	for v in g.archive.got: k += int(v == 255)
	return 100.0 * k / g.archive.got.size()


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 3: await get_tree().process_frame
	var a: Node = g.archive
	say(a != null and a.on and share() < 0.1, "at first all is the archive's map")
	say(not g.charger.visible, "and what the archive does not know is not there")
	await wait(4.0)
	var s0 := share()
	say(a.seen(g.pos) == 1.0 and s0 > 0.3 and s0 < 8.0, "standing, the car uncovers what is round it: %.1f %% of the place" % s0)
	say(a.busy.is_empty() and a.done >= a.RAYS * 2, "then there is nothing more to do")
	var yard: Vector2 = g.drone.yards[1].at
	var road: Vector2 = g.pos + Vector2.from_angle(g.yaw) * 80.0
	say(a.seen(road) < 0.1, "80 m ahead: still paper")
	key(KEY_W, true)
	await wait(4.5)
	key(KEY_W, false)
	await wait(3.0)
	var s1 := share()
	say(s1 > s0 + 0.2, "driven on: %.1f %%" % s1)
	# halves of houses: none
	var part := 0
	for h: int in a.homes:
		var k := 0
		for q: int in a.homes[h]: k += int(a.got[q] == 255)
		if a.hits.get(h, 0) >= 4 and k < a.homes[h].size(): part += 1
	say(part == 0 and a.hits.size() > 4, "of the %d houses met none is there by half" % a.hits.size())
	# behind a house: the drone's
	var back := Vector2.ZERO
	for i in range(0, 180):
		var q: Vector2 = g.pos + Vector2.from_angle(TAU * (i % 12) / 12.0) * (12.0 + i / 12 * 2.0)
		if a.seen(q) < 0.1 and g.place.free_at(q) > 0.5 and back == Vector2.ZERO: back = q
	say(back != Vector2.ZERO, "%.0f m away something is hidden from the car" % back.distance_to(g.pos))
	g.drone.use()
	g.drone.p = back
	g.drone.alt = g.place.z_at(back) + 14.0
	await wait(3.0)
	say(a.seen(back) == 1.0, "the drone over it uncovers it")
	await tap(KEY_P)
	say(not a.on and g.charger.visible, "P: all as it is")
	await tap(KEY_P)
	say(a.on, "P: the archive's map again")
	var t := Time.get_ticks_usec()
	for i in 300:
		a.last = Vector3.INF
		a.live(1.0 / 60.0)
	say(true, "its work a frame: %.2f ms" % ((Time.get_ticks_usec() - t) / 300000.0))
	print("bad: %d" % bad)
	get_tree().quit(1 if bad else 0)
