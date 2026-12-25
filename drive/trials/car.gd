extends Node
## The car's troubles, checked: godot --headless --path drive --fixed-fps 60 res://trials/car.tscn   (exit code 1: one
## of them is not as it should be; -- --shots <folder>, with a screen and --fixed-fps 10: pictures)

var g: Node
var bad := 0
var shots := ""


func say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "BAD ", what])
	bad += 0 if ok else 1


func wait(s: float) -> void:
	while s > 0.0:
		await get_tree().process_frame
		s -= get_process_delta_time()


func shot(n: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, n], 0.92)


func key(c: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c
	e.keycode = c
	e.pressed = on
	Input.parse_input_event(e)


func press(c: int) -> void:
	key(c, true)
	await wait(0.1)
	key(c, false)
	await wait(0.4)


func still() -> void:
	g.vel = Vector2.ZERO
	g.spin = 0.0
	key(KEY_W, false)
	await wait(0.2)


func road() -> void:
	g.pos = g.place.loop[60]
	g.yaw = (g.place.loop[64] - g.place.loop[60]).angle()
	await still()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--shots": shots = a[i + 1]
	g = load("res://main.tscn").instantiate()
	add_child(g)
	var m = g.motor
	m.rng.seed = 7
	m.leaks_at = INF
	await wait(0.3)
	say(g.things.all.size() == 5, "five things lie by the roads")
	await road()
	await wait(1.0)
	var rolled: float = g.vel.length()
	await road()
	key(KEY_W, true)
	await wait(1.0)
	say(absf(g.vel.length() - rolled) < 0.1, "with the engine off the pedal does nothing (%.2f m/s; %.2f without it)" % [g.vel.length(), rolled])
	key(KEY_W, false)
	key(KEY_E, true)
	await wait(1.0)
	key(KEY_E, false)
	say(m.running, "the key held a second starts it")
	key(KEY_W, true)
	await wait(4.0)
	say(g.vel.length() > 8.0 and m.gear >= 1, "it pulls away and changes up (%.0f km/h, gear %d, %.0f rpm)" % [g.vel.length() * 3.6, m.gear + 1, m.rpm])

	# a long, gentle drive's heat; then without water
	m.heat = 80.0
	for i in 60 * 300:
		m.fuel = 20.0
		m.step(1.0 / 60.0, 13.0, 0.4, 0.0)
	say(m.heat > 80.0 and m.heat < 97.0, "driven gently for five minutes it stays warm, not hot (%.0f C)" % m.heat)
	m.water = 0.8
	var t := 0.0
	while m.running and t < 600.0:
		m.step(1.0 / 60.0, 13.0, 0.5, 0.0)
		t += 1.0 / 60.0
	say(m.why == "overheated" and t > 20.0, "without water it boils and stops, after %.0f s" % t)
	await road()
	await wait(0.6)
	await shot("steam")
	await press(KEY_F)
	say(g.out_ and "too hot" in g.list_l.text, "out of it: the radiator is too hot to open")
	await shot("hot")
	t = 0.0
	while m.heat > m.TOO_HOT and t < 600.0:
		m.step(1.0 / 60.0, 0.0, 0.0, 0.0)
		t += 1.0 / 60.0
	say(t > 8.0 and t < 90.0, "it cools enough to open in %.0f s" % t)
	await wait(0.4)
	say(g.choices.size() > 0 and "water" in g.choices[0][0], "then water can be poured in")
	g._choose(0)
	await wait(3.3)
	say(m.water > 2.8 and g.has.bottle < 0.1, "the bottle is in the radiator (%.1f l)" % m.water)
	await press(KEY_F)

	# a flat tyre
	await road()
	m.running = true
	m.air[0] = 0.05
	m.holes[0] = 0.1
	g.vel = Vector2.from_angle(g.yaw) * 9.0
	var y0: float = g.yaw
	await wait(1.0)
	say(wrapf(g.yaw - y0, -PI, PI) > 0.04, "a flat front left tyre pulls it to the left (%.0f degrees in a second)" % rad_to_deg(wrapf(g.yaw - y0, -PI, PI)))
	await still()
	await press(KEY_F)
	say("front left" in g.list_l.text, "it is seen from outside")
	await shot("flat")
	g._choose(0)
	await wait(7.4)
	say(m.air[0] == 1.0 and g.has.wheel == 0, "the spare is on, none left")
	await press(KEY_F)

	# the last of the petrol
	await road()
	m.heat = 85.0
	m.water = m.WATER
	m.fuel = 0.05
	key(KEY_W, true)
	t = 0.0
	while m.running and t < 20.0:
		await wait(0.1)
		t += 0.1
	key(KEY_W, false)
	say(m.why == "no fuel" and t > 0.5, "it runs dry and stops")
	await still()
	key(KEY_E, true)
	await wait(2.0)
	say(not m.running, "and does not start on nothing")
	key(KEY_E, false)
	await press(KEY_F)
	for i in g.choices.size():
		if "petrol" in g.choices[i][0]:
			g._choose(i)
			break
	await wait(4.4)
	say(m.fuel > 4.5 and g.has.can == 0, "a can poured in (%.1f l)" % m.fuel)
	await press(KEY_F)
	key(KEY_E, true)
	await wait(1.2)
	key(KEY_E, false)
	say(m.running, "it starts again")

	# what lies by the road
	for kind: String in ["can", "wheel", "well"]:
		for i in g.things.all.size():
			if g.things.all[i].kind == kind:
				g.pos = g.things.all[i].pos + Vector2(0.0, 3.2)
				g.yaw = 0.0
				await still()
				await wait(1.5)
				await shot("thing_" + kind)
				var n: int = g.things.all.size()
				await press(KEY_F)
				var c: int = g.choices.size() - 1
				say(c >= 0 and ("boot" in g.choices[c][0] or "well" in g.choices[c][0]), "by the %s: %s" % [kind, g.choices[c][0] if c >= 0 else "nothing"])
				g._choose(c)
				await wait(3.4)
				if kind == "well": say(g.has.bottle > 2.9, "the bottle is full")
				else: say(g.has[kind] == 1 and g.things.all.size() == n - 1, "it is in the boot")
				await press(KEY_F)
				break
	say(AudioServer.is_bus_mute(0), "it is silent")
	await press(KEY_M)
	say(not AudioServer.is_bus_mute(0), "M: the sound on")
	await press(KEY_M)
	say(AudioServer.is_bus_mute(0), "M again: off")

	# the head, round and back
	var l = g.lidar
	await road()
	say(not l.full and not l.large, "the window starts small")
	await press(KEY_TAB)
	await press(KEY_TAB)
	say(l.full and l.size == g.get_viewport().get_visible_rect().size and g.get_viewport().disable_3d, "Tab, twice: over the whole screen, the other view at rest")
	await press(KEY_TAB)
	say(not l.full and not l.large and not g.get_viewport().disable_3d, "once more: small again, the picture back")
	var seen := 0.0
	var h: float = l.head.x
	for i in 60:
		var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(-40, 0)
		Input.parse_input_event(e)
		await get_tree().process_frame
		seen += absf(wrapf(l.head.x - h, -PI, PI))
		h = l.head.x
	say(seen > TAU and seen < 8.0, "the mouse turns the head all the way round (%.0f degrees)" % rad_to_deg(seen))
	l.head = Vector2(2.6, 0.2)
	await wait(4.0)
	say(absf(l.head.x - 2.6) < 0.01, "standing, it stays where it looks")
	await press(KEY_C)
	await wait(1.2)
	say(l.head.length() < 0.03, "C: ahead again")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
