extends Node
## The houses built stage by stage, tried: --headless --path drive --fixed-fps 60 res://trials/houses.tscn (exit code: what went wrong)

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


func shown(k: Vector2i) -> Image:                            # a square's picture, when all that was asked is laid
	var until := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var l: Variant = g.wide.laid.get(k)
		if l != null and l.turn == g.wide.houses.turned.get(k, 0) and l.kind == g.wide._wants(k): break
	return g.wide.laid[k].pic.get_image()


func differ(a: Image, b: Image) -> int:                      # of the dots at every tenth place, how many
	var n := 0
	for y in range(0, a.get_height(), 10):
		for x in range(0, a.get_width(), 10):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			n += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.03)
	return n


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	var h: RefCounted = g.wide.houses
	var k := Vector2i(1, 8)
	g.pos = Vector2(158, -262)
	g.spider.round_at = Vector2.INF
	g.spider.put()
	for i in 30: await get_tree().process_frame
	var box: Dictionary = g.spider.crates.all[3]             # (they are built out of a container near them)
	box.slot = -1
	box.pos = Vector2(168, -285)
	g.spider.crates._show()
	say(h.all.size() == 6 and h.all.all(func(a: Dictionary) -> bool: return a.stage == 0), "%d houses, all under the woods at first" % h.all.size())
	var ruins := await shown(k)
	var low: float = g.spider.homes[int(h.all[1].homes[0]) * 6 + 5]
	await press(KEY_G)
	var today := await shown(k)
	var map: Image = g.wide._image("%s/s/%d_%d.webp" % [g.place.d.dir, k.x, k.y])
	map.convert(Image.FORMAT_RGBA8)
	while map.get_width() > today.get_width(): map.shrink_x2()
	say(differ(today, map) == 0, "finished, the picture is today's map: %d dots differ" % differ(today, map))
	say(differ(ruins, today) > 100, "under the woods it is not: %d dots differ" % differ(ruins, today))
	var ruin_: float = low * h.HIGH[1] / h.HIGH[0]
	low = g.spider.homes[int(h.all[1].homes[0]) * 6 + 5]
	say(ruin_ < low - 0.5, "a ruin is lower than its house: %.1f, %.1f" % [ruin_, low])
	await press(KEY_G)
	await shown(k)
	var was := ruins
	var stood := 0
	for n in 8:                                              # (the two in reach: four stages each)
		var wild: bool = h.all.filter(func(a: Dictionary) -> bool: return a.stage == 0 and a.at.distance_to(g.pos) < h.NEAR).size() == 2 - n / 4 and n % 4 == 0
		await press(KEY_I)
		if wild:                                             # (the drones go round it first)
			var b: RefCounted = g.spider.balls
			var s := 0
			while not b.job.is_empty() and s < 90 * 60:
				await get_tree().physics_frame
				s += 1
			say(b.job.is_empty() and s < 60 * 60, "its woods are cleared by the drones in %d s, %d m3 of timber" % [s / 60, roundi(h.timber)])
			while not b.balls.all(func(a: Dictionary) -> bool: return a.now == b.IN) and s < 120 * 60:
				await get_tree().physics_frame
				s += 1
			say(b.balls.all(func(a: Dictionary) -> bool: return a.now == b.IN), "and are back in after %d s" % [s / 60])
		elif n % 4 != 0:                                     # (a stage of it: until the drones have brought enough)
			var b: RefCounted = g.spider.balls
			var s := 0
			var sum := func() -> int: return h.all.reduce(func(a: int, c: Dictionary) -> int: return a + c.stage, 0)
			if n % 4 == 1: stood = sum.call()
			box.has = maxf(box.has, 2.0)                     # (one that does not run out)
			box.slot = -1
			box.fold = 0.0
			while sum.call() < stood + n % 4 and s < 90 * 60:
				await get_tree().physics_frame
				s += 1
			say(sum.call() >= stood + n % 4, "built on after %d s" % [s / 60])
			while n % 4 == 3 and not (b.job.is_empty() and b.balls.all(func(a: Dictionary) -> bool: return a.now == b.IN)) and s < 180 * 60:
				await get_tree().physics_frame
				s += 1
		var t := Time.get_ticks_msec()
		var q := await shown(Vector2i(2 if n < 4 else 1, 8))
		if n >= 4: say(differ(was, q) > 20, "a stage is seen: %d dots differ, %d ms" % [differ(was, q), Time.get_ticks_msec() - t])
		if n >= 4: was = q
	say(h.all.filter(func(a: Dictionary) -> bool: return a.stage == h.DONE).size() == 2, "I eight times: two houses finished, the others ruins")
	await press(KEY_I)
	say(h.all.filter(func(a: Dictionary) -> bool: return a.stage > 0).size() == 2, "no more to build in reach")
	print("bad: ", bad)
	get_tree().quit(bad)
