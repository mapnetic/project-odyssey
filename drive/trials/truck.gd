extends Node
var bad := 0
func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t); bad += int(not ok)
func key(k: int) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = d; Input.parse_input_event(e)
	for i in 5: await get_tree().process_frame
func _ready() -> void:
	var g = load("res://main.tscn").instantiate(); add_child(g)
	for i in 30: await get_tree().process_frame
	g._walks(false)
	say(g.truck and g.wheels.size() == 4 and g.half.x > 3.0, "it is the truck")
	for want in [2, 0, 1]:
		await key(KEY_B); say(g.freight == want and g.body.get_node("body").get_child_count() == int(want > 0), "B: load %d, body children %d" % [want, g.body.get_child_count()])
	g.truck = false; g._vehicle(); say(not g.truck and g.half.x < 2.2 and g.wheels.size() == 4 and is_equal_approx(g.hold.BASE, 2.35), "the old car can still be had")
	await key(KEY_B); say(g.freight == 1, "B in the car does nothing")
	g.truck = true; g._vehicle(); say(g.truck and is_equal_approx(g.hold.BASE, 3.85), "and the truck again")
	var i := InputEventKey.new(); i.physical_keycode = KEY_W; i.pressed = true; Input.parse_input_event(i)
	for l in 3:
		g.freight = l; g._vehicle(); g._start(); g.vel = Vector2.ZERO
		var t := 0.0
		while g.vel.length() < 30 / 3.6 and t < 30.0: t += get_physics_process_delta_time(); await get_tree().physics_frame
		print("load ", l, ": 0-30 km/h in ", snappedf(t, 0.1), " s")
	print("bad: ", bad); get_tree().quit(bad)
