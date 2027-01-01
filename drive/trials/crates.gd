extends Node
## Its containers: set down, taken up, emptied; what keeps one from being set down; the machine lighter with each.

var g: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("ok    " if ok else "BAD   ", what)
	bad += int(not ok)


func press(k: int) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func until(f: Callable, sec: float) -> float:
	for i in int(sec * Engine.physics_ticks_per_second):
		if f.call(): return i / float(Engine.physics_ticks_per_second)
		await get_tree().physics_frame
	return sec


func put(p: Vector2, yaw: float) -> void:
	g.pos = p; g.yaw = yaw; g.vel = Vector2.ZERO; g.spider.speed = 0.0
	g.spider.round_at = Vector2.INF; g.spider.put()
	for i in 20: await get_tree().physics_frame


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	var s = g.spider
	var c = s.crates
	say(c.aboard().size() == 4 and absf(g.tons - 14.0) < 0.01, "four on board, %.1f t" % g.tons)
	await put(Vector2(800, 200), 0.0)
	var z0: float = s.z
	var was := Vector3.INF
	var jump := 0.0
	for n in 4:
		await press(KEY_B)
		say(c.busy(), "B: one is let down")
		was = Vector3.INF
		while c.busy():
			await get_tree().process_frame
			if c.moves.is_empty() or c.moves.box.slot != -3: continue
			var at: Vector3 = c.moves.box.node.position
			if was != Vector3.INF: jump = maxf(jump, at.distance_to(was))
			was = at
		var b: Dictionary = c.all[3 - n]
		say(b.slot == -1 and absf(g.tons - 3.5 * (3 - n)) < 0.01 and b.node.visible and not b.on[0].visible, "on the ground, the machine %.1f t: %s" % [g.tons, s.rolls.said])
		if n == 0:
			var at2: Variant = c._spot()
			say(at2 is String or at2[0].distance_to(b.pos) > 8.0, "the next not on top of it: %s" % [at2])
		if n < 3:
			var from: Vector2 = g.pos
			for k in 60 * 4: s.step(1 / 60.0, 1.0, 0.0, 0.0, false)
			for k in 60 * 3: s.step(1 / 60.0, 0.0, 1.0 if s.speed > 0.3 else 0.0, 0.0, true)
			say(from.distance_to(g.pos) > 8.0, "on by %.0f m" % from.distance_to(g.pos))
	say(jump < 1.0, "none jumps: %.2f m a frame at most" % jump)
	await press(KEY_B)
	say(not c.busy(), "none left: " + s.rolls.said)
	for i in 90: await get_tree().physics_frame
	say(s.z > z0 + 1.0, "it stands %.1f m higher without them" % (s.z - z0))
	# no foot on one, walking over them
	var on := 0
	var last: Vector2 = c.all[3].pos
	await put(c.all[0].pos + Vector2(25, 0), PI)
	for k in 60 * 14:
		s.step(1 / 60.0, 0.5, 0.0, 0.0, false)
		for l in s.legs: on += int(l.t < 0.0 and c.touches(Vector2(l.foot.x, l.foot.y), 0.0))
	say(on == 0, "no foot stands on one, walking over them to %.0f m from the first" % g.pos.distance_to(last))
	# taken up again
	await put(last + Vector2(12, 3), 0.0)
	await press(KEY_V)
	say(c.busy(), "V: taken up")
	await until(func() -> bool: return not c.busy(), 10.0)
	say(c.all[3].slot == 0 and absf(g.tons - 3.5) < 0.01, "on board in the first place, %.1f t" % g.tons)
	# begun, it stays; emptied, it is gone
	var b2: Dictionary = c.all[2]
	await put(b2.pos + Vector2(12, 3), 0.0)
	for b: Dictionary in c.standing(): c.take(b, 0.5)        # (a full one near by it would take)
	await press(KEY_V)
	say(not c.busy(), "one that is begun is not taken up: " + s.rolls.said)
	var b1: Dictionary = c.all[1]
	c.take(b1, 9.0)
	say(b1.slot == -1, "emptied, it folds up")
	await until(func() -> bool: return b1.slot == -2, 5.0)
	say(b1.slot == -2 and not b1.node.visible and not c.touches(b1.pos), "and is gone: %s" % [[b1.slot, b1.fold, b1.has, b1.node.visible, c.touches(b1.pos)]])
	s.crates.take(c.all[3], 9.0)
	await until(func() -> bool: return c.all[3].slot == -2, 5.0)
	say(c.aboard().is_empty() and g.tons == 0.0, "on board too: %s, %.2f t" % [c.all.map(func(b: Dictionary) -> Array: return [b.slot, b.has]), g.tons])
	# on wheels it stops at one
	await put(c.all[2].pos + Vector2(-32, 0), 0.0)
	s.rolls.change()
	await until(func() -> bool: return s.rolls.t >= 1.0, 12.0)
	var deep := 0.0
	for k in 60 * 8:
		s.step(1 / 60.0, 1.0, 0.0, 0.0, false)
		deep = maxf(deep, float(c.touches(g.pos + Vector2(9.0, 0).rotated(g.yaw), -0.6)))
	say(s.rolls.t >= 1.0 and deep == 0.0, "on its wheels it does not roll through one")
	# where it may not stand
	for k: Vector2i in g.wide.wood.parcels: g.wide.wood.clear_(k)      # (the woods felled)
	await put(Vector2(130, -262), 0.0)
	c.fill(4)
	for k in 3:
		await press(KEY_B)
		say(c.busy() or k > 0 and s.rolls.said != "", "among the houses, number %d: %s" % [k + 1, "set down" if c.busy() else s.rolls.said])
		await until(func() -> bool: return not c.busy(), 8.0)
	for a in c.standing(): for h: int in s.round_[0]: for q: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]: if s._wall(h, a.pos + (q * c.HALF).rotated(a.yaw))[0] < 0.0: say(false, "one stands in a house")
	s._look()
	var h0: int = s.round_[0][0]
	say(c._why(Vector2(s.homes[h0 * 6], s.homes[h0 * 6 + 1]), 0.0) != "", "not on a house")
	print("bad: ", bad)
	get_tree().quit(bad)
