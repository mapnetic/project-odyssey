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
	for d: Object in h.members:
		m += d.pos
	return m / maxf(h.members.size(), 1)


func states(h: Object, state: int) -> int:
	var n := 0
	for d: Object in h.members:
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
	says("none before the LiDAR is on", fauna.animals.is_empty())
	a._set_lidar(true, true)
	run(0.2)
	check("herds", fauna.herds.size(), F.HERDS, F.HERDS)
	var n_deer := 0
	for d: Object in fauna.animals:
		n_deer += 0 if d.wolf or d.bear or d.bird else 1
	check("deer", n_deer, 3 * F.HERDS, 6 * F.HERDS)
	check("packs of wolves", fauna.packs.size(), F.PACKS, F.PACKS)
	var in_forest := 0
	for pk: Object in fauna.packs:
		if pk.members.size() >= 3 and pk.members.size() <= 6 and fauna._in_forest(pk.home):
			in_forest += 1
	check("…of 3 to 6, set down in the forest", in_forest, F.PACKS, F.PACKS)
	var with_cubs := 0
	var bears_in := 0
	for b: Object in fauna.bears:
		with_cubs += 1 if b.members.size() > 1 else 0
		bears_in += 1 if fauna._in_forest(b.home) else 0
	check("bears", fauna.bears.size(), F.BEARS, F.BEARS)
	says("…one a sow with cubs (at least), all in the forest", with_cubs >= 1 and bears_in == F.BEARS,
			"%d with cubs" % with_cubs)
	var off := 0.0
	var open := 0
	for d: Object in fauna.animals:
		if not d.raptor:
			off = maxf(off, absf(d.z - a.scene.surface_at(d.pos.x, d.pos.y)))
	for h: Object in fauna.herds:
		if fauna._open_edge(h.home):
			open += 1
	check("on the ground (all but the raptors)", off, 0.0, 0.05, "m off at worst")
	check("herds at the forest's edges (open ground, trees round)", open, F.HERDS - 1, F.HERDS)
	var h: Object = fauna.herds[0]
	var at0 := middle(h)
	var pos0: Array = []
	for d: Object in h.members:
		pos0.append(d.pos)
	run(12.0)
	var walked := 0
	for k in h.members.size():
		if h.members[k].pos.distance_to(pos0[k]) > 0.2:
			walked += 1
	says("left alone 12 s: grazing (all), a few steps on (some)", states(h, F.GRAZE) == h.members.size() and walked > 0,
			"%d of %d stepped" % [walked, h.members.size()])
	check("…kept together", middle(h).distance_to(at0), 0.0, 8.0, "m")
	print("BOT-1 set down near the first herd")
	a.deploy_robot()
	var r: Object = a.robot
	var m := middle(h)
	a._set_robot_down(m + Vector2(70.0, 0.0))
	run(1.5)
	says("at 70 m: they look up at it, not running", states(h, F.WATCH) == h.members.size() and states(h, F.RUN) == 0)
	var head := 0.0
	for d: Object in h.members:
		head += d.head
	check("…their heads up", head / h.members.size(), 0.8, 1.0)
	var sure := 0
	for d: Object in h.members:
		if fauna.known(d):
			sure += 1
	says("…the sensors know them (some at least: under trees, the others)", sure > 0, "%d of %d" % [sure, h.members.size()])
	a._set_robot_down(m + Vector2(30.0, 0.0))
	run(0.5)
	says("at 30 m: they run", states(h, F.RUN) == h.members.size())
	run(1.5)
	var fast := 0.0
	for d: Object in h.members:
		fast = maxf(fast, d.v)
	check("…fast", fast * 3.6, 25.0, 45.0, "km/h at most")
	run(10.0)
	var from_bot := middle(h).distance_to(Vector2(r.x, r.y))
	check("10 s on: away from it, together", from_bot, 100.0, 220.0, "m")
	var spread := 0.0
	for d: Object in h.members:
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
	says("a shot at 200 m: they look up", states(h2, F.WATCH) == h2.members.size(), "%d watching" % states(h2, F.WATCH))
	a._set_robot_down(m2 + Vector2(0.0, 110.0))
	run(0.2)
	r.trigger = true
	run(0.3)
	r.trigger = false
	run(0.2)
	says("a shot at 110 m: they run", states(h2, F.RUN) == h2.members.size(), "%d running" % states(h2, F.RUN))
	print("the wolves")
	var pk: Object = fauna.packs[0]
	a._set_robot_down(middle(pk) + Vector2(0.0, 900.0))
	pk.cool = 999.0
	var lead0: Vector2 = pk.members[0].pos
	run(20.0)
	var file := 0.0
	for k in range(1, pk.members.size()):
		file = maxf(file, pk.members[k].pos.distance_to(pk.members[k - 1].pos))
	says("left alone 20 s: on the move", pk.mode == F.ROAM and pk.members[0].pos.distance_to(lead0) > 25.0,
			"%.0f m" % pk.members[0].pos.distance_to(lead0))
	check("…in a file, each behind the one ahead", file, 1.0, 8.0, "m apart at most")
	var h4: Object = fauna.herds[3]
	for d: Object in h4.members:
		d.state = F.GRAZE
	a._set_robot_down(middle(h4) + Vector2(0.0, 700.0))
	var lair := middle(h4) + Vector2(150.0, 0.0)
	for k in pk.members.size():
		var w: Object = pk.members[k]
		w.pos = lair + Vector2(2.6 * k, 0.0)
		w.z = a.scene.surface_at(w.pos.x, w.pos.y)
	pk.cool = 0.0
	var n0: int = h4.members.size()
	run(0.5)
	says("a herd of deer 150 m off: they hunt it", pk.mode == F.HUNT, str(pk.mode))
	run(2.5)
	says("…the deer bolt", states(h4, F.RUN) == h4.members.size(), "%d running" % states(h4, F.RUN))
	var fastest := 0.0
	for w: Object in pk.members:
		fastest = maxf(fastest, w.v)
	check("…the wolves galloping", fastest * 3.6, 30.0, 45.0, "km/h at most")
	run(22.0)
	says("in 25 s: given up, resting from it, nothing caught", pk.mode != F.HUNT and pk.cool > 0.0 and h4.members.size() == n0)
	var pk2: Object = fauna.packs[1]
	pk2.cool = 999.0
	var mp := middle(pk2)
	a._set_robot_down(mp + Vector2(100.0, 0.0))
	run(1.0)
	says("BOT-1 100 m off: they stop and watch it", pk2.mode == F.WATCH)
	a._set_robot_down(mp + Vector2(40.0, 0.0))
	run(1.0)
	says("40 m: they slink off", pk2.mode == F.RUN and absf(pk2.pace - F.TROT * 2.0) < 0.1)
	run(10.0)
	check("…10 s on, at a trot", middle(pk2).distance_to(Vector2(r.x, r.y)), 70.0, 250.0, "m from it")
	a._set_robot_down(middle(pk2) + Vector2(0.0, 200.0))
	run(0.5)
	r.trigger = true
	run(0.3)
	r.trigger = false
	run(0.2)
	says("a shot at 200 m: they run", pk2.mode == F.RUN and pk2.pace == F.WOLF_RUN)
	print("the bears")
	var lone: Object = null
	var sow: Object = null
	for b: Object in fauna.bears:
		if b.members.size() > 1:
			sow = b
		else:
			lone = b
	a._set_robot_down(sow.home + Vector2(0.0, 800.0))
	var sow0: Vector2 = sow.members[0].pos
	var by := 0.0
	for i in 40:
		run(1.0)
		for k in range(1, sow.members.size()):
			by = maxf(by, sow.members[k].pos.distance_to(sow.members[0].pos))
	var went: float = sow.members[0].pos.distance_to(sow0)
	says("left alone 40 s: foraging, slowly", sow.mode == F.ROAM and went > 3.0 and went < 40.0, "%.0f m" % went)
	check("…the cubs at her side", by, 0.5, 8.0, "m from her at most")
	if lone != null:
		var ml: Vector2 = lone.members[0].pos
		a._set_robot_down(ml + Vector2(90.0, 0.0))
		run(1.5)
		says("a lone bear, BOT-1 90 m off: it stops and rises on its hind legs", lone.mode == F.WATCH
				and lone.members[0].stand > 0.8, "%.2f" % lone.members[0].stand)
		run(5.0)
		says("…then down on all fours, watching", lone.members[0].stand < 0.1 and lone.mode == F.WATCH)
		a._set_robot_down(lone.members[0].pos + Vector2(30.0, 0.0))
		run(1.0)
		says("30 m: it lumbers off", lone.mode == F.RUN)
	var ms: Vector2 = sow.members[0].pos
	a._set_robot_down(ms + Vector2(90.0, 0.0))
	run(1.5)
	var bot := Vector2(r.x, r.y)
	a._set_robot_down(ms + Vector2(32.0, 0.0))
	bot = Vector2(r.x, r.y)
	run(0.3)
	says("a sow with cubs, BOT-1 32 m off: she charges it", sow.mode == F.CHARGE)
	var closest := INF
	for i in 50:
		run(0.1)
		closest = minf(closest, sow.members[0].pos.distance_to(bot))
	check("…a bluff: stopped short of it", closest, 6.0, 20.0, "m at the closest")
	says("…staring", sow.mode == F.WATCH)
	run(5.0)
	says("…then off, the cubs with her", sow.mode == F.RUN)
	run(15.0)
	check("…15 s on", sow.members[0].pos.distance_to(bot), 60.0, 200.0, "m from it")
	print("the birds")
	var fl: Array = []
	var hawks: Array = []
	for b: Object in fauna.flocks:
		if b.members[0].raptor:
			hawks.append(b)
		else:
			fl.append(b)
	check("flocks", fl.size(), F.FLOCKS, F.FLOCKS)
	check("raptors", hawks.size(), F.RAPTORS, F.RAPTORS)
	var fk: Object = fl[0]
	var low := 0.0
	for d: Object in fk.members:
		low = maxf(low, absf(d.z - a.scene.surface_at(d.pos.x, d.pos.y)))
	says("a flock of 8 to 20 feeding on the ground", fk.mode == F.FEED and fk.members.size() >= 8
			and fk.members.size() <= 20 and low < 0.05, "%d birds" % fk.members.size())
	var from: Vector2 = fk.home
	a._set_robot_down(from + Vector2(40.0, 0.0))
	run(0.3)
	says("BOT-1 40 m off: up they go", fk.mode == F.FLY)
	run(6.0)
	var over := 0.0
	for d: Object in fk.members:
		over += d.z - a.scene.surface_at(d.pos.x, d.pos.y)
	check("…6 s on, over the land", over / fk.members.size(), 8.0, 40.0, "m on average")
	check("…away from it", fk.home.distance_to(Vector2(r.x, r.y)), 60.0, 200.0, "m")
	var spread2 := 0.0
	for d: Object in fk.members:
		spread2 = maxf(spread2, d.pos.distance_to(fk.home))
	check("…together, a flock", spread2, 1.0, 15.0, "m from its middle at most")
	var t := 0.0
	while fk.mode == F.FLY and t < 90.0:
		run(1.0)
		t += 1.0
	says("down again in another clearing", fk.mode == F.FEED and fk.home.distance_to(from) > 200.0
			and fk.home.distance_to(from) < 600.0, "%.0f m off, after %.0f s" % [fk.home.distance_to(from), t])
	var fk2: Object = fl[1]
	a._set_robot_down(fk2.home + Vector2(0.0, 280.0))
	run(0.5)
	r.trigger = true
	run(0.3)
	r.trigger = false
	run(0.2)
	says("a shot at 280 m: another flock up", fk2.mode == F.FLY)
	var hk: Object = hawks[0]
	var c0: Vector2 = hk.members[0].pos
	run(10.0)
	var hb: Object = hk.members[0]
	check("a raptor soaring high", hb.z - a.scene.surface_at(hk.center.x, hk.center.y), 60.0, 150.0, "m over the land")
	check("…round its circle", hb.pos.distance_to(hk.home), 49.0, 111.0, "m from its middle")
	check("…on the wing (10 s)", hb.pos.distance_to(c0), 20.0, 230.0, "m on")
	check("a small bird's figure on the wing: lines", fauna.figure(fk2.members[0]).lines.size() / 2, 5, 5)
	check("a raptor's: lines", fauna.figure(hb).lines.size() / 2, 13, 13)
	var bf: Dictionary = fauna.figure(sow.members[0])
	check("a bear's figure: lines", bf.lines.size() / 2, 16, 26)
	sow.members[0].stand = 1.0
	bf = fauna.figure(sow.members[0])
	check("…up on its hind legs: its head this high", bf.head.z - sow.members[0].z, 1.4, 2.4, "m")
	sow.members[0].stand = 0.0
	var wf: Dictionary = fauna.figure(pk2.members[0])
	check("a wolf's figure: lines", wf.lines.size() / 2, 16, 24)
	var fig: Dictionary = fauna.figure(h2.members[0])
	check("its figure: lines (a body, a neck, a head, four legs)", fig.lines.size() / 2, 14, 30)
	print("the Mother over a herd")
	a._reset(true)
	run(0.2)
	var p: Object = a.plane
	var h3: Object = fauna.herds[2]
	for d: Object in h3.members:
		d.state = F.GRAZE
	var drone := Vector3(middle(h3).x, middle(h3).y, a.scene.surface_at(middle(h3).x, middle(h3).y) + 300.0)
	for i in 30:
		fauna.step(1.0 / 30.0, drone, false, Vector3.INF)
	says("the Mother 300 m over them: they graze on", states(h3, F.GRAZE) == h3.members.size())
	a._set_lidar(false)
	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	a.get_tree().quit(1 if bad else 0)
	return true
