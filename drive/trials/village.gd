extends Node
## The village's goal, checked: godot --headless --path drive --fixed-fps 60 res://trials/village.tscn   (exit code 1: BAD)

var g: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "BAD ", what])
	bad += 0 if ok else 1


func wait(s: float) -> void:
	while s > 0.0:
		await get_tree().process_frame
		s -= get_process_delta_time()


func press(c: int) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = c
		e.keycode = c
		e.pressed = on
		Input.parse_input_event(e)
		await wait(0.2)


func at(p: Vector2) -> void:
	g.crew.me.pos = p
	await wait(0.2)


func at_car() -> void:
	await at(g.pos + Vector2.from_angle(g.yaw + PI / 2) * 1.5)


func pump(t, n: int) -> Vector2:
	return t.to_place(t.PUMPS[n] + Vector2(0, -0.9))


func shelf(t) -> Vector2:                                       # where it can be searched from
	for x in range(-80, 81, 5):
		for y in range(-80, 81, 5):
			var p: Vector2 = t.to_place(Vector2(x, y) * 0.1)
			if t.shelf(p) and t.pump(p) < 0:
				return p
	return Vector2.ZERO


func pick(what: String, s: float) -> void:
	for i in g.choices.size():
		if what in g.choices[i][0]:
			g._choose(i)
			await wait(s)
			return
	say(false, "\"%s\" is not offered: %s" % [what, g.choices])


func start(s: int) -> void:
	if g:
		g.queue_free()
		await wait(0.2)
	g = load("res://main.tscn").instantiate()
	g.place_dir = "res://data/petresti"
	g.whole = true
	g.motor.rng.seed = s
	add_child(g)
	await wait(0.2)


