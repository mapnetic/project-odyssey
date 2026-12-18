extends RefCounted
## A trial of the quadcopter's two modes (Adrian, 18 Dec 2026: "an exploration mode where it moves slowly... and a
## sport mode where everything goes on speed... at speed it cannot scan"): out, in SURVEY, full ahead by hand: 65
## km/h at most, the LiDAR on; Z: SPRINT, the LiDAR's view left on (Adrian: "I cannot see where I go in the fog"), B's
## scan refused, 144 km/h at most, the battery drawn as at
## SURVEY's full ahead; Z again: SURVEY, slowing to 65 km/h. Sent 2 km off by a click: it sprints there by itself
## (faster than SURVEY would), and is put to SURVEY once there. A picture of its camera sprinting with --out.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]

var bad := 0
var game: Node
var q: Object
var out := ""
var _said := ""
var _ran := false
var _step := 0
var _wait := 0
var _fastest := 0.0


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.2f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func heard(text: String, _keep: bool) -> void:
	_said = text


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		game.get_viewport().push_input(e)


func start(a: Node) -> void:
	game = a
	q = a.quad
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	q.said.connect(heard)
	a.plane.said.connect(heard)


func run(seconds: float, by_hand := false, until := Callable()) -> float:   # the game's step, nothing pressed
	for i in roundi(seconds * 50.0):
		if by_hand:
			q.step(0.02, 1, 0, 0, false)     # (W held: full ahead, level)
			game.tend(0.02)
		else:
			if game.glider.goto != null:
				game._auto_step(game.glider, 0.02)
			elif game.glider == q:
				q.step(0.02, 0, 0, 0, false)
			game.tend(0.02)
		if until.is_valid() and until.call():
			return i * 0.02
	return seconds


func tick(_a: Node, _d: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return true
	var a := game
	if not _ran:
		if a.scene.trees == null or not a.scene.trees.ready():
			return true
		_ran = true
		a._reset(true)
		key(KEY_ENTER)
		_wait = 2
		return true
	_step += 1
	match _step:
		1:
			says("the quadcopter out, flown, in SURVEY", a.quad_out and a.glider == q and not q.sprint)
			run(25.0, false, func() -> bool: return not q.falling and not q.braking)
			q.z = a.scene.surface_at(q.x, q.y) + 1500.0  # (high over everything: flown straight ahead)
			q.vz = 0.0
			q.state = 1                 # (in the air: the trials start on the strip)
			a._set_mouse_flight(false)
			a._set_lidar(true)
			says("its LiDAR on", a.cockpit.lidar_on)
			run(20.0, true)
			check("SURVEY, full ahead by hand", q.v * 3.6, 60.0, 66.0, "km/h")
			_said = ""
			key(KEY_Z)
		2:
			says("Z: SPRINT, its LiDAR's view left on (to see the way in the fog)", q.sprint and a.cockpit.lidar_on,
					a._banner_text)
			key(KEY_B)
		3:
			says("B, a scan, refused while sprinting", (a._banner_text as String).begins_with("SPRINT: no scan"),
					a._banner_text)
			var survey_full: float = 100.0 / q.Q_MINUTES * 1.33
			run(20.0, true)
			check("SPRINT, full ahead by hand", q.v * 3.6, 135.0, 145.0, "km/h")
			check("the battery drawn as at SURVEY's full ahead", q.draining() / survey_full, 0.99, 1.01)
			if out != "":
				a.refresh(1.0)
				_wait = 4
				return true
		4:
			if out != "":
				a.get_viewport().get_texture().get_image().save_png(out.path_join("modes_sprint.png"))
			key(KEY_Z)
		5:
			says("Z again: SURVEY", not q.sprint, a._banner_text)
			run(15.0, true)
			check("slowed to SURVEY's full ahead", q.v * 3.6, 60.0, 66.0, "km/h")
			q.v = 0.0
			q.throttle = 0.0
			q.z = a.scene.surface_at(q.x, q.y) + 60.0   # (low again, as one sent off from a hover)
			run(3.0)
			var to := Vector3(q.x + 2000.0 * sin(q.hdg), q.y + 2000.0 * cos(q.hdg), 0.0)
			to.z = a.scene.surface_at(to.x, to.y)
			a.rts_map.set_target(to)
			says("sent 2 km off by a click: sprinting there by itself", q.goto != null and q.sprint)
			q.sprint = false                # (how long SURVEY would take: its planned way, a point a second)
			var survey_s := float(a._plan_way(q).pts.size() - 1)
			q.sprint = true
			var sprint_s := float(a._plan_way(q).pts.size() - 1)
			_fastest = 0.0
			var t := run(240.0, false, func() -> bool:
				_fastest = maxf(_fastest, q.v)
				return a._auto_said)
			check("its fastest on the way", _fastest * 3.6, 100.0, 145.0, "km/h")
			check("there in, as planned (off by)", absf(t - sprint_s), 0.0, 5.0, "s")
			check("of the time SURVEY would take (%d s)" % roundi(survey_s), t / survey_s, 0.2, 0.75)
			says("there: put to SURVEY, hovering", not q.sprint and q.v < 0.5, a._banner_text)
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			a.get_tree().quit(1 if bad else 0)
	return true
