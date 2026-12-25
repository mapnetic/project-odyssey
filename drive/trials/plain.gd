extends Node
## Driving alone, as the probe starts: godot --headless --path drive --fixed-fps 60 res://trials/plain.tscn   (exit code 1: BAD)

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


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.3)
	say(g.goal == null and g.things.all.is_empty() and g.crew.station == null, "no goal, nothing by the roads, no station")
	say(g.motor.running, "the engine runs")
	for c: int in [KEY_F, KEY_E, KEY_1, KEY_J]:
		key(c, true)
		await wait(0.2)
		key(c, false)
		await wait(0.2)
	say(g.crew.me.seat == 0 and g.motor.running, "F, E, 1 and J do nothing")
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
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
