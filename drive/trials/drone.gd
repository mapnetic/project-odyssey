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


## through its camera: the mouse turns it, the keys only while held
func by_camera() -> void:
	await tap(KEY_F)
	await wait(2.5)
	say(not d.held, "from above the mouse is free")
	await tap(KEY_C)
	say(d.eyed and d.held, "C: through its camera, the mouse has it")
	var f0: float = d.face
	await mouse(Vector2(1000, 0))
	await wait(0.5)
	say(absf(d.face - f0 + 1000 * d.PER_PX) < 0.02 and d.v.length() < 0.2, "the mouse 1000 px right: %.0f degrees, no limit" % rad_to_deg(f0 - d.face))
	await mouse(Vector2(-1000, 0))
	await wait(0.5)
	hold(KEY_W, true)
	await wait(0.15)
	var soon: float = d.v.length()
	var leant: float = d.tilt.dot(Vector2.from_angle(d.face))
	await wait(1.6)
	var fast: float = d.v.length()
	hold(KEY_W, false)
	say(soon < 0.6 and leant > 0.02 and fast > 4.5 and absf(wrapf(d.v.angle() - d.face, -PI, PI)) < 0.05, "W: it leans first, then goes where it looks, %.1f m/s" % fast)
	var from: Vector2 = d.p
	var t := 0.0
	var back := 0.0
	while d.v.length() > 0.3 and t < 9.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		back = minf(back, d.tilt.dot(Vector2.from_angle(d.face)))
	var far: float = d.p.distance_to(from)
	await wait(2.0)
	say(t < 3.0 and back < -0.1 and d.v.length() < 0.05, "W let go: it leans back and stops, %.1f s, %.1f m" % [t, far])
	hold(KEY_D, true)
	await wait(1.5)
	hold(KEY_D, false)
	say(d.v.rotated(-d.face).y < -4.0, "D: to its right, its nose the same")
	await wait(2.5)
	var h0: float = d.alt
	hold(KEY_SPACE, true)
	await wait(1.0)
	hold(KEY_SPACE, false)
	await wait(1.5)
	var h1: float = d.alt
	await wait(1.0)
	say(h1 - h0 > 3.0 and absf(d.alt - h1) < 0.3 and d.loaded, "Space: up %.1f m, and it stays there" % (h1 - h0))
	hold(KEY_CTRL, true)
	await wait(1.0)
	hold(KEY_CTRL, false)
	await wait(1.0)
	say(d.alt < h1 - 2.0, "Ctrl: down")
	d.p = g.pos + Vector2.from_angle(g.yaw) * 7.0
	await wait(0.5)
	await click()
	await wait(7.0)
	say(not d.loaded, "the left button: the parcel down")
	await click()
	await wait(7.0)
	say(d.loaded, "and up again")
	await tap(KEY_C)
	say(not d.eyed and not d.held, "C: from above, the mouse free")
	await tap(KEY_F)
	await wait(10.0)
	say(not d.out(), "on the roof")


## flown by hand to a place; the least it kept over what stands below on the way
func go(to: Vector2, longest := 40.0) -> float:
	var least := INF
	while d.p.distance_to(to) > 0.4 and longest > 0.0:
		d.test_keys = ((to - d.p) * 0.15).limit_length(1.0)
		await get_tree().process_frame
		longest -= get_process_delta_time()
		if d.v.length() > 1.0: least = minf(least, d.alt - g.place.z_at(d.p) - d.top_at(d.p))
	d.test_keys = Vector2.ZERO
	await wait(1.2)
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
	await by_camera()
	for n in 4:
		await tap(KEY_F)
		await wait(2.0)
		say(d.out() and d.h > 6.0, "up, %.1f m" % d.h)
		var y: Dictionary = d.yards[d.next]
		if n == 0:                                           # over a roof: not there
			await go(y.at + Vector2(0, 7.0))
			await tap(KEY_SPACE)
			say(d.state == d.FLYING and d.loaded and d.top_at(d.p) > 2.0, "over a roof it keeps the parcel")
		var least: float = await go(y.at + (_beside(y.at) if n == 1 else Vector2.ZERO))
		say(least > 0.5, "to No. %s, never nearer than %.1f m over roofs and trees" % [y.no, least])
		await tap(KEY_SPACE)
		await wait(6.0)
		if n == 1:                                           # beside the yard: taken up again
			say(not y.done and not d.loaded, "9 m off: not delivered")
			await go(d.parcels[-1].p)
			await tap(KEY_SPACE)
			await wait(6.0)
			say(d.loaded, "taken up again")
			await go(y.at)
			await tap(KEY_SPACE)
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
	d.test_keys = Vector2(1, 0)
	await wait(25.0)
	d.test_keys = Vector2.ZERO
	say(d.p.distance_to(g.pos) < d.FAR + 1.0, "no farther than its radio reaches: %d m" % roundi(d.p.distance_to(g.pos)))
	await tap(KEY_C)
	say(g.lidar != null and g.lidar.visible and g.get_viewport().disable_3d, "C: its own camera, the picture not drawn meanwhile")
	await tap(KEY_C)
	say(not g.lidar.visible and not g.get_viewport().disable_3d, "C: from above again")
	await tap(KEY_F)
	await wait(30.0)
	await tap(KEY_C)
	var off: Vector3 = g.lidar.cam.position - g.body.position
	say(g.lidar.visible and "BEHIND" in g.eye_l.text and absf(off.length() - 8.6) < 1.5 and g.twins[0].size() >= 5 and g.twins[0][0].visible, "C: from behind the car, %.1f m, the car itself there" % off.length())
	await tap(KEY_C)
	say(g.lidar.visible and "FRONT" in g.eye_l.text and not g.twins[0][0].visible, "C: the camera ahead")
	g.vel = Vector2.from_angle(g.yaw) * -2.0
	await wait(0.1)
	say("BACK" in g.eye_l.text, "backing: the camera behind")
	await tap(KEY_C)
	say(not g.lidar.visible and g.eye_l.text == "", "C: from above")
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)