func _ready() -> void:
	# every start can be won: enough petrol, a wheel or a kit, tape, water; the car stands free, away from the pumps
	var worst := INF
	for s in 5:
		await start(100 + s)
		var o = g.goal
		var litres := 0.0
		var tape := 0
		var least := INF
		for q: float in g.crew.station.stock: litres += q
		for t: Dictionary in g.things.all: litres += 5.0 if t.kind == "can" else 0.0
		for i in g.crew.stops.houses.size():
			g.crew._house(i)
			for b: Dictionary in g.crew.houses[i].boxes:
				litres += 5.0 if b.loot == "can" else 0.0
				if b.loot == "tape":
					tape += 1
					least = minf(least, g.crew.houses[i].mid.distance_to(g.pos))
		worst = minf(worst, litres)
		say(litres > 25.0 and tape > 3 and g.place.free_at(g.pos) > 1.5 and g.pos.distance_to(o.at) > 180.0 and not o.ready(),
			"start %d: %.0f l about, %d rolls of tape (the nearest %.0f m away), %.0f m from the way out" % [s, litres, tape, least, g.pos.distance_to(o.at)])

	await start(7)
	var o = g.goal
	var m = g.motor
	var me = g.crew.me
	say(o.opening and o.card.visible, "the opening is shown")
	await press(KEY_SPACE)
	say(not o.opening and not o.card.visible and o.list.visible, "any key: the list of what is to be done")
	say("–" in o.list.text and not "✓" in o.list.text, "nothing done yet")
	await press(KEY_J)
	say(not o.list.visible, "J folds it")
	await press(KEY_J)
	say(g.vel.length() < 0.1 and m.air[1] < 0.2, "it stands, on a flat tyre")

	# the way out, unready
	g.pos = o.at
	g.yaw = o.ang
	await wait(0.4)
	say(o.asking and "not ready" in o.card.text, "at the way out it asks, and says what is missing")
	await press(KEY_2)
	say(not o.asking and o.stay, "2: not yet")
	await wait(0.5)
	say(not o.asking, "and it does not ask again there")
	g.pos = g.place.loop[60]
	await wait(0.4)

	# how far it would get, by what is wrong
	var far := func(w: String) -> void: say(w in o.reach()[1] and o.reach()[0] < o.NEXT, "%s (%.0f km)" % [o.reach()[1], o.reach()[0]])
	far.call("flat tyre")
	m.air[1] = 1.0; m.holes[1] = 0.0
	far.call("petrol")
	m.fuel = 20.0
	far.call("radiator ran dry")
	m.leak = 0.0
	far.call("too little water")
	m.water = 6.0
	far.call("no spare")
	say(not o.ready(), "still not ready")
	g.has.wheel = 1
	m.fuel = 6.0
	g.has.can = 2
	await wait(0.2)
	say(o.ready() and o.reach()[0] >= o.NEXT and "Ready" in o.list.text, "all done: ready, the cans counted")

	# leave
	g.pos = o.at
	await wait(0.4)
	say(o.asking and "is ready" in o.card.text, "at the way out again, ready")
	await press(KEY_1)
	say(o.over and o.km >= o.NEXT and "made it" in o.card.text, "it makes the 200 km")
	var p: Vector2 = g.pos
	await press(KEY_W)
	say(g.pos == p, "and the village is over")

	# a whole game, by what is offered alone (carried from place to place by the trial)
	await start(9)
	o = g.goal
	m = g.motor
	me = g.crew.me
	var t = g.crew.station
	await press(KEY_SPACE)
	g.pos = t.to_place(Vector2(2.7, 3.0))
	g.yaw = t.ang
	g.crew.use(me)
	await at(shelf(t))
	await pick("Search it", 2.6)
	say(g.crew.bag.kit == 1, "the station's shelf has a patch kit")
	for n in 2:
		await at(pump(t, n))
		while t.stock[n] > 0.0 and m.fuel < 11.0:
			await pick("into the car", 7.4)
	await at_car()
	await pick("Patch it", 8.4)
	say(o.tyres(), "the tyre patched")
	for i in g.things.all.size():
		if g.things.all[i].kind == "wheel":
			await at(g.things.all[i].pos + Vector2(0.8, 0))
			await pick("Pick it up", 1.2)
			break
	await at_car()
	await pick("in the boot", 1.8)
	say(g.has.wheel == 1, "the wheel from by the road is in the boot")
	var chests := 0
	for i in g.crew.stops.houses.size():                        # house after house, until there is enough
		if g.crew.bag.tape > 0 and o.petrol() >= 16.0:
			break
		g.crew.act(me, "enter", i)
		var h = g.crew.houses[i]
		for b in h.boxes.size():
			if h.boxes[b].loot in ["tape", "can"] and me.hands == "" and not (h.boxes[b].loot == "tape" and g.crew.bag.tape > 0):
				g.crew.act(me, "search", b)
			chests += 1
		g.crew.act(me, "leave", i)
		if me.hands == "can":
			await at_car()
			await pick("in the boot", 1.8)
	say(g.crew.bag.tape > 0 and o.petrol() >= 16.0, "tape and petrol enough after %d chests and cupboards" % chests)
	await at_car()
	await pick("with tape", 6.4)
	for k in 4:
		if m.water > 5.4: break
		await at_car()
		await pick("Pour water", 3.4)
		if m.water > 5.4: break
		await pick("Take the water bottle", 1.8)
		for i in g.things.all.size():
			if g.things.all[i].kind == "well": await at(g.things.all[i].pos + Vector2(1.3, 0))
		await pick("Fill the bottle", 3.4)
		await at_car()
		await pick("in the boot", 1.8)
	print("      ", o.needs())
	say(o.ready(), "ready")
	g.crew.use(me)
	g.pos = o.at
	await wait(0.4)
	await press(KEY_1)
	say(o.over and o.km >= o.NEXT, "and it leaves for the next place")

	# leave unready, on foot nothing is asked
	await start(8)
	o = g.goal
	await press(KEY_SPACE)
	g.crew.act(g.crew.me, "out", 0)
	g.crew.me.pos = o.at
	await wait(0.4)
	say(not o.asking, "on foot the way out asks nothing")
	g.crew.act(g.crew.me, "in", 0)
	g.pos = o.at
	await wait(0.4)
	await press(KEY_1)
	say(o.over and o.km < 20.0 and "You got" in o.card.text, "left on a flat tyre: %d km" % roundi(o.km))
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
