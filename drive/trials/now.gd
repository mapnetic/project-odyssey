extends "res://trials/drone.gd"
## What the map does not know, and the cameras: godot --headless --path drive --fixed-fps 60 res://trials/now.tscn   (exit code 1: BAD)


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.5)
	d = g.drone
	var w: Node = g.now_
	say(w != null and w.all.size() == 3 and w.all.all(func(t): return not t.known), "three things the map does not know")
	for t in w.all: say(g.place.z_at(t.at) > 1.0 and d.top_at(t.at) < 1.0, "%s: on open ground" % t.what)
	var tree: Dictionary = w.all[0]
	g.auto_i = 731
	for i in 1500:                                           # down the street, as it bends, into it
		var k := 0
		for j in g.place.loop.size():
			if g.place.loop[j].distance_to(g.pos) < g.place.loop[k].distance_to(g.pos): k = j
		g.yaw = lerp_angle(g.yaw, (g.place.loop[k + 4] - g.pos).angle(), 0.2)
		if not w.told: g.vel = Vector2.from_angle(g.yaw) * 6.0
		await get_tree().process_frame
		if w.told: break
	say(w.told and not tree.known and "map shows nothing" in g.crew.me.said, "the car is stopped: " + g.crew.me.said)
	g.vel = Vector2.ZERO
	g.pos -= Vector2.from_angle(g.yaw) * 6.0
	await tap(KEY_C)
	await wait(1.2)
	say(tree.known, "seen: " + g.crew.me.said)
	await tap(KEY_C)
	await tap(KEY_C)
	await wait(2.0)
	say(tree.drawn >= 1.0 and tree.mark.visible, "drawn on the map")
	# the one in the yard of No. 12
	var p: Dictionary = w.all[1]
	await tap(KEY_F)
	await wait(2.0)
	d.next = 1
	await go(d.yards[1].at)
	say(not p.known and p.does == "waits", "somebody waits, unseen")
	d.face = (p.at - d.p).angle()
	d.p -= Vector2.from_angle(d.face) * 8.0
	await tap(KEY_C)
	await wait(1.2)
	say(p.known, "seen: " + g.crew.me.said)
	await tap(KEY_C)
	await go(d.yards[1].at)
	await tap(KEY_SPACE)
	await wait(5.0)
	say(d.parcels.size() == 1 and p.does == "waits", "the parcel lies there while the drone is near")
	await tap(KEY_F)
	await wait(16.0)
	say(d.parcels.is_empty() and p.does == "stays" and p.at.distance_to(p.home) < 0.4, "the drone gone, the parcel is taken, and it is back where it stood")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
