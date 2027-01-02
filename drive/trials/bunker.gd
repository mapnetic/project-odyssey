extends Node
## The bunker and the six parts: chosen, fitted, kept, and what each does. Also with: -- --place res://data/pecineagu

var g: Node
var s: RefCounted
var b: RefCounted
var bad := 0


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "BAD   ", what)
	bad += int(not ok)


func press(k: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	g._unhandled_input(e)
	await get_tree().process_frame


func wait(sec: float) -> void: for i in int(sec * Engine.physics_ticks_per_second): await get_tree().physics_frame


func put(p: Vector2, yaw: float) -> void:
	g.pos = p; g.yaw = yaw; g.vel = Vector2.ZERO
	s.round_at = Vector2.INF; s.put()


func flight(id: Array, boxes: int) -> float:                  # how far it comes down from the hill, m
	s.parts.wear(id)
	s.crates.fill(boxes)
	put(Vector2(680, 280), deg_to_rad(-135.0))
	await wait(0.3)
	var from: Vector2 = g.pos
	await press(KEY_F)
	await wait(0.2)
	if s.glide.now == 0: return 0.0
	var long := 0.0
	for i in 240 * Engine.physics_ticks_per_second:
		from = g.pos
		await get_tree().physics_frame
		long += from.distance_to(g.pos)
		if s.glide.now == 0: break
	print("      ", id, " ", boxes, ": ", roundi(long), " m, ", snappedf(s.glide.told.secs, 0.1), " s, ends ", g.pos.round())
	return long


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	s = g.spider
	b = g.plan.bunker
	say(b.here and s.bunker == s.homes.size() / 6 - 1, "there is a bunker here, %d m from where a game begins" % b.pos.distance_to(g.pos))
	say(s._near(b.pos, 14.0)[0].size() == 1 and s._near(b.pos, 14.0)[1].is_empty(), "on free ground")
	await press(KEY_F11)
	await wait(0.5)
	say(b.near() and s.legs.all(func(l: Dictionary) -> bool: return s._wall(s.bunker, Vector2(l.foot.x, l.foot.y))[0] > 0.6), "F11: before it, no foot in it")
	await press(KEY_E)
	await wait(1.8)
	say(b.asking and b.card.visible and b.open == 1.0, "E: it asks, the doors open")
	for k: int in [KEY_1, KEY_2]: await press(k)
	say(b.free_ and b.want == ["fins", "hooks"] and b._new(b.want).is_empty(), "free, for testing: any two at once")
	b.want = []
	b.free_ = false                                           # (from here on by the progress)
	var f_: RefCounted = g.plan.finds
	await press(KEY_1)
	say(b.progress() == 0 and b.want.is_empty(), "at first none can be made: " + s.rolls.said)
	for i in 2: f_.all[i].got = true
	await press(KEY_1)
	await press(KEY_2)
	await press(KEY_3)
	say(b.can() == 2 and b.want == ["fins", "hooks"], "two things found: two parts, no third")
	b.places = {"elsewhere": 2}
	say(b.progress() == 4 and b.can() == 3, "what was done in the other place counts too")
	await press(KEY_3)
	say(b.want == ["hooks", "seals"], "the third takes the first one's place: %s" % [b.want])
	await press(KEY_2)
	await press(KEY_5)
	await press(KEY_1)
	say(b.want == ["seals", "ear"] if b.can() - 2 == 0 else b.want == ["ear", "fins"], "chosen: %s" % [b.want])
	b.want = ["seals", "ear"]
	var z: float = s.z
	await press(KEY_E)
	await wait(1.5)
	say(b.busy() and s.z < z - 2.5, "it crouches: %.1f m lower" % (z - s.z))
	await wait(2.8)
	say(not b.busy() and not b.card.visible and s.parts.on == ["seals", "ear"], "fitted: " + s.rolls.said)
	say(b.made == ["seals", "ear"], "those two are made, and stay: %s" % [b.made])
	say(s.parts.leg_n.seals[1][0].visible and s.parts.hull_n.ear[0].visible and not s.parts.hull_n.sail[0].visible, "those and no others are seen")
	await wait(3.0)
	say(absf(s.z - z) < 0.8 and b.open == 0.0, "it stands again, the doors are shut")
	# what each does
	var p := Vector2.ZERO
	var rock := Vector2.ZERO
	for i in 4000:
		var q: Vector2 = g.pos + Vector2.from_angle(i * 2.4) * sqrt(i) * 9.0
		if s.ground_.deep_at(q) > 0.5: p = q
		if s.ground_.loose_at(q) > s.ground_.loose_at(rock): rock = q
	s.ground_.load_ = 1.0
	s.parts.wear([])
	var was := [s.ground_.deep_at(p), s.ground_.loose_at(rock), g.plan.finds.hears(), s.by_load(s.FAST)]
	s.parts.wear(["fins", "hooks"])
	say(s.ground_.deep_at(p) < was[0] * 0.5 and s.ground_.loose_at(rock) < was[1] * 0.4 and was[1] > 0.2, "fins: %.1f m in, not %.1f; hooks: %.2f, not %.2f" % [s.ground_.deep_at(p), was[0], s.ground_.loose_at(rock), was[1]])
	s.parts.wear(["ear"])
	say(g.plan.finds.hears() == 1500.0 and was[2] == 900.0, "the aerial: it hears from 1,500 m")
	s.crates.fill(4)
	s.parts.wear([])
	await wait(2.5)
	var slow: float = s.by_load(s.FAST)
	s.parts.wear(["motors"])
	await wait(0.2)
	say(s.by_load(s.FAST) > slow * 1.2, "motors, 14 t: %.1f m/s, not %.1f" % [s.by_load(s.FAST), slow])
	if g.place.water:
		s.parts.wear([])
		var v: float = g.place.water.pace(2.5)
		s.parts.wear(["seals"])
		say(g.place.water.pace(2.5) == 1.0 and v < 0.8, "sealed: in 2.5 m of water at its full pace, not %.2f of it" % v)
	if "magura" in g.place_dir:
		var a: float = await flight([], 0)
		var c: float = await flight(["sail"], 0)
		var d: float = await flight(["sail"], 1)
		var e: float = await flight([], 1)
		say(c > a * 1.2 and d > a * 0.9 and e == 0.0, "down the hill: %d m; with the larger skin %d, with a container too %d; without it, with a container: not at all" % [a, c, d])
	# kept
	s.parts.wear(["sail", "motors"])
	b.keep("user://trial_machine.save")
	s.parts.wear([])
	b.again("user://trial_machine.save")
	say(s.parts.on == ["sail", "motors"] and b.made == ["seals", "ear"] and b.places.has("elsewhere"), "kept, and worn again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trial_machine.save"))
	say(g.plan.save("user://trial_b.save") and g.plan.load_("user://trial_b.save"), "the place is kept as before")
	var f := FileAccess.open("user://trial_b.save", FileAccess.READ)
	say(f.get_var().homes == s.homes.size() - 6, "an older game still fits: the bunker is not counted")
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://trial_b.save"))
	b.forget()
	say(s.parts.on.is_empty() and b.made.is_empty(), "a new game: it wears nothing")
	# it cannot be walked through
	put(b._at(70.0, 0.0), b.yaw + PI)
	s.crates.fill(0)
	for i in 60 * 12:
		await get_tree().physics_frame
		s.step(1.0 / 60.0, 1.0, 0.0, 0.0, false)
	say(s.hurt.is_empty(), "going at it: over it, or stopped; no house is counted as damaged")
	print("bad: ", bad)
	get_tree().quit(bad)
