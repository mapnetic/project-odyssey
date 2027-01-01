extends Node
## The machine's two round drones, tried: --headless --path drive --fixed-fps 60 res://trials/balls.tscn (exit code: what went wrong)

var bad := 0
var g: Node
var s: RefCounted
var b: RefCounted


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func x() -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_X
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func put(at: Vector2) -> void:
	g.pos = at
	g.yaw = 0.0
	s.round_at = Vector2.INF
	s.put()
	for i in 8: await get_tree().process_frame


## until both are in and stay there, or so many s; [s, the farthest one was, how often each state was seen]
func watch(sec: float) -> Array:
	var far := 0.0
	var states := {}
	var most := 0
	for k in int(sec * 60):
		await get_tree().physics_frame
		var t := Time.get_ticks_usec()
		b.step(0.0)
		most = maxi(most, Time.get_ticks_usec() - t)
		for a: Dictionary in b.balls:
			far = maxf(far, a.pos.distance_to(g.pos))
			states[a.now] = states.get(a.now, 0) + 1
			if not a.pos.is_finite() or not is_finite(a.z): bad += 1
		if k > 120 and not b.out and b.balls.all(func(a: Dictionary) -> bool: return a.now == b.IN): return [k / 60.0, far, states, most]
	return [sec, far, states, most]


func count(what: int) -> int:                                # points of the roads within 150 m that are so now
	var n := 0
	for i in b.at.size(): if b.at[i].distance_to(g.pos) < 150.0 and g.place.state_at(b.at[i]) == what: n += 1
	return n


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 20: await get_tree().process_frame
	s = g.spider
	s.crates.fill(0)
	b = s.balls
	await put(Vector2(130, -262))
	var t := Time.get_ticks_usec()
	b._map()
	print("the roads round it: %d points, %.0f ms" % [b.at.size(), (Time.get_ticks_usec() - t) / 1000.0])
	say(count(3) == 0, "nothing mended yet")
	var lost := count(1)
	await x()
	say(b.out, "X: they are let out")
	var r := await watch(170.0)
	say(b.told.cleared > 60 and count(3) == 0, "both clear: %d points in %.0f s (%d of %d within 150 m still lost), %d m from the machine at most" % [b.told.cleared, r[0], count(1), lost, r[1]])
	say(b.told.trips >= 3, "back to charge and out again: %d trips" % b.told.trips)
	print(b.told, r[2], " a step at most %.1f ms" % (r[3] / 1000.0))
	await x()
	r = await watch(60.0)
	say(not b.out and b.balls.all(func(a: Dictionary) -> bool: return a.now == b.IN), "X again: both back in after %.0f s" % r[0])
	s.crates.fill(1)
	await x()
	r = await watch(100.0)
	say(b.told.laid > 30 and count(3) > 20, "with materials the second one lays the road: %d points, %d there again" % [b.told.laid, count(3)])
	var states: Dictionary = r[2]
	g.place.lose(false)
	b.reset()
	await x()
	say(not b.out, "the roads whole: nothing to do: " + s.rolls.said)
	g.place.lose(true)
	# from many places: do they come back, is anything in a house
	b.told["in"] = 0.0
	b.told.hops = 0
	var stuck := 0
	var tried := 0
	for p: Vector2 in [Vector2(150, -330), Vector2(20, -350), Vector2(-60, -250), Vector2(250, -200), Vector2(90, -120)]:
		await put(p)
		if not b.out: b.change()
		if not b.out: continue
		tried += 1
		for k in 1500: b.step(1 / 60.0)
		b.change()
		for k in 3600: b.step(1 / 60.0)
		for a: Dictionary in b.balls: stuck += int(a.now != b.IN)
	say(tried > 2 and stuck == 0, "let out from %d other places, called back: %d not back, %d hops" % [tried, stuck, b.told.hops])
	say(b.told["in"] < 0.6, "off the roads round the houses: %.2f m into a wall at most" % b.told["in"])
	print("bad: ", bad)
	get_tree().quit(bad)
