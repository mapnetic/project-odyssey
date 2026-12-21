extends RefCounted
## A trial of WING-1, the fast fixed-wing drone (wing.gd; Adrian, 21 Dec 2026: "an agile and very fast drone that
## flies, has fixed wings and reaches high speeds"), its keys pressed as the game reads them: J under the Mother in
## the air: dropped, flown by the mouse, at 140 km/h at least; W held: its full throttle, level, some 300 km/h and no
## more, straight where it points; D held: rolled round once in some 1.5 s; ↓ held: a loop, round and back where it began;
## rolled half round and let go: upside down, straight; straight up, idle: a hammerhead, its nose falling through,
## never broken; its frame as the camera reads it; its card in the fleet (MANUAL); the Mother flown: it circles where it is, its height held, and
## she circled where it was dropped meanwhile; its button: flown again; J: back aboard, the Mother flown. It prints
## the lines, then quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path>

var bad := 0
var game: Node
var w: Object
var _pass := false
var _ran := false
var m := {}                       # (what the steps measure: a lambda cannot set a local)


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.2f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func start(a: Node) -> void:
	game = a
	w = a.wing


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func press(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func run(seconds: float, codes: Array = [], each := Callable()) -> void:   # the game stepping, keys held
	for c: Key in codes:
		_key(c, true)
	for i in roundi(seconds * 50.0):
		_pass = true
		game._process(0.02)
		if each.is_valid():
			each.call()
	for c: Key in codes:
		_key(c, false)


func tick(_a: Node, _d: float) -> bool:
	if _pass:
		_pass = false
		return false
	if _ran:
		return true
	_ran = true
	var a := game
	var p: Object = a.plane
	var c: Object = a.cockpit
	a._reset(true)
	p.z += 1500.0                       # (well clear of the mountains for its fast runs)
	a._unhandled_key_input(_ev(KEY_J))
	print("dropped")
	says("J: WING-1 dropped from the Mother and flown, by the mouse", a.wing_out and a.glider == w and c.aim_on
			and w.state == 1)
	check("its speed, dropped", w.v * 3.6, 140.0, 240.0, "km/h")
	m.top = 0.0
	m.frame = 0.0
	run(40.0, [KEY_W], func() -> void: m.top = maxf(m.top, w.v))
	print("full throttle, hands off")
	check("its speed after 40 s on its full throttle", w.v * 3.6, 280.0, 307.0, "km/h")
	check("the fastest", m.top * 3.6, 280.0, 307.0, "km/h")
	check("its path, hands off (straight where it points)", rad_to_deg(w.path), -3.0, 3.0, "degrees")
	# a roll: D held, round once
	var z0: float = w.z
	var h0: float = w.hdg
	m.rolled = 0.0
	m.t = 0.0
	m.up = w.upv
	run(4.0, [], func() -> void:
		_frame()
		_key(KEY_D, m.rolled < TAU)
		if m.rolled < TAU:
			m.t += 0.02
			m.rolled += absf(m.up.signed_angle_to(w.upv, w.fw))
		m.up = w.upv)
	_key(KEY_D, false)
	run(1.0)
	print("a roll (D held)")
	check("round once in", m.t, 1.0, 2.5, "s")
	check("its height, rolled", w.z - z0, -60.0, 20.0, "m")
	check("its heading, rolled", rad_to_deg(wrapf(w.hdg - h0, -PI, PI)), -20.0, 20.0, "degrees")
	# a loop: ↓ held (the stick back) round once
	z0 = w.z
	h0 = w.hdg
	m.looped = 0.0
	m.fw = w.fw
	m.g = 0.0
	m.inv = false
	_key(KEY_DOWN, true)
	for i in 1500:
		_pass = true
		game._process(0.02)
		_frame()
		m.g = maxf(m.g, w.g_load)
		m.inv = m.inv or w.upv.z < -0.9
		m.looped += m.fw.signed_angle_to(w.fw, w.rt)
		m.fw = w.fw
		if absf(m.looped) >= TAU:
			break
	_key(KEY_DOWN, false)
	print("a loop (↓ held): %.0f degrees round" % rad_to_deg(absf(m.looped)))
	says("round once, upside down at the top, still flying", absf(m.looped) >= TAU and m.inv and w.state == 1)
	check("its height, looped", w.z - z0, -150.0, 150.0, "m")
	check("its heading, looped", rad_to_deg(wrapf(w.hdg - h0, -PI, PI)), -15.0, 15.0, "degrees")
	check("its pull at the most", m.g, 5.0, 9.01, "g")
	# upside down: levelled, rolled half round, let go
	run(5.0, [KEY_W], func() -> void: _key(KEY_DOWN, w.pitch < 0.0))
	_key(KEY_DOWN, false)
	_roll_till(-1.0)
	z0 = w.z
	h0 = w.hdg
	run(10.0, [KEY_W], func() -> void: _frame())
	print("upside down, hands off")
	says("still upside down", w.upv.z < -0.9, "its up %.2f" % w.upv.z)
	check("its height, 10 s upside down", w.z - z0, -60.0, 60.0, "m")
	check("its heading, upside down", rad_to_deg(wrapf(w.hdg - h0, -PI, PI)), -10.0, 10.0, "degrees")
	_roll_till(1.0)
	run(3.0, [KEY_W], func() -> void: _key(KEY_DOWN, w.pitch < 0.0))
	# a hammerhead: up, straight up, its engine to idle; it falls through, never broken
	m.t = 0.0
	run(6.0, [], func() -> void:
		_key(KEY_DOWN, w.pitch < deg_to_rad(80.0) and m.t == 0.0)
		if w.pitch >= deg_to_rad(80.0):
			m.t = 1.0)
	_key(KEY_DOWN, false)
	m.least = INF
	m.down = 90.0
	m.lo = INF
	run(20.0, [KEY_S], func() -> void:
		_frame()
		m.least = minf(m.least, w.v)
		m.down = minf(m.down, rad_to_deg(w.pitch))
		m.lo = minf(m.lo, w.z - a.scene.surface_at(w.x, w.y)))
	print("a hammerhead: straight up, idle")
	says("went straight up", m.t > 0.0)
	says("its nose fell through, still flying", m.down < -30.0 and w.state == 1, "%.0f degrees at the lowest" % m.down)
	check("its slowest", m.least * 3.6, 0.0, 120.0, "km/h")
	check("over the ground at the lowest", m.lo, 50.0, 99999.0, "m")
	check("its frame as the camera reads it (axes())", m.frame, 0.0, 0.01)
	run(8.0, [KEY_W], func() -> void: _key(KEY_DOWN, w.pitch < 0.0))
	_key(KEY_DOWN, false)
	var card: Dictionary = {}
	for v: Dictionary in a.fleet.vehicles():
		if v.key == "wing-1":
			card = v
	says("its card in the fleet: flown, MANUAL, RECOVER", card.get("flown", false) and card.get("mode", "") == "MANUAL"
			and card.get("button", "") == "RECOVER", str(card.get("mode", "")))
	a.fly_drone("mother")
	z0 = w.z
	var xy0 := Vector2(w.x, w.y)
	m.far = 0.0
	var mid: Vector2 = a._wing_mid
	run(30.0, [], func() -> void: m.far = maxf(m.far, Vector2(w.x, w.y).distance_to(xy0)))
	print("the Mother flown")
	says("WING-1 left to itself: circling where it is, still flying", w.state == 1 and a.wing_out and m.far < 1500.0,
			"%d m from where it was left at the farthest" % roundi(m.far))
	check("its height held, circling", w.z - z0, -60.0, 60.0, "m")
	a.fly_drone("wing-1")
	says("its button: flown again", a.glider == w)
	mid = a._wing_mid
	m.mfar = 0.0
	run(20.0, [], func() -> void: m.mfar = maxf(m.mfar, Vector2(p.x, p.y).distance_to(mid)))
	says("the Mother meanwhile circling where it was dropped", m.mfar < a.ORBIT * 3.0 and p.state == 1,
			"%d m from there at the farthest" % roundi(m.mfar))
	a._unhandled_key_input(_ev(KEY_J))
	says("J again: back aboard, the Mother flown", not a.wing_out and a.glider == p)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true


func _roll_till(up_z: float) -> void:  # (D held till its up is so: -1 upside down, 1 the right way up)
	m.rolling = true
	run(3.0, [], func() -> void:
		var sky: Vector3 = (Vector3(0, 0, 1) - w.fw * w.fw.z).normalized()   # (up, square to its nose)
		m.rolling = m.rolling and w.upv.dot(sky) * up_z < 0.995
		_key(KEY_D, m.rolling))
	_key(KEY_D, false)


func _frame() -> void:                 # (its frame against the one axes() makes of its heading, pitch and bank)
	var ax: Array = w.axes()
	m.frame = maxf(m.frame, maxf((ax[0] - w.fw).length(), maxf((ax[1] - w.rt).length(), (ax[2] - w.upv).length())))


func _ev(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	return e
