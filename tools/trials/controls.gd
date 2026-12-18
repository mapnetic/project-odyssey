extends RefCounted
## A trial of the keys (Adrian, 18 Dec 2026: "new controls, as in today's games... quad: Ctrl down vertically, W
## power +, S power -, D A left right... with the mouse, turned, the quad turns the way you look... the Mother: +
## power +, - power -, W A S D the direction... and stop the engine with I whenever you want"), pressed as the game
## reads them: the quadcopter out by Enter; W held: ahead; D held: sideways to its right (its heading the same);
## Space: up, Ctrl: down; flown by the mouse, the aim turned: it turns that way, the aim up: it does not climb; I: its
## rotors off, diving; I again: on. The Mother: + held: her power up, -: down; A: banked left, W: nose down; I: her
## engine off (no power though the throttle is up), I: on. It prints the lines, then quits (exit code 1 when off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path>

var bad := 0
var game: Node
var q: Object
var p: Object
var _pass := false
var _ran := false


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
	q = a.quad
	p = a.plane


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()       # (and its press handled as the game handles it: Enter, I)


func hold(codes: Array, seconds: float) -> void:   # keys held so long, the game stepping as it does
	for c: Key in codes:
		_key(c, true)
	for i in roundi(seconds * 50.0):
		_pass = true
		game._process(0.02)
	for c: Key in codes:
		_key(c, false)


func press(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func tick(_a: Node, _d: float) -> bool:
	if _pass:
		_pass = false
		return false
	if _ran:
		return true
	if game.scene.trees == null or not game.scene.trees.ready():
		return true
	_ran = true
	var a := game
	a._reset(true)
	a._set_mouse_flight(false)
	print("the Mother: + - her power, W S A D her way, I her engine")
	p.throttle = 0.3
	hold([KEY_EQUAL], 0.6)
	check("+ held 0.6 s: her throttle up", p.throttle, 0.75, 0.85)
	hold([KEY_MINUS], 0.6)
	check("- held 0.6 s: down again", p.throttle, 0.25, 0.35)
	var b0: float = p.bank
	hold([KEY_A], 0.6)
	says("A: banked left", p.bank < b0 - 0.05, "%.1f° to %.1f°" % [rad_to_deg(b0), rad_to_deg(p.bank)])
	press(KEY_I)
	says("I: her engine off, no power though the throttle is up", p.engine_off and p.power() == 0.0
			and p.throttle > 0.2, a._banner_text)
	press(KEY_I)
	says("I again: on", not p.engine_off and p.power() > 0.2)

	print("the quadcopter: out by Enter, W S its power, A D sideways, Space Ctrl up and down, the mouse turns it")
	press(KEY_ENTER)
	says("Enter: a quadcopter out, flown", a.quad_out and a.glider == q)
	q.falling = false
	q.spinning = 0.0
	q.braking = false
	q.state = 1
	q.z = a.scene.surface_at(q.x, q.y) + 1500.0
	q.v = 0.0
	q.vz = 0.0
	q.throttle = 0.0
	a._set_mouse_flight(false)
	var h0: float = q.hdg
	var at := Vector2(q.x, q.y)
	hold([KEY_D], 4.0)
	var moved := Vector2(q.x, q.y) - at
	var right := Vector2(cos(h0), -sin(h0))
	check("D held 4 s: sideways to its right", moved.dot(right), 15.0, 32.0, "m")
	check("and not ahead", absf(moved.dot(Vector2(sin(h0), cos(h0)))), 0.0, 1.0, "m")
	check("its heading the same", absf(rad_to_deg(wrapf(q.hdg - h0, -PI, PI))), 0.0, 0.5, "°")
	hold([], 3.0)
	check("let go: its way sideways gone", absf(q.side), 0.0, 0.5, "m/s")
	hold([KEY_SPACE], 3.0)
	check("Space held: up", q.vz, 4.0, 5.0, "m/s")
	hold([KEY_CTRL], 3.0)
	check("Ctrl held: down", q.vz, -4.0, -3.0, "m/s")
	press(KEY_Z)
	hold([KEY_SPACE], 4.0)
	check("SPRINT (Z), Space held: up faster", q.vz, 14.0, 15.0, "m/s")
	hold([KEY_CTRL], 4.0)
	check("and Ctrl: down faster", q.vz, -10.0, -9.0, "m/s")
	press(KEY_Z)
	hold([], 2.0)
	hold([KEY_W], 3.0)
	check("W held 3 s: its power up", q.throttle, 0.9, 1.0)
	hold([KEY_W], 3.0)
	hold([KEY_W, KEY_RIGHT], 1.0)
	var way: Vector3 = q.velocity()
	check("turned right at speed: it slides round, its way behind its heading",
			rad_to_deg(wrapf(q.hdg - atan2(way.x, way.y), -PI, PI)), 3.0, 30.0, "°")
	check("and banked into the turn", rad_to_deg(q.bank), 3.0, 20.0, "°")
	hold([KEY_W], 1.0)
	check("let go: a second on, still leaning, going level slowly", rad_to_deg(q.bank), 5.0, 19.0, "°")
	hold([KEY_W], 4.0)
	check("and some seconds on, level again", absf(rad_to_deg(q.bank)), 0.0, 1.5, "°")
	hold([KEY_S], 1.5)
	check("S held 1.5 s: down", q.throttle, 0.3, 0.5)
	q.throttle = 0.0
	hold([], 6.0)
	print("flown by the mouse: turned where you look, not climbing by the aim")
	a._set_mouse_flight(true)
	var c: Object = a.cockpit
	c.aim_yaw = q.hdg + deg_to_rad(90.0)
	c.aim_pitch = deg_to_rad(15.0)
	var z0: float = q.z
	hold([], 3.0)
	check("the aim 90° to its right: turned so", absf(rad_to_deg(wrapf(c.aim_yaw - q.hdg, -PI, PI))), 0.0, 3.0, "° off")
	check("the aim 15° up: it holds its height", absf(q.z - z0), 0.0, 1.0, "m")
	a._set_mouse_flight(false)
	print("I: its rotors off, it dives; I again: on")
	press(KEY_I)
	says("I: rotors off, diving", q.falling, a._banner_text)
	hold([], 3.0)
	check("diving", q.vz, -40.0, -15.0, "m/s")
	press(KEY_I)
	hold([], 2.0)
	says("I again: its rotors on, the dive stopped", not q.falling and q.vz > -20.0, "%.1f m/s" % q.vz)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true
