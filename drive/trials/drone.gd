extends Node
## The drone and the fixed cameras: godot --headless --path drive --fixed-fps 60 res://trials/drone.tscn   (exit code 1: BAD)

var g: Node
var d: Node
var bad := 0


func say(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "BAD ", what])
	bad += 0 if ok else 1


func wait(s: float) -> void:
	while s > 0.0:
		await get_tree().process_frame
		s -= get_process_delta_time()


func tap(c: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = c; e.keycode = c; e.pressed = on
		Input.parse_input_event(e)
		await wait(0.1)


func hold(c: int, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = c; e.keycode = c; e.pressed = on
	Input.parse_input_event(e)


func keys(c: int, s: float) -> void:
	hold(c, true)
	await wait(s)
	hold(c, false)


func mouse(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by; e.screen_relative = by
	Input.parse_input_event(e)
	await get_tree().process_frame


func click() -> void:
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on
		Input.parse_input_event(e)
		await wait(0.1)


## flown to a place, by its aim and its power as a hand would; the least it kept over what stands below on the way
func go(to: Vector2, longest := 60.0) -> float:
	var least := INF
	while (d.p.distance_to(to) > 0.5 or d.v.length() > 0.5) and longest > 0.0:
		var far: float = d.p.distance_to(to)
		var off := wrapf((to - d.p).angle() - d.face, -PI, PI) if far > 0.5 else 0.0
		d.look = d.face + clampf(off, -d.LEAD, d.LEAD)
		d.throttle = 0.0 if far <= 0.5 else sqrt(minf(minf(sqrt(3.0 * far), far * 0.6) * maxf(cos(off), 0.0) ** 4, 14.0) / d.AHEAD)
		await get_tree().process_frame
		longest -= get_process_delta_time()
		if d.v.length() > 1.0: least = minf(least, d.alt - g.place.z_at(d.p) - d.top_at(d.p))
	d.throttle = 0.0
	await wait(1.0)
	return least


func _beside(to: Vector2) -> Vector2:                        # 9 m off, on open ground
	for i in 16:
		var o := Vector2.from_angle(TAU * i / 16) * 9.0
		if g.place.free_at(to + o) > 2.0 and d.top_at(to + o) < 0.5: return o
	return Vector2.ZERO


func _ready() -> void:
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await wait(0.5)
	d = g.drone
	say(d != null and not d.out() and d.loaded and d.left() == 4, "on the roof, a parcel under it, four yards")
	say(g.hint_l.text.begins_with("F: send the drone"), g.hint_l.text)
	g.vel = Vector2.from_angle(g.yaw) * 8.0
	await tap(KEY_F)
	say(not d.out(), "not from a car that moves")
	g.vel = Vector2.ZERO
	await wait(0.2)
	var car: Vector2 = g.pos
	await tap(KEY_F)
	await wait(3.0)
	# the operator's quadcopter: the mouse turns it, the power stays, sideways, up, down
	var was: float = d.face
	await mouse(Vector2(200, 0))
	await wait(2.0)
	say(absf(wrapf(d.face - was, -PI, PI) + 200 * d.PER_PX) < 0.03 and d.v.length() < 0.1, "the mouse 200 px right: it turns %.0f degrees right, where it hovers" % rad_to_deg(was - d.face))
	await mouse(Vector2(-3000, 0))
	say(absf(wrapf(d.look - d.face, -PI, PI) - d.LEAD) < 0.03, "a flick: the aim 35 degrees before its nose at most")
	await wait(2.0)
	await keys(KEY_W, 1.25)
	await wait(3.5)
	var fast: float = d.v.length()
	say(absf(d.throttle - 0.5) < 0.03 and absf(fast - 4.5) < 0.4 and absf(wrapf(d.v.angle() - d.face, -PI, PI)) < 0.05, "W for 1.25 s, let go: %.1f m/s where its nose is, and it stays so" % fast)
	await tap(KEY_X)
	await wait(4.0)
	say(d.v.length() < 0.2, "X: it stops")
	hold(KEY_D, true)
	await wait(2.0)
	var s_: float = d.v.rotated(-d.face).y
	hold(KEY_D, false)
	say(s_ < -5.0 and s_ > -8.1, "D: %.1f m/s to its right, its nose the same" % -s_)
	await wait(3.0)
	var h0: float = d.alt
	await keys(KEY_SPACE, 2.0)
	await wait(1.5)
	var h1: float = d.alt
	say(h1 - h0 > 7.0 and h1 - h0 < 13.0 and d.loaded, "Space for 2 s: up %.1f m, and it stays there" % (h1 - h0))
	await wait(1.5)
	say(absf(d.alt - h1) < 0.5, "its height held")
	await keys(KEY_CTRL, 1.5)
	await wait(1.0)
	say(d.alt < h1 - 4.0, "Ctrl: down")
	await tap(KEY_F)
	await wait(25.0)
	say(not d.out() and not d.held, "F: back on the roof, the mouse free")
	for n in 4:
		await tap(KEY_F)
		await wait(2.0)
		say(d.out() and d.h > 6.0, "up, %.1f m" % d.h)
		var y: Dictionary = d.yards[d.next]
		if n == 0:                                           # over a roof: not there
			await go(y.at + Vector2(0, 7.0))
			await click()
			say(d.state == d.FLYING and d.loaded and d.top_at(d.p) > 2.0, "over a roof it keeps the parcel")
		var least: float = await go(y.at + (_beside(y.at) if n == 1 else Vector2.ZERO))
		say(least > 0.5, "to No. %s, never nearer than %.1f m over roofs and trees" % [y.no, least])
		await click()
		await wait(6.0)
		if n == 1:                                           # beside the yard: taken up again
			say(not y.done and not d.loaded, "9 m off: not delivered")
			await go(d.parcels[-1].p)
			await click()
			await wait(6.0)
			say(d.loaded, "taken up again")
			await go(y.at)
			await click()
			await wait(6.0)
		say(y.done and not d.loaded, g.crew.me.said)
		await tap(KEY_F)
		var t := 0.0
		while d.out() and t < 40.0:
			await wait(0.1)
			t += 0.1
		await wait(0.1)
		say(not d.out() and d.loaded == (n < 3), "back on the roof in %.0f s" % t)
	say(g.pos.distance_to(car) < 1.0, "the car waited")
	await tap(KEY_F)
	await wait(1.0)
	d.throttle = 1.0
	await wait(25.0)
	d.throttle = 0.0
	say(d.p.distance_to(g.pos) < d.FAR + 1.0, "no farther than its radio reaches: %d m" % roundi(d.p.distance_to(g.pos)))
	await tap(KEY_C)
	say(g.lidar != null and g.lidar.visible and g.get_viewport().disable_3d, "C: its own camera, the picture not drawn meanwhile")
	await tap(KEY_C)
	say(not g.lidar.visible and not g.get_viewport().disable_3d, "C: from above again")
	await tap(KEY_F)
	await wait(30.0)
	await tap(KEY_C)
	say(g.lidar.visible and "FRONT" in g.eye_l.text, "C: the camera ahead")
	g.vel = Vector2.from_angle(g.yaw) * -2.0
	await wait(0.1)
	say("BACK" in g.eye_l.text, "backing: the camera behind")
	await tap(KEY_C)
	say(not g.lidar.visible and g.eye_l.text == "", "C: from above")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
