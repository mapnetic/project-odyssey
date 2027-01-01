extends Node
## The scout, the census, the clearing plan, a house built, all of it kept: --headless --path drive --fixed-fps 60 res://trials/plan.tscn (exit code: what went wrong)

const KEPT := "user://trial.save"
var bad := 0
var g: Node


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func press(k: int) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func until(ok: Callable, sec: float) -> float:               # how long it took in the game's time
	var n := 0
	while not ok.call() and n < sec * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		n += 1
	return float(n) / Engine.physics_ticks_per_second


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 60: await get_tree().process_frame
	var p = g.plan
	var w = g.wide.wood
	say(p != null and not p.keeps, "a trial does not touch the game kept")
	say(p.census()[0] == 0 and p.total > 15, "no census at first; the forest in %d parcels" % p.total)
	await press(KEY_P)
	say(not p.on, "no plan before the census: " + g.spider.rolls.said)
	g.pos = Vector2(33, -372)
	await press(KEY_Z)
	say(p.scout.now == p.scout.OUT, "the scout is out")
	var t := await until(func() -> bool: return p.scout.now == p.scout.IN, 150.0)
	say(t > 20.0 and t < 120.0, "and back after %.0f s" % t)
	var c: Array = p.census()
	say(c[0] > 12 and c[1] >= 4, "the census: %d houses, %d of them with building plans" % [c[0], c[1]])
	# the map, a house chosen on it
	await press(KEY_TAB)
	await get_tree().process_frame
	say(p.map.visible, "the map")
	var pick := -1
	for i in g.wide.houses.all.size(): if p._seen(i): pick = i
	say(p.click(p._on_map(p._frame(), g.wide.houses.all[pick].at)) and p.first == pick, "a click chooses a house: %d" % p.first)
	await press(KEY_TAB)
	# the plan
	var h: Dictionary = g.wide.houses.all[pick]
	g.pos = h.at + Vector2(22, -14)
	g.spider.round_at = Vector2.INF
	g.spider.put()
	p.scout.reset()
	await press(KEY_P)
	say(p.on, "the plan begins")
	var k := Vector2i((h.at / w.PARCEL).floor())
	var was: int = w.parcels[k]
	t = await until(func() -> bool: return w.parcels[k] <= 0, 100.0)
	say(w.parcels[k] == 0, "the chosen house's parcel first: %d trees in %.0f s" % [was, t])
	t = await until(func() -> bool: return h.stage == 1, 90.0)
	say(h.stage == 1, "then the woods over the house itself: %.0f s" % t)
	t = await until(func() -> bool: return p.felled() >= 3, 120.0)
	say(p.felled() >= 3, "and the next parcels: %d of %d" % [p.felled(), p.total])
	# built, of materials
	g.spider.crates.fill(0)
	await press(KEY_P)
	await until(func() -> bool: return g.wide.fell.now.is_empty() and g.spider.balls.job.is_empty(), 30.0)
	await press(KEY_I)
	say(h.stage == 1, "without materials nothing is built: " + g.spider.rolls.said)
	await until(func() -> bool: return g.spider.balls.balls.all(func(b: Dictionary) -> bool: return b.now == g.spider.balls.IN), 60.0)
	g.spider.crates.fill(4)
	var box: Dictionary = g.spider.crates.all[3]
	box.slot = -1
	box.pos = h.at + Vector2(24, -10)
	g.spider.crates._shadow(box)
	g.spider.crates._show()
	await press(KEY_I)
	t = await until(func() -> bool: return h.stage == 4, 120.0)
	say(absf(box.has) < 0.01, "a container builds it in %.0f s, %.2f t left: %s" % [t, box.has, g.spider.rolls.said])
	for i in 90: await get_tree().physics_frame
	say(h.stage == 4 and p.smoke.has(pick) and p.smoke[pick].emitting, "built, and smoke rises from it")
	# kept
	g.wide.mark(Vector2(160, -300), 5.0, 1)
	say(p.save(KEPT), "saved")
	var up: PackedByteArray = w.up.duplicate()
	var been: int = p.scout.been.size()
	var at: Vector2 = g.pos
	p.anew()
	say(g.spider.crates.aboard().size() == 4, "four containers on board again")
	say(p.census()[0] == 0 and h.stage == 0 and not w.up.has(0) and p.felled() == 0 and g.wide.done.is_empty(), "a new game: nothing known, all the trees stand")
	g.pos = Vector2(0, 0)
	say(p.load_(KEPT), "read again")
	say(g.spider.crates.aboard().size() == 3 and box.slot == -1 and box.has < 0.01, "its containers too")
	say(w.up == up and h.stage == 4 and p.census() == [c[0], c[1], 1] and p.scout.been.size() == been and g.pos == at and p.first == pick and p.felled() >= 3 and g.wide.done.size() > 0, "all of it as it was: %s" % [p.census()])
	p.gate()
	var near := INF
	for q: Vector2i in w.parcels: near = minf(near, ((Vector2(q) + Vector2(0.5, 0.5)) * w.PARCEL).distance_to(g.pos))
	say(near < p.REACH, "a game begins by the parcels: the nearest %.0f m away" % near)
	p.gate(true)
	for i in 600:
		await get_tree().process_frame
		if g.wide.known_at(g.pos): break
		OS.delay_msec(15)
	var from: float = g.pos.distance_to(Vector2(150, -290))
	say(from > 950.0 and from < 1050.0 and g.wide.known_at(g.pos) and g.wide.road_at(g.pos) == 1, "the far start: on the road at the zone's edge: %.0f m from its middle" % from)
	await press(KEY_Z)
	for i in 300: await get_tree().physics_frame
	g.spider.balls.at.clear()                                # (the round drones reckon their roads anew)
	for i in 300: await get_tree().physics_frame
	say(p.scout.now == p.scout.OUT and p.scout.pos.distance_to(g.pos) > 60.0, "there too the scout finds its way")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(KEPT))
	print("bad: ", bad)
	get_tree().quit(bad)
