extends RefCounted
## A trial of flying by a click (Adrian, 18 Dec 2026: "the option of a click and the drone moves, but also the
## manual option... the autopilot prudent, by hand you can go in more dangerously"): the quadcopter dropped, a place
## picked on the map up the slope: it flies there by itself, never under 40 m over the ground nor 15 m over the trees,
## meets no tree, and hovers over the place; the mouse moved a little: still by itself, moved well: by hand; a flight
## key: by hand; by hand it goes lower than the autopilot would. Sent again, then the Mother flown: the quadcopter
## goes on by itself; the Mother sent 3 km off circles there at her height. It prints the lines, then quits (exit
## code 1 when something is off). With --out <folder>: pictures (the quadcopter over the place, the map).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var q: Object
var p: Object
var G: Script
var out := ""
var _said := ""
var _ran := false
var _pass := false                      # (one frame of the game's own, its keys read)
var shots: Array = []
var n := -1
var wait := 0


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
	p = a.plane
	G = p.get_script()
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]
	q.said.connect(heard)
	p.said.connect(heard)


## The place picked: 800 m off, the way the ground rises most (a climb for it to keep clear of)
func up_the_slope(from: Vector2, d: float) -> Vector3:
	var best := Vector3.ZERO
	var rise := -INF
	for k in 16:
		var at := from + Vector2(sin(k * TAU / 16.0), cos(k * TAU / 16.0)) * d
		var g: float = game.scene.surface_at(at.x, at.y)
		if g > rise:
			rise = g
			best = Vector3(at.x, at.y, g)
	return best


# the game's step, as its _process takes it with nothing pressed (the flown drone by itself, the rest tended)
func run(seconds: float, until := Callable()) -> float:
	for i in roundi(seconds * 50.0):
		if game.glider.goto != null:
			game._auto_step(game.glider, 0.02)
		game.tend(0.02)
		if until.is_valid() and until.call():
			return i * 0.02
	return seconds


func trees_ready() -> bool:
	return game.scene.trees != null and game.scene.trees.ready()


func tick(_a: Node, _d: float) -> bool:
	if _pass:
		_pass = false
		return false                    # (this frame the game's own: its keys read)
	if not _ran:
		if not trees_ready():
			return true
		_ran = true
		trial()
		return true
	if shots.is_empty():
		finish()
		return true
	if wait > 0:
		wait -= 1
		game.refresh(1.0)
		if wait == 0:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(shots[n][0] + ".png"))
		return true
	n += 1
	if n >= shots.size():
		finish()
		return true
	shots[n][1].call()
	game.refresh(1.0)
	wait = 6
	return true


func trial() -> void:
	var a := game
	a._reset(true)
	print("the quadcopter dropped, a place picked on the map up the slope")
	key(KEY_ENTER)
	says("the quadcopter out, flown", a.quad_out and a.glider == q)
	var to := up_the_slope(Vector2(q.x, q.y), 800.0)
	var rise: float = to.z - a.scene.surface_at(q.x, q.y)
	print("  (the place: 800 m off, the ground there %d m higher than under it)" % roundi(rise))
	a.rts_map.set_target(to)            # (as a click on the map: its signal)
	says("sent there by itself", q.goto != null and a.target != null, _said)
	a.show_plans()
	var plan: Dictionary = a.rts_map.plans[0] if a.rts_map.plans.size() == 1 else {}
	says("its way planned, on the map", not plan.is_empty() and plan.quad and plan.ring == null)
	var planned_s := float(plan.pts.size() - 1) if not plan.is_empty() else 0.0
	var end: Vector3 = plan.pts[plan.pts.size() - 1] if not plan.is_empty() else Vector3.ZERO
	check("its planned way's end off the place", Vector2(end.x - to.x, end.y - to.y).length(), 0.0, 8.0, "m")
	var t := run(240.0, func() -> bool: return a._auto_said)
	check("there in", t, 20.0, 200.0, "s")
	check("as long as planned (off by)", absf(t - planned_s), 0.0, 5.0, "s")
	says("its coming there said", a._auto_said, _said)
	check("there: off the place across the ground", Vector2(q.x - to.x, q.y - to.y).length(), 0.0, 8.0, "m")
	check("hovering: so high over the ground", q.agl(), 38.0, 80.0, "m")
	check("its least over the ground on the way (40 m kept)", q.auto_least, 36.0, 1000.0, "m")
	check("its least over the trees right round it (15 m kept)", q.auto_least_trees, 12.0, 1000.0, "m")
	check("trees met", q.trees_hit, 0, 0)
	says("not broken, in the air", q.state == G.AIR)
	shots.append(["autopilot_there", func() -> void: a.set_one_view(true); a._set_cockpit(true)])
	shots.append(["autopilot_map", func() -> void: a._set_cockpit(false)])
	shots.append(["autopilot_both", rest])


