extends RefCounted
## A trial of the fauna, the deer first (Adrian, 19 Dec 2026: "can we add fauna?" … "yes, start with the deer"): herds
## set down at the forest's edges when the LiDAR is first on, on the ground, grazing; BOT-1 set down near a herd:
## they look up at it, then run off together; BOT-1's shots heard far; the sensors make them out (known, how sure);
## the Mother far over them: nothing to them. It prints the lines, then quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path>

var bad := 0
var game: Node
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


func run(seconds: float) -> void:     # the game stepping so long, as it does
	for i in roundi(seconds * 50.0):
		_pass = true
		game._process(0.02)


func middle(h: Object) -> Vector2:
	var m := Vector2.ZERO
	for d: Object in h.deer:
		m += d.pos
	return m / maxf(h.deer.size(), 1)


func states(h: Object, state: int) -> int:
	var n := 0
	for d: Object in h.deer:
		if d.state == state:
			n += 1
	return n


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
	var F: GDScript = load("res://scripts/fauna.gd")
	var fauna: Object = a.cockpit.fauna
	a._reset(true)
	print("the LiDAR on: the deer set down")
	says("none before the LiDAR is on", fauna.deer.is_empty())
	a._set_lidar(true, true)
	run(0.2)
	check("herds", fauna.herds.size(), F.HERDS, F.HERDS)
	check("deer", fauna.deer.size(), 3 * F.HERDS, 6 * F.HERDS)
	var off := 0.0
	var open := 0
	for d: Object in fauna.deer:
		off = maxf(off, absf(d.z - a.scene.surface_at(d.pos.x, d.pos.y)))
	for h: Object in fauna.herds:
		if fauna._open_edge(h.home):
			open += 1
	check("on the ground", off, 0.0, 0.05, "m off at worst")
	check("herds at the forest's edges (open ground, trees round)", open, F.HERDS - 1, F.HERDS)
	var h: Object = fauna.herds[0]
	var at0 := middle(h)
	var pos0: Array = []
	for d: Object in h.deer:
		pos0.append(d.pos)
	run(12.0)
	var walked := 0
	for k in h.deer.size():
		if h.deer[k].pos.distance_to(pos0[k]) > 0.2:
			walked += 1
	says("left alone 12 s: grazing (all), a few steps on (some)", states(h, F.GRAZE) == h.deer.size() and walked > 0,
			"%d of %d stepped" % [walked, h.deer.size()])
	check("…kept together", middle(h).distance_to(at0), 0.0, 8.0, "m")
	print("BOT-1 set down near the first herd")
	a.deploy_robot()
	var r: Object = a.robot
	var m := middle(h)
	a._set_robot_down(m + Vector2(70.0, 0.0))
	run(1.5)
	says("at 70 m: they look up at it, not running", states(h, F.WATCH) == h.deer.size() and states(h, F.RUN) == 0)
	var head := 0.0
	for d: Object in h.deer:
		head += d.head
	check("…their heads up", head / h.deer.size(), 0.8, 1.0)
	var sure := 0
	for d: Object in h.deer:
		if fauna.known(d):
			sure += 1
	says("…the sensors know them (some at least: under trees, the others)", sure > 0, "%d of %d" % [sure, h.deer.size()])
	a._set_robot_down(m + Vector2(30.0, 0.0))
	run(0.5)
	says("at 30 m: they run", states(h, F.RUN) == h.deer.size())
	run(1.5)
	var fast := 0.0
	for d: Object in h.deer:
		fast = maxf(fast, d.v)
	check("…fast", fast * 3.6, 25.0, 45.0, "km/h at most")
	run(10.0)
	var from_bot := middle(h).distance_to(Vector2(r.x, r.y))
	check("10 s on: away from it, together", from_bot, 100.0, 220.0, "m")
	var spread := 0.0
	for d: Object in h.deer:
		spread = maxf(spread, d.pos.distance_to(middle(h)))
	check("…the herd kept", spread, 0.0, 40.0, "m from its middle at worst")
	print("BOT-1's shots heard")
	var h2: Object = fauna.herds[1]
	var m2 := middle(h2)
	a._set_robot_down(m2 + Vector2(0.0, 200.0))
	run(0.2)
	says("at 200 m: grazing on", states(h2, F.WATCH) == 0 and states(h2, F.RUN) == 0)
	r.trigger = true
	run(0.3)
	r.trigger = false
	run(0.2)
	says("a shot at 200 m: they look up", states(h2, F.WATCH) == h2.deer.size(), "%d watching" % states(h2, F.WATCH))
	a._set_robot_down(m2 + Vector2(0.0, 110.0))
	run(0.2)
	r.trigger = true
	run(0.3)
	r.trigger = false
	run(0.2)
	says("a shot at 110 m: they run", states(h2, F.RUN) == h2.deer.size(), "%d running" % states(h2, F.RUN))
	var fig: Dictionary = fauna.figure(h2.deer[0])
	check("its figure: lines (a body, a neck, a head, four legs)", fig.lines.size() / 2, 14, 30)
	print("the Mother over a herd")
	a._reset(true)
	run(0.2)
	var p: Object = a.plane
	var h3: Object = fauna.herds[2]
	for d: Object in h3.deer:
		d.state = F.GRAZE
	var drone := Vector3(middle(h3).x, middle(h3).y, a.scene.surface_at(middle(h3).x, middle(h3).y) + 300.0)
	for i in 30:
		fauna.step(1.0 / 30.0, drone, false, Vector3.INF)
	says("the Mother 300 m over them: they graze on", states(h3, F.GRAZE) == h3.deer.size())
	a._set_lidar(false)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true
