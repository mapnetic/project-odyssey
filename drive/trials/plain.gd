extends Node
## The driving, on foot and the houses, as the probe starts: godot --headless --path drive --fixed-fps 60 res://trials/plain.tscn   (exit code 1: BAD)

var g: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "BAD ", what])
	bad += 0 if ok else 1


func wait(s: float) -> void:
	while s > 0.0:
		await get_tree().process_frame
		s -= get_process_delta_time()


func key(c: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c
	e.keycode = c
	e.pressed = on
	Input.parse_input_event(e)


func tap(c: int) -> void:
	key(c, true)
	await wait(0.1)
	key(c, false)
	await wait(0.2)


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.3)
	say(g.goal == null and g.things.all.is_empty() and g.crew.station == null, "no goal, nothing by the roads, no station")
	say(g.motor.running, "the engine runs")
	for c: int in [KEY_E, KEY_1, KEY_J]:
		key(c, true)
		await wait(0.2)
		key(c, false)
		await wait(0.2)
	say(g.crew.me.seat == 0 and g.motor.running, "E, 1 and J do nothing")
	key(KEY_W, true)
	await wait(2.5)
	say(g.vel.length() > 5.0, "W: it drives (%d km/h)" % roundi(g.vel.length() * 3.6))
	key(KEY_W, false)
	say(g.hint_l.text == "" and not g.list_l.visible and g.said_l.text == "", "nothing is asked or told")
	var f: float = g.motor.fuel
	for i in 40000:                                             # 60 km more on the engine alone
		g.motor.step(0.02, 12.0, 0.7, 0.24)
	for i in 4: g.motor.hole(i)
	say(g.motor.running and g.motor.fuel == f and g.motor.leak == 0.0 and g.motor.flat() < 0 and g.motor.heat < 100.0,
		"%d km later: nothing used up, nothing broken (%d C)" % [roundi(g.motor.odo), roundi(g.motor.heat)])
	# out, into a house by the keys, search it, out and back in the car
	var c = g.crew
	var me = c.me
	g.vel = Vector2.ZERO
	await wait(0.3)
	say(g.hint_l.text == "F: get out", "standing: F gets out")
	await tap(KEY_F)
	say(me.seat < 0 and not g.list_l.visible, "out, and nothing is said of the car")
	var i := 17
	me.pos = Vector2(c.stops.houses[i].step[0], c.stops.houses[i].step[1])
	await wait(0.2)
	say(g.hint_l.text == "F: go in", "before a door it says so")
	await tap(KEY_F)
	say(me.home == i, "in")
	var h = c.houses[i]
	var b: Dictionary = h.boxes[0]
	me.pos = h.hold(h.to_place(b.rect.get_center() - Vector2(0, 0.9)))
	await wait(0.2)
	say(g.choices.size() == 1, "by the %s: search it" % b.name)
	await tap(KEY_1)
	await wait(2.6)
	say(h.boxes[0].searched and me.hands == "", "searched: \"%s\"" % me.said)
	me.pos = h.by_door()
	await wait(0.2)
	await tap(KEY_F)
	say(me.home < 0, "out again")
	me.pos = g.pos + Vector2.from_angle(g.yaw + PI / 2) * 1.25
	await wait(0.2)
	await tap(KEY_F)
	say(me.seat == 0 and g.motor.running, "in the car, the engine still running")
	var odd := 0
	for k in c.stops.houses.size():
		c._house(k)
		for x: Dictionary in c.houses[k].boxes: odd += 0 if x.loot in ["", "note", "jar"] else 1
	say(odd == 0, "in all 65 houses only jars and pages")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