func rest() -> void:
	var a := game
	a.set_one_view(false)
	var to: Vector3 = q.goto
	print("taken by hand: the mouse moved a little, then well; a flight key")
	a._set_mouse_flight(true)
	var mv := InputEventMouseMotion.new()
	mv.screen_relative = Vector2(20.0, 0.0)
	a._input(mv)
	says("the mouse moved 20 px: still by itself", q.goto != null)
	mv.screen_relative = Vector2(50.0, 0.0)
	a._input(mv)
	says("moved 70 px: by hand", q.goto == null, _said)
	a.send(q, to)
	var w := InputEventKey.new()
	w.keycode = KEY_W
	w.physical_keycode = KEY_W
	w.pressed = true
	Input.parse_input_event(w)
	Input.flush_buffered_events()
	_pass = true
	a._process(0.02)                    # (the game's own step: W held)
	w = w.duplicate()
	w.pressed = false
	Input.parse_input_event(w)
	Input.flush_buffered_events()
	says("W: by hand", q.goto == null, _said)

	print("by hand it goes lower than the autopilot would")
	for i in 30 * 50:
		q.step(0.02, 0, 0, 1, false)
		a.tend(0.02)
	check("down by hand: so high over the ground", q.agl(), 0.0, 30.0, "m")

	print("sent again, then the Mother flown: it goes on by itself; she, sent 3 km off, circles there")
	var to2 := Vector3(q.x + 500.0, q.y + 300.0, 0.0)
	to2.z = a.scene.surface_at(to2.x, to2.y)
	a.rts_map.set_target(to2)
	a.fly_drone("mother")
	says("the Mother flown", a.glider == p)
	var z0: float = p.z
	var far := Vector3(p.x + 3000.0, p.y - 1500.0, 0.0)
	far.z = a.scene.surface_at(far.x, far.y)
	a.rts_map.set_target(far)
	says("the Mother sent", p.goto != null and q.goto != null)
	a.show_plans()
	var mp: Dictionary = {}
	for pw: Dictionary in a.rts_map.plans:
		if not pw.quad:
			mp = pw
	says("both ways planned: hers with her circle round the place", a.rts_map.plans.size() == 2 and not mp.is_empty()
			and mp.ring != null and Vector2(mp.ring.x - far.x, mp.ring.y - far.y).length() < 1.0)
	var m_end: Vector3 = mp.pts[mp.pts.size() - 1] if not mp.is_empty() else Vector3.ZERO
	check("her planned way's end: at her circle", Vector2(m_end.x - far.x, m_end.y - far.y).length(), 150.0, 400.0, "m")
	shots.append(["autopilot_plans", func() -> void:
		a.set_one_view(true)
		a._set_cockpit(false)
		var mm: Control = a.rts_map         # (both her and the place in sight)
		mm.set_follow(false, false)
		mm.view_s *= 0.55
		mm.centre_on((mm.map_px(p.x, p.y, p.z) + mm.map_px(far.x, far.y, far.z)) * 0.5)])
	shots.append(["autopilot_end", the_end.bind(far, z0, to2)])


func the_end(far: Vector3, z0: float, to2: Vector3) -> void:
	var a := game
	a.set_one_view(false)
	var t := run(300.0, func() -> bool: return Vector2(p.x - far.x, p.y - far.y).length() < a.ORBIT * 1.3)
	check("the Mother there in", t, 30.0, 250.0, "s")
	run(60.0)
	check("a minute later, circling it, so far", Vector2(p.x - far.x, p.y - far.y).length(), 150.0, 450.0, "m")
	check("at her height (off by)", absf(p.z - z0), 0.0, 40.0, "m")
	check("the quadcopter, by itself meanwhile: off its place", Vector2(q.x - to2.x, q.y - to2.y).length(), 0.0, 8.0, "m")
	check("and so high over the ground", q.agl(), 38.0, 80.0, "m")
	a.rts_map.set_target(null)
	says("a right click: the Mother by hand", p.goto == null)


func finish() -> void:
	print("the autopilot: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	game.get_tree().quit(1 if bad > 0 else 0)
