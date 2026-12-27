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


func pick(what: String, s := 1.2) -> void:               # one of the things listed, by its words; and the time it takes
	for i in g.choices.size():
		if what in g.choices[i][0]:
			g._choose(i)
			await wait(s)
			return
	say(false, "\"%s\" is not offered: %s" % [what, g.choices])


## where one gets to in a house from its door (its own metres)
func reach(h) -> Array:
	var go := [h.to_local2(h.by_door())]
	var was := {}
	while go.size():
		var p: Vector2 = go.pop_back()
		var k := Vector2i((p / 0.2).round())
		if was.has(k):
			continue
		was[k] = p
		for d: Vector2 in [Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)]:
			var q: Vector2 = Vector2(k) * 0.2 + d
			if h.to_local2(h.hold(h.to_place(q))).distance_to(q) < 0.02:
				go.append(q)
	return was.values()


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
	g.place_dir = "res://data/petresti"
	g.no_goal = true
	g.whole = true
	add_child(g)
	var m = g.motor
	var me = g.crew.me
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
	say(g.crew.me.seat < 0 and "too hot" in g.list_l.text, "out of it: the radiator is too hot to open")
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
		if "Pour a can" in g.choices[i][0]:
			g._choose(i)
			break
	await wait(4.4)
	say(m.fuel > 4.5 and g.has.can == 0, "a can poured in (%.1f l)" % m.fuel)
	await press(KEY_F)
	key(KEY_E, true)
	await wait(1.2)
	key(KEY_E, false)
	say(m.running, "it starts again")

	# what lies by the road: out, to it, back with it
	var c = g.crew
	for kind: String in ["can", "wheel", "well"]:
		for i in g.things.all.size():
			if g.things.all[i].kind != kind:
				continue
			await road()
			await press(KEY_F)
			if kind == "well":
				await pick("Take the water bottle")
			me.pos = g.things.all[i].pos + Vector2(0.9, 0.0)
			await wait(1.0)
			await shot("thing_" + kind)
			await pick("Fill the bottle" if kind == "well" else "Pick it up", 3.4)
			if kind == "well": say(g.has.bottle > 2.9, "the bottle is full")
			else: say(me.hands == kind, "the %s is in the hands" % kind)
			me.pos = g.pos + Vector2.from_angle(g.yaw + PI / 2) * 1.3
			await wait(0.3)
			await press(KEY_F)
			say(me.seat < 0, "hands full: one does not get in")
			var n = g.has.get(kind, 0)
			await pick("Put ")
			say(me.hands == "" and (kind == "well" or g.has[kind] == n + 1), "it is in the boot")
			await press(KEY_F)
			say(me.seat == 0, "and in again")
			break

	# the view from the seat: its three looks
	await press(KEY_V)
	var looks := []
	for i in 4:
		looks.append([g.lidar.visible, g.lidar.style, g.lidar.cam.cull_mask])
		await press(KEY_L)
	say(looks == [[true, 0, 10], [true, 1, 6], [true, 2, 6], [true, 0, 10]], "L: painted, LiDAR calm, LiDAR echo, painted")
	while g.lidar.style != 0: await press(KEY_L)
	await press(KEY_V)

	# the day: it goes on by itself, faster with T; the sun, then the moon and the lamps
	var day = g.lidar.painted.day
	day.hour = 12.0
	await wait(3.0)
	say(absf(day.hour - 12.0 - 3.0 * day.PACE) < 0.002 and day.alt > 35.0 and day.now.lamp == 0.0 and not day.moon, "noon: the sun %d degrees high, time goes on" % roundi(day.alt))
	key(KEY_T, true)
	await wait(2.0)
	key(KEY_T, false)
	await wait(0.2)
	say(absf(day.hour - 13.2) < 0.1 and not day.rush, "T, held two seconds: %s" % day.clock())
	day.hour = 21.0
	await wait(0.2)
	say(day.moon and day.now.lamp == 1.0 and day.now.home_lit > 0.5 and day.to_light.y > 0.2, "nine in the evening: the moon, the headlights, lit windows")
	day.hour = 23.999
	await wait(1.0)
	say(day.hour < 0.1, "after midnight: %s" % day.clock())
	day.hour = 16.5

	# on foot: the walls, the car, the way one looks
	await road()
	await press(KEY_F)
	say(me.visible and g.lidar.foot and g.lidar.hull.visible and not g.lidar.cabin.visible, "out of it: a person beside, the car seen from outside")
	var from: Vector2 = me.pos
	await press(KEY_V)
	me.yaw = g.yaw + PI / 2
	key(KEY_W, true)
	await wait(1.0)
	key(KEY_W, false)
	say((me.pos - from).normalized().dot(Vector2.from_angle(me.yaw)) > 0.9 and me.pos.distance_to(from) > 1.0, "W walks where one looks (%.1f m in a second)" % me.pos.distance_to(from))
	me.yaw = (g.pos - me.pos).angle()
	key(KEY_W, true)
	await wait(4.0)
	key(KEY_W, false)
	say(c.car_gap(me.pos) > 0.2, "the car stops one (%.2f m from it)" % c.car_gap(me.pos))

	# every house: its door lets one in, nothing traps one, what is in it can be reached
	var bad_in := 0
	var bad_box := 0
	var boxes := 0
	for i in c.stops.houses.size():
		me.home = -1
		me.pos = Vector2(c.stops.houses[i].step[0], c.stops.houses[i].step[1])
		c.act(me, "enter", c.at_door(me))
		var h = c.houses[me.home]
		var seen := reach(h)
		if me.pos.distance_to(h.hold(me.pos)) > 0.02 or c.at_door(me) != me.home:
			bad_in += 1
		for b: Dictionary in h.boxes:
			boxes += 1
			var ok := false
			for q: Vector2 in seen:
				ok = ok or q.distance_to(q.clamp(b.rect.position, b.rect.end)) < 0.9
			if not ok:
				bad_box += 1
				print("     house ", i, ": the ", b.name, " cannot be reached; half ", h.a, " ", h.b)
		c.act(me, "leave", me.home)
	say(bad_in == 0, "%d houses let one in and out" % c.stops.houses.size())
	say(bad_box == 0, "all their %d chests, cupboards and the like can be reached" % boxes)

	# one house, by the keys
	var hi := 0
	for i in c.stops.houses.size():
		if c.stops.houses[i].at[0] == -87.92: hi = i
	me.pos = Vector2(c.stops.houses[hi].step[0], c.stops.houses[hi].step[1])
	await wait(0.3)
	say("go in" in g.hint_l.text, "before a door: F goes in")
	await press(KEY_F)
	await wait(0.8)
	say(me.home == hi and c.open > 0.99, "in; the house is open in the picture")
	await wait(1.5)
	await shot("house")
	var h = c.houses[hi]
	me.yaw = h.ang - PI / 2
	key(KEY_W, true)
	await wait(1.5)
	key(KEY_W, false)
	say(me.home == hi and h.to_local2(me.pos).y > -h.b, "its walls hold")
	h.boxes[0].loot = "tape"
	me.pos = h.to_place(h.boxes[0].rect.get_center() - Vector2(0, h.boxes[0].rect.size.y * 0.5 + 0.4))
	me.yaw = h.ang + PI / 2
	await wait(1.5)
	await shot("search")
	await pick("Search it", 2.6)
	say(c.bag.tape == 1 and h.boxes[0].searched, "the chest searched: a roll of tape")
	await shot("found")
	me.pos = h.by_door()
	await wait(0.2)
	await press(KEY_F)
	await wait(0.8)
	say(me.home == -1 and c.open == 0.0 and not h.visible, "out again, the house closed")

	# the petrol station
	say(c.station != null, "there is a petrol station")
	g.pos = c.station.to_place(Vector2(2.7, 3.0))
	g.yaw = c.station.ang
	await still()
	say(g.place.free_at(g.pos) > 0.8, "the car stands by the pumps")
	m.fuel = 2.0
	m.stop()
	c.station.stock = [5.0, 10.0]
	me.pos = c.station.to_place(Vector2(1.2, 1.7))
	await wait(1.5)
	await shot("station")
	await pick("Crank petrol into the car", 7.4)
	say(m.fuel > 6.9 and c.station.stock[0] == 0.0, "five litres cranked into the car")
	await wait(0.2)
	say("empty" in g.list_l.text, "then that pump is empty")
	me.hands = "empty"
	me.pos = c.station.to_place(Vector2(4.2, 1.7))
	await wait(0.3)
	await pick("Crank petrol into the can", 7.4)
	say(me.hands == "can", "an empty can filled at the other")
	me.hands = ""
	me.pos = c.station.to_place(Vector2(-0.8, -2.6))
	await wait(0.3)
	await pick("Search it", 2.6)
	say(c.bag.kit == 1, "a patch kit on the shelf")
	m.air[2] = 0.1
	m.holes[2] = 0.1
	m.leak = 0.05
	me.pos = g.pos + Vector2.from_angle(g.yaw + PI / 2) * 1.3
	await wait(0.3)
	await pick("Patch it", 8.4)
	say(m.air[2] == 1.0 and c.bag.kit == 0, "the tyre patched")
	await pick("Bind the split hose with tape", 6.4)
	say(m.leak == 0.0 and c.bag.tape == 0, "the hose bound for good")

	# two in the car
	var two = c.join(Color(0.3, 0.1, 0.1))
	say(two.seat == 1, "a second one sits beside")
	c.act(two, "out", 0)
	two.ask = {"move": Vector2(1, 0), "run": false}
	await wait(1.0)
	say(two.visible and two.seat < 0 and two.speed > 0.5, "gets out and walks by its own orders")
	two.ask = {"move": Vector2.ZERO, "run": false}
	await press(KEY_F)
	say(me.seat == 0, "the first one is at the wheel")
	c.act(two, "in", 0)
	say(two.seat == 1, "the second one beside again")

	say(AudioServer.is_bus_mute(0), "it is silent")
	await press(KEY_M)
	say(not AudioServer.is_bus_mute(0), "M: the sound on")
	await press(KEY_M)
	say(AudioServer.is_bus_mute(0), "M again: off")

	# the head, round and back
	var l = g.lidar
	if l.visible: await press(KEY_V)
	await road()
	say(not l.visible and not g.get_viewport().disable_3d and l.view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "from above: the seat's view at rest")
	await press(KEY_V)
	say(l.visible and l.size == g.get_viewport().get_visible_rect().size and g.get_viewport().disable_3d, "V: from the seat, over the whole screen, the other at rest")
	await press(KEY_V)
	say(not l.visible and not g.get_viewport().disable_3d, "V again: from above")
	await press(KEY_V)
	var seen := 0.0
	var hx: float = l.head.x
	for i in 60:
		var e := InputEventMouseMotion.new()
		e.screen_relative = Vector2(-40, 0)
		Input.parse_input_event(e)
		await get_tree().process_frame
		seen += absf(wrapf(l.head.x - hx, -PI, PI))
		hx = l.head.x
	say(seen > TAU and seen < 8.0, "the mouse turns the head all the way round (%.0f degrees)" % rad_to_deg(seen))
	l.head = Vector2(2.6, 0.2)
	await wait(4.0)
	say(absf(l.head.x - 2.6) < 0.01, "standing, it stays where it looks")
	await press(KEY_C)
	await wait(1.2)
	say(l.head.length() < 0.03, "C: ahead again")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
