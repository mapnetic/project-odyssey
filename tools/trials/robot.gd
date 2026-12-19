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
var _lift := 0.0                 # (the highest a foot was over the ground, walking)
var _legs := 0.0                 # (the worst a thigh or a shin was off its length)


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
		for j in 2:
			var f: Vector3 = r.feet[j]
			_lift = maxf(_lift, f.z - game.scene.surface_at(f.x, f.y))
			var k: Vector3 = r.knee(j)
			if (r.hip(j) - f).length() < r.THIGH + r.SHIN - 0.01:
				_legs = maxf(_legs, maxf(absf((k - r.hip(j)).length() - r.THIGH), absf((f - k).length() - r.SHIN)))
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
	check("W held 3 s: walked ahead", moved.dot(ahead), 5.0, 9.0, "m")
	says("its steps counted, its head bobbing", r.steps >= 3 and _bobs > 0.02, "%d steps, %.3f m" % [r.steps, _bobs])
	check("its eye over the ground still", a.cockpit._eye().z - a.scene.surface_at(r.x, r.y), 1.7, 1.83, "m")
	hold([KEY_SHIFT, KEY_W], 3.0)
	check("Shift+W: running", r.v * 3.6, 20.0, 28.0, "km/h")
	hold([], 1.5)
	check("let go: still", r.v, 0.0, 0.05, "m/s")
	print("its legs")
	check("its feet lifted, walking", _lift, 0.05, 0.25, "m at most")
	check("its bones kept their length, bent", _legs, 0.0, 0.01, "m off at worst")
	var foot := 0.0
	for i in 2:
		var f: Vector3 = r.feet[i]
		foot = maxf(foot, absf(f.z - a.scene.surface_at(f.x, f.y)))
	check("standing: both feet on the ground", foot, 0.0, 0.03, "m off")
	var kn: Vector3 = r.knee(0)
	var ahead0 := Vector3(sin(r.hdg), cos(r.hdg), 0.0)
	says("its knee between its hip and its foot, bent ahead", kn.z < r.hip(0).z and kn.z > r.feet[0].z
			and (kn - (r.hip(0) + r.feet[0]) * 0.5).dot(ahead0) > 0.0)
	print("its jump")
	var h1: float = r.hdg
	at = Vector2(r.x, r.y)
	var g0: float = a.scene.surface_at(r.x, r.y)
	var peak := 0.0
	_key(KEY_W, true)
	hold([KEY_SPACE], 0.1)
	says("Space: off the ground", r.aloft and r.jumps == 1)
	var t_air := 0.1
	while r.aloft and t_air < 4.0:
		hold([], 0.1)
		t_air += 0.1
		peak = maxf(peak, r.fz - g0)
	_key(KEY_W, false)
	var leap: float = (Vector2(r.x, r.y) - at).dot(Vector2(sin(h1), cos(h1)))
	says("landed again", not r.aloft, "%.1f s in the air" % t_air)
	check("jumped high (over where it left the ground)", peak, 4.5, 5.5, "m")
	check("and far ahead (uphill here: landed early)", leap, 12.0, 28.0, "m")
	hold([], 1.5)
	r.set_down(at, h1)                   # (back where it jumped from: the rest as before)
	check("landed: its eye over the ground again", a.cockpit._eye().z - a.scene.surface_at(r.x, r.y), 1.7, 1.83, "m")
	at = Vector2(r.x, r.y)
	hold([KEY_D], 2.0)
	check("D held 2 s: sideways to its right", (Vector2(r.x, r.y) - at).dot(Vector2(cos(r.hdg), -sin(r.hdg))), 2.5, 4.5, "m")
	print("the mouse: it looks and turns")
	a._set_mouse_flight(true)
	a.cockpit.aim_yaw = r.hdg + deg_to_rad(30.0)
	var aim: float = a.cockpit.aim_yaw
	hold([], 0.5)
	check("the aim 30° to its right: turned so", absf(rad_to_deg(wrapf(aim - r.hdg, -PI, PI))), 0.0, 2.0, "° off")
	a.cockpit.aim_by(Vector2(0.0, 4000.0))
	check("the mouse down: it looks down at its feet", rad_to_deg(a.cockpit.aim_pitch), -86.0, -75.0, "°")
	a.cockpit.aim_pitch = 0.0
	print("its weapon")
	var shot0: int = r.fired
	a.cockpit.aim_pitch = deg_to_rad(-30.0)
	var pit0: float = a.cockpit.aim_pitch
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	a._input(click)
	hold([], 1.0)
	click.pressed = false
	a._input(click)
	check("the left button held 1 s: shots", r.fired - shot0, 7, 9, "")
	says("its shots met the ground, 30° down", not r.shots.is_empty() and r.shots[-1].hit == "ground")
	var eye: Vector3 = Vector3(r.x, r.y, r.z + 1.0)
	check("…where it looked (the ground some 3.5 m ahead)", (r.shots[0].to - eye).length(), 2.5, 5.0, "m from its eye")
	check("its shots kicked its aim up", rad_to_deg(a.cockpit.aim_pitch - pit0), 2.0, 8.0, "°")
	hold([], 0.5)
	check("let go: no more", r.fired - shot0, 7, 9, "")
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
	a._set_lidar(true, true)
	hold([], 0.3)
	var lid: Object = a.cockpit.lidar
	var chunked := 0
	for ch: Dictionary in lid._chunks.values():
		if ch.crowns != null and ch.lines != null:
			chunked += 1
	check("its LiDAR: every tree round it as white lines and a solid crown (not only those it would hit)",
			lid.crowns_shown, 500, 100000, "trees")
	says("…by chunks, out to %d m (the quad's lines: some 64 m)" % roundi(lid.WALKER_FAR), lid.walker_view and chunked > 0,
			"%d chunks" % chunked)
	a._set_lidar(false)
	var at3 := Vector3(t[0], t[1], a.scene.surface_at(t[0], t[1]) + 1.0)
	var from3 := at3 + Vector3(-10.0, 0.0, 0.5)
	var hit: Array = r.shoot(from3, (at3 - from3).normalized())
	says("a shot at a trunk: it met the tree", hit[1] == "tree", "%s at %s" % [hit[1], hit[0]])
	print("set down at places picked on the map")
	var pick := Vector3(-1200.0, 1500.0, 0.0)
	pick.z = a.scene.surface_at(pick.x, pick.y)
	a._set_target(pick)
	says("a click on the map, walking it: set down there at once", Vector2(r.x - pick.x, r.y - pick.y).length() < 1.5
			and a.glider == r and a.target == null, "%.1f m off" % Vector2(r.x - pick.x, r.y - pick.y).length())
	check("…on the ground there", a.cockpit._eye().z - a.scene.surface_at(r.x, r.y), 1.7, 1.8, "m")
	hold([], 2.0)
	var to_bot := Vector2(r.x - p.x, r.y - p.y).length()
	hold([], 6.0)
	says("the Mother on her way over it", Vector2(r.x - p.x, r.y - p.y).length() < to_bot, "%.0f m, then %.0f m" % [to_bot,
			Vector2(r.x - p.x, r.y - p.y).length()])
	press(KEY_ENTER)
	says("Enter: back aboard, the Mother flown", a.glider == p and not a.bot_out)
	a._set_lidar(true, true)
	hold([], 0.3)
	var left := 0
	for ch: Dictionary in lid._chunks.values():
		if ch.crowns != null:
			left += 1
	says("the Mother's LiDAR: no crowns filled", not lid.walker_view and lid.crowns_shown == 0 and left == 0)
	a._set_lidar(false)
	var pick2 := Vector3(-3000.0, 2200.0, 0.0)
	pick2.z = a.scene.surface_at(pick2.x, pick2.y)
	a._set_target(pick2)
	a.deploy_robot()
	says("a place picked, then DEPLOY: set down there", a.glider == r and Vector2(r.x - pick2.x, r.y - pick2.y).length() < 1.5)
	press(KEY_ENTER)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true
