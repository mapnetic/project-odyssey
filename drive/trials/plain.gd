extends Node
## The driving and on foot, the houses closed, as the probe starts: godot --headless --path drive --fixed-fps 60 res://trials/plain.tscn   (exit code 1: BAD)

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
	for c: int in [KEY_V, KEY_L, KEY_C]:
		await tap(c)
	say(g.lidar == null and not g.get_viewport().disable_3d and g.dash.visible and g.dash.clock != "", "V, L and C do nothing: from above only, the clock on the dashboard")
	say(not g.small.visible, "no small map")
	var stood: float = g.painted.day.hour
	await wait(1.0)
	say(g.oil_on and g.painted.day.hour == stood, "painted in oils, time stands")
	await tap(KEY_N)
	say(not g.oil_on and g.sun_i == 0 and g.painted.day.still, "N: Blender's shadows")
	await tap(KEY_N)
	say(g.sun_i < 0 and not g.painted.day.still, "N: the game's shadows")
	var h0: float = g.painted.day.hour
	key(KEY_T, true)
	await wait(0.5)
	key(KEY_T, false)
	say(g.painted.day.hour > h0 + 0.2, "T: time runs")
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
	# out, to a house's door, and back in the car
	var c = g.crew
	var me = c.me
	g.vel = Vector2.ZERO
	await wait(0.3)
	say(g.hint_l.text == "F: get out", "standing: F gets out")
	await tap(KEY_F)
	say(me.seat < 0 and not g.list_l.visible, "out, and nothing is said of the car")
	var i := 0
	me.pos = Vector2(c.stops.houses[i].step[0], c.stops.houses[i].step[1])
	await wait(0.2)
	await tap(KEY_F)
	say(g.hint_l.text == "" and me.home < 0 and not g.list_l.visible, "before a door: nobody goes in")
	me.pos = g.pos + Vector2.from_angle(g.yaw + PI / 2) * 1.25
	await wait(0.2)
	await tap(KEY_F)
	say(me.seat == 0 and g.motor.running, "in the car, the engine still running")
	# the off-road car: over the grass, each wheel by itself
	say(g.jeep and g.hold.FRONT > 0.0 and is_equal_approx(g.wheel_r, 0.38), "it is the off-road car")
	var grass := Vector2.ZERO
	for y in range(-250, 200, 5):
		for x in range(-450, 0, 5):
			var p := Vector2(x, y)
			if grass == Vector2.ZERO and range(-1, 6).all(func(k): return g.place.surface_at(p + Vector2(k * 5, 0)) == 0 and g.place.free_at(p + Vector2(k * 5, 0)) > 2.5): grass = p
	g.pos = grass; g.yaw = 0.0; g.vel = Vector2.ZERO; g.spin = 0.0
	key(KEY_W, true)
	var moved := 0.0
	var most := 0.0
	for k in 25:
		await wait(0.1)
		moved = maxf(moved, absf(g.lift[0] - g.lift[3]))
		most = maxf(most, absf(g.ride.y) + absf(g.ride.z))
	for k in 60: await wait(0.1)
	key(KEY_W, false)
	say(g.trail.size() <= 31 and g.tracks.size() >= 1 and g.tracks[0].mesh != null, "its tracks, in %d pieces" % g.tracks.size())
	say(moved > 0.01 and most > 0.004 and most < 0.25 and g.vel.length() > 5.0, "on the grass: %d km/h, the wheels %.0f cm apart in height, the body leans %.1f deg" % [roundi(g.vel.length() * 3.6), moved * 100.0, rad_to_deg(most)])
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
