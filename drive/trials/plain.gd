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


func me_in() -> bool:
	return g.crew.me.seat == 0


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.3)
	say(g.goal == null and g.things.all.is_empty() and g.crew.station == null, "no goal, nothing by the roads, no petrol station")
	say(g.motor.running and g.motor.electric and g.charger != null, "the car is electric, ready; there is a place to charge")
	for c: int in [KEY_V, KEY_L]:
		await tap(c)
	say(g.lidar == null and not g.get_viewport().disable_3d and g.dash.visible and g.dash.clock != "", "V and L do nothing: from above, the clock on the dashboard")
	say(not g.small.visible, "no small map")
	var stood: float = g.painted.day.hour
	await wait(1.0)
	say(g.oil_on and g.painted.day.hour == stood, "the picture of one hour: time stands")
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
	say(not g.list_l.visible and g.said_l.text == "", "nothing is asked or told")
	var m: RefCounted = g.motor
	var c0: float = m.charge
	for i in 500: m.step(0.02, 12.0, 0.7, 0.24)
	var c1: float = m.charge
	m.slows = 3.0
	for i in 100: m.step(0.02, 12.0, 0.0, 0.24)
	say(c1 < c0 and m.charge > c1 and m.power < -15.0, "120 m with the pedal down take %.2f kWh; slowing gives %.2f back (%.0f kW)" % [c0 - c1, m.charge - c1, m.power])
	m.slows = 0.0
	for i in 40000:                                             # 60 km more on the engine alone
		g.motor.step(0.02, 12.0, 0.7, 0.24)
	for i in 4: g.motor.hole(i)
	say(m.running and m.charge == 0.0 and m.leak == 0.0 and m.flat() < 0, "%d km later: the battery empty, nothing broken" % roundi(m.odo))
	g._start()
	g.vel = Vector2.ZERO
	key(KEY_W, true)
	await wait(4.0)
	key(KEY_W, false)
	say(g.vel.length() > 2.0 and g.vel.length() < 5.5, "with none left it still goes, slowly (%d km/h)" % roundi(g.vel.length() * 3.6))
	g.pos = g.charger.to_place(g.charger.BAYS[0]); g.yaw = g.charger.ang; g.vel = Vector2.ZERO; g.spin = 0.0
	say(g.place.free_at(g.pos) > 0.9, "the bay is free (%.1f m)" % g.place.free_at(g.pos))
	await wait(3.0)
	say(m.charging and m.charge > 1.5, "on the plate it charges: %.1f kWh in 3 s" % m.charge)
	m.charge = m.CELLS - 0.3
	await wait(1.5)
	say(not m.charging and is_equal_approx(m.charge, m.CELLS) or m.charge > m.CELLS - 0.02, "and stops when full")
	say(g.drone != null and me_in(), "nobody gets out: F is the drone's (trials/drone.gd)")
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
