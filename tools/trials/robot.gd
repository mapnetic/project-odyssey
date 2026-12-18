extends RefCounted
## A trial of BOT-1, the walking robot (Adrian, 18 Dec 2026: "a biped robot that walks on the ground... first person"),
## its keys pressed as the game reads them: set down under the Mother (DEPLOY), walked by W, run by Shift+W, sideways
## by D, turned by the mouse's aim; its eye 1.75 m over the ground, its head bobbing as it steps; walked into a tree
## it slides along it, never into it; the Mother circling over it; Enter: back aboard. It prints the lines, then
## quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path>

var bad := 0
var game: Node
var r: Object
var _pass := false
var _ran := false
var _bobs := 0.0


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
	r = a.robot


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func hold(codes: Array, seconds: float) -> void:   # keys held so long, the game stepping as it does
	for c: Key in codes:
		_key(c, true)
	for i in roundi(seconds * 50.0):
		_pass = true
		game._process(0.02)
		_bobs = maxf(_bobs, r.bob)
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
	var p: Object = a.plane
	a._reset(true)
	print("BOT-1 set down under the Mother")
	var bot: Dictionary = {}
	for v: Dictionary in a.fleet.vehicles():
		if v.key == "bot1":
			bot = v
	says("its button in the drones' bar: DEPLOY", bot.get("button", "") == "DEPLOY", str(bot.get("mode", "")))
	a.deploy_robot()
	var g: float = a.scene.surface_at(r.x, r.y)
	says("deployed: walked, under the Mother, on the ground", a.glider == r and a.bot_out and a.cockpit.other == p
			and Vector2(r.x - p.x, r.y - p.y).length() < 1.0, "%s" % a.glider.kind())
	check("its eye over the ground", a.cockpit._eye().z - g, 1.7, 1.8, "m")
	a._set_mouse_flight(false)
	var h0: float = r.hdg
	var at := Vector2(r.x, r.y)
	hold([KEY_W], 3.0)
	var moved := Vector2(r.x, r.y) - at
	var ahead := Vector2(sin(h0), cos(h0))
	check("W held 3 s: walked ahead", moved.dot(ahead), 2.0, 5.0, "m")
	says("its steps counted, its head bobbing", r.steps >= 3 and _bobs > 0.02, "%d steps, %.3f m" % [r.steps, _bobs])
	check("its eye over the ground still", a.cockpit._eye().z - a.scene.surface_at(r.x, r.y), 1.7, 1.83, "m")
	hold([KEY_SHIFT, KEY_W], 3.0)
	check("Shift+W: running", r.v * 3.6, 7.0, 15.5, "km/h")
	hold([], 1.5)
	check("let go: still", r.v, 0.0, 0.05, "m/s")
	at = Vector2(r.x, r.y)
	hold([KEY_D], 2.0)
	check("D held 2 s: sideways to its right", (Vector2(r.x, r.y) - at).dot(Vector2(cos(r.hdg), -sin(r.hdg))), 1.0, 3.0, "m")
	print("the mouse: it looks and turns")
	a._set_mouse_flight(true)
	a.cockpit.aim_yaw = r.hdg + deg_to_rad(30.0)
	var aim: float = a.cockpit.aim_yaw
	hold([], 0.5)
	check("the aim 30° to its right: turned so", absf(rad_to_deg(wrapf(aim - r.hdg, -PI, PI))), 0.0, 2.0, "° off")
	a.cockpit.aim_by(Vector2(0.0, 4000.0))
	check("the mouse down: it looks down at its feet", rad_to_deg(a.cockpit.aim_pitch), -86.0, -75.0, "°")
	a.cockpit.aim_pitch = 0.0
	check("the Mother circling over it", Vector2(p.x - r.x, p.y - r.y).length(), 50.0, 900.0, "m from it")
	print("into a tree")
	var tr: Object = a.scene.trees
	var spot := Vector2(-2500.0, 2672.0)
	var best := -1.0
	var t: PackedFloat32Array
	for id in tr.near(spot.x, spot.y, 40.0):
		var u: PackedFloat32Array = tr.tree(id)
		if u[2] > best and int(u[4]) != 2:
			best = u[2]
			t = u
	r.set_down(Vector2(t[0] - 4.0, t[1] + 0.15), PI / 2.0)    # (west of it, facing east: at it, nearly)
	a.cockpit.aim_yaw = PI / 2.0
	var nearest := INF
	for i in 5:
		hold([KEY_W], 1.0)
		nearest = minf(nearest, Vector2(r.x - t[0], r.y - t[1]).length())
	check("walked at a trunk 5 s: kept out of it", nearest, r.BODY + 0.2, 4.0, "m from its middle")
	says("and it says so", r.blocked == "a tree" or Vector2(r.x - t[0], r.y - t[1]).length() > 0.5, r.blocked)
	press(KEY_ENTER)
	says("Enter: back aboard, the Mother flown", a.glider == p and not a.bot_out)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true
