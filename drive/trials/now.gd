extends "res://trials/drone.gd"
## What the map does not know, and the cameras: godot --headless --path drive --fixed-fps 60 res://trials/now.tscn   (exit code 1: BAD)


func drive_key(c: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c; e.keycode = c; e.pressed = on
	Input.parse_input_event(e)


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.5)
	d = g.drone
	var w: Node = g.now_
	say(w != null and w.all.size() == 8 and w.all.all(func(t): return not t.known), "eight things the map does not know")
	for t in w.all: say(g.place.z_at(t.at) > 1.0 and d.top_at(t.at) < 1.0, "%s: on open ground" % t.what)
	var tree: Dictionary = w.all[0]
	g.pos = Vector2(-419.5, -130.0)
	g.yaw = (Vector2(-421.7, -150.0) - g.pos).angle()
	for v: float in [6.0, 14.0]:                             # the gas held down: it stops by itself
		g.pos = Vector2(-419.5, -130.0); g.yaw = (Vector2(-421.7, -150.0) - g.pos).angle(); g.spin = 0.0
		g.vel = Vector2.from_angle(g.yaw) * v
		drive_key(KEY_W, true)
		var hits: int = g.auto_log.hits
		await wait(7.0)
		say(g.vel.length() < 0.1 and w.clear_way(1) > 0.8 and w.clear_way(1) < 4.5 and g.auto_log.hits == hits, "from %d km/h, the gas held: it stands %.1f m before it, nothing touched" % [roundi(v * 3.6), w.clear_way(1)])
	drive_key(KEY_W, false)
	say(g.crew.me.said != "" and tree.known and tree.made >= 1.0 and tree.mark.visible and tree.shade.mesh.get_surface_count() == 1, "scanned on the way, no key pressed: the tree is on the map, with its shade")
	g.pos = Vector2(-419.5, -130.0); g.yaw = (Vector2(-421.7, -150.0) - g.pos).angle(); g.vel = Vector2.from_angle(g.yaw) * 10.0; g.spin = 0.0
	await wait(0.4)
	drive_key(KEY_S, true)
	await wait(1.2)
	drive_key(KEY_S, false)
	say(not w.stopped and w.clear_way(1) > 4.0, "braked in time by hand: the car leaves it to who drives (%.0f m left)" % w.clear_way(1))
	drive_key(KEY_S, true)
	await wait(1.5)
	drive_key(KEY_S, false)
	say(g.vel.dot(Vector2.from_angle(g.yaw)) < -1.0, "backwards it goes")
	g.vel = Vector2.ZERO
	await wait(0.3)
	# the queue behind the tree: a way past it over the grass
	for k: Array in [[-424.6, -157.5], [-426.4, -166.0], [-427.4, -174.0], [-428.3, -182.0]]:
		say(g.place.free_at(Vector2(k[0], k[1])) > 1.0, "past the queue at y %.0f there is room, %.1f m" % [k[1], g.place.free_at(Vector2(k[0], k[1]))])
	# the one in the yard of No. 12
	var p: Dictionary = w.all[1]
	await tap(KEY_F)
	await wait(2.0)
	d.next = 1
	say(not p.felt and p.does == "waits", "somebody waits behind the fence: the car knows nothing of it")
	await go(d.yards[1].at)
	await wait(1.5)
	say(p.known and p.mark.visible, "the drone over the yard: " + g.crew.me.said)
	await tap(KEY_SPACE)
	await wait(5.0)
	say(d.parcels.size() == 1 and p.does == "waits", "the parcel lies there while the drone is near")
	await tap(KEY_F)
	await wait(16.0)
	say(d.parcels.is_empty() and p.does == "stays" and p.at.distance_to(p.home) < 0.4, "the drone gone, the parcel is taken, and it is back where it stood")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
