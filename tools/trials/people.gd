extends RefCounted
## A trial of the people on the paths near the strip (people.gd) and of what the LiDAR's sensors make of them (the
## cockpit's red figures): the LiDAR first on, six set walking near the strip, on the tracks and paths; five minutes
## of their walk (time run on by itself, the drone far): on the roads they walk all along, a foot set down never
## moving (its toe kept while it rolls onto it), the legs always reaching the feet, the knees bent forward, the hips
## rising and falling a few centimetres a stride, steps as long as their height has them, the two together still
## together, stops and turns, and cheap; the drone near, flying: one stops, turns to it, watches, waves or points;
## gone, it walks on; set down near them: not heard. The sensors: a return from 450 m (not yet known), known as a
## person after a second within 350 m, the figure drawn within 180 m (red on the view), none behind a hill, under a
## tree's crown: covered. P: the LiDAR's look on and off again (webs, the frame split; off for now). It prints the lines, then quits (exit code 1 when something is off). With --out <folder>:
## pictures on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var c: Control
var P: Object                           # the people (people.gd)
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
const FAR := Vector3(0.0, 0.0, 9000.0)  # (the drone, out of hearing)
const DT := 1.0 / 60.0


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.3f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		game.get_viewport().push_input(e)


func shot(name: String, frames_on := 3) -> void:   # (a picture, frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
	wait = frames_on


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	c = game.cockpit
	steps = [set_walking, five_minutes, the_drone, the_sensors, near_them, the_look]


func tick(_game: Node, _delta: float) -> bool:   # (the game held: the trial runs time on itself)
	frames += 1
	if frames < 3:
		return false
	if wait > 0:
		wait -= 1
		return true
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return true


func on_a_walked_road(x: float, y: float) -> bool:
	var code: int = c.lidar.road_at(x, y)
	return code >= 0 and (code & 7) in P.WALKED


func set_walking() -> void:
	print("the people near the strip (the LiDAR first on)")
	game._reset(true)
	c.set_full(true)
	key(KEY_ENTER)                          # (the quadcopter out: the one flown)
	says("none before the LiDAR is first on", c.people.walkers.is_empty())
	c.set_lidar(true, true)
	P = c.people
	var mid := Vector2(game.scene.strip.x, game.scene.strip.y)
	var near := 0
	var on := 0
	for w: Object in P.walkers:
		near += int(w.pos.distance_to(mid) < P.NEAR + 50.0)
		on += int(on_a_walked_road(w.pos.x, w.pos.y))
	says("six set walking near the strip, on its tracks and paths", P.walkers.size() == P.COUNT and near == P.COUNT
			and on == P.COUNT, "%d people, %d near, %d on a road" % [P.walkers.size(), near, on])
	var pair: Array = P.walkers.slice(0, 2)
	says("two of them together, side by side, one to wave, the other to point",
			pair[0].pos.distance_to(pair[1].pos) < 1.5 and pair[0].waver != pair[1].waver
			and pair[0].pointer != pair[1].pointer)


func five_minutes() -> void:
	var slid := 0.0
	var toe_slid := 0.0
	var short := 0.0
	var knees_back := 0
	var off_road := 0
	var samples := 0
	var seen := {}
	var prev := {}
	var down := {}
	var paces := {}
	var lifts := {}
	var t := Time.get_ticks_usec()
	var n := 60 * 300
	var spent := 0
	for i in n:
		var t0 := Time.get_ticks_usec()
		P.step(DT, FAR, false)
		spent += Time.get_ticks_usec() - t0
		for w: Object in P.walkers:
			seen[w.state] = true
			for f in 2:
				var k: int = w.id * 2 + f
				var toe: Vector3 = P._toe_at(w, f)
				var was: Array = prev.get(k, [])
				if not w.lifted[f] and not was.is_empty() and not was[1]:
					slid = maxf(slid, w.foot[f].distance_to(was[0]))
					if w.pitch[f] >= 0.0 and was[2] >= 0.0:
						toe_slid = maxf(toe_slid, toe.distance_to(was[3]))
				if not was.is_empty() and was[1] and not w.lifted[f] and w.state == 0:   # (set down, walking)
					var last: Array = down.get(w.id, [])
					if not last.is_empty() and last[1] != f:
						var d: Vector3 = w.foot[f] - last[0]
						var step_by: float = Vector2(d.x, d.y).dot(P.ahead_of(w.yaw)) / w.h
						var all: Array = paces.get(w.id, [])
						all.append(step_by)
						paces[w.id] = all
					down[w.id] = [w.foot[f], f]
				prev[k] = [w.foot[f], w.lifted[f], w.pitch[f], toe]
			if i % 4 == 0:
				samples += 1
				off_road += int(not on_a_walked_road(w.pos.x, w.pos.y))
				var j: Dictionary = P.figure(w).joints
				var f3: Vector2 = P.ahead_of(w.yaw)
				for f in 2:
					if not w.lifted[f]:
						short = maxf(short, (P._ankle(w, f) as Vector3).distance_to(j["ankle%d" % f]))
					var hip: Vector3 = j["hip%d" % f]
					var knee: Vector3 = j["knee%d" % f]
					var ankle: Vector3 = j["ankle%d" % f]
					var line := knee - (hip + ankle) / 2.0
					if Vector2(line.x, line.y).dot(f3) < -0.01:
						knees_back += 1
				if w.state == 0 and w.amount > 0.95:
					var zs: Array = lifts.get(w.id, [])
					zs.append(w.z)
					lifts[w.id] = zs
	var walked := INF
	for w: Object in P.walkers:
		walked = minf(walked, w.walked)
	print("  (five minutes of six walking: %d ms)" % ((Time.get_ticks_usec() - t) / 1000))
	check("the least any walked in five minutes", walked, 200.0, 450.0, "m")
	says("on the roads they walk all along", off_road == 0, "%d of %d off" % [off_road, samples])
	check("the most a foot set down moved", slid, 0.0, 0.0001, "m")
	check("the most its toe moved, flat or rolled onto", toe_slid, 0.0, 0.0001, "m")
	check("the most an ankle was off the leg that bears it", short, 0.0, 0.01, "m")
	says("the knees bent forward, always", knees_back == 0, "%d backwards" % knees_back)
	var bobs := []
	for zs: Array in lifts.values():     # (the hips' rise and fall in each 1.3 s, the slope taken out)
		for k in range(0, zs.size() - 20, 20):
			var lo := INF
			var hi := -INF
			for m in range(k, k + 20):
				var line: float = lerpf(zs[k], zs[k + 19], (m - k) / 19.0)
				lo = minf(lo, zs[m] - line)
				hi = maxf(hi, zs[m] - line)
			bobs.append(hi - lo)
	bobs.sort()
	check("the hips' rise and fall walking (the middle of %d)" % bobs.size(), bobs[bobs.size() / 2], 0.015, 0.06, "m")
	var steps_all := []
	for a: Array in paces.values():
		steps_all += a
	steps_all.sort()
	check("a step's length, of the walker's height (the middle of %d)" % steps_all.size(),
			steps_all[steps_all.size() / 2], 0.35, 0.46)
	says("they stopped, stood and turned now and then", seen.has(P.STAND) and seen.has(P.TURN) and seen.has(P.CLOSING))
	says("the two still together", P.walkers[0].pos.distance_to(P.walkers[1].pos) < 3.0,
			"%.1f m apart" % P.walkers[0].pos.distance_to(P.walkers[1].pos))
	check("six walking, a frame of 60 a second", spent / float(n) / 1000.0, 0.0, 0.5, "ms")


func the_drone() -> void:
	var w: Object = P.walkers[2]
	for i in 600:                       # (walking, first)
		P.step(DT, FAR, false)
		if w.state == 0 and w.v > 1.0 and i > 120:
			break
	var q: Object = game.quad
	var side: Vector2 = P.right_of(w.yaw) * 26.0 + P.ahead_of(w.yaw) * 14.0
	q.x = w.pos.x + side.x
	q.y = w.pos.y + side.y
	q.z = game.scene.surface_at(q.x, q.y) + 3.0     # (set down there, first: not heard)
	for i in 180:
		P.step(DT, Vector3(q.x, q.y, q.z), false)
	says("the drone set down 30 m off: not heard (walking on)", w.state == 0 and not w.looks)
	q.z += 10.0
	var watched_fully := false
	var gesture := 0.0
	for i in 60 * 8:
		P.step(DT, Vector3(q.x, q.y, q.z), true)
		gesture = maxf(gesture, w.wave if w.waver else w.point if w.pointer else 1.0)
	var d: Vector2 = Vector2(q.x, q.y) - w.pos
	var facing := absf(angle_difference(w.yaw, atan2(d.x, d.y)))
	says("flying 30 m off: heard; it stops, turns to it and watches", w.looks and w.state == P.STAND and facing < 0.7,
			"facing it within %d°" % roundi(rad_to_deg(facing)))
	says("and %s" % ("waves at it" if w.waver else "points at it" if w.pointer else "only watches"), gesture > 0.95)
	check("its head back to look up at it", w.look_up, 0.2, 0.5, "rad")
	for i in 60 * 10:
		P.step(DT, FAR, false)
	says("the drone gone: it walks on", w.state == 0 and w.v > 0.8 and not w.looks)


func eye_from(w: Object, far: float, up: float) -> Vector3:   # a place to see it from: the clearest way round
	for k in 16:
		var a := k * TAU / 16.0
		var e := Vector3(w.pos.x + far * sin(a), w.pos.y + far * cos(a), 0.0)
		e.z = game.scene.surface_at(e.x, e.y) + up
		if P._clear(e, Vector3(w.pos.x, w.pos.y, w.z + 0.3 * w.h)):
			return e
	return Vector3.INF


func sense_for(eye: Vector3, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		P.step(DT, FAR, false)
		P.sense(eye, DT)


func the_sensors() -> void:
	var w: Object = P.walkers[3]
	w.seen = 0.0
	var eye := eye_from(w, 450.0, 120.0)
	says("a place 450 m from it with nothing of the ground between", eye != Vector3.INF)
	if eye != Vector3.INF:
		sense_for(eye, 2.0)
		says("from 450 m: a return, not yet known for a person", w.in_sight and not P.known(w),
				"%.0f m" % w.dist)
	eye = eye_from(w, 250.0, 60.0)
	if eye != Vector3.INF:
		sense_for(eye, 0.5)
		var early: bool = P.known(w)
		sense_for(eye, 1.0)
		says("from 250 m: known for a person after a second, not before", not early and P.known(w)
				and w.dist > P.FIGURE_FAR, "%.0f m, %d%% sure" % [w.dist, roundi(P.sure(w) * 100.0)])
	else:
		says("a place 250 m from it with nothing of the ground between", false)
	var hid := Vector3.INF
	for k in 24:                        # (low, behind the ground: none)
		var a := k * TAU / 24.0
		for far: float in [300.0, 500.0]:
			var e := Vector3(w.pos.x + far * sin(a), w.pos.y + far * cos(a), 0.0)
			e.z = game.scene.surface_at(e.x, e.y) + 2.0
			if hid == Vector3.INF and not P._clear(e, Vector3(w.pos.x, w.pos.y, w.z + 0.3 * w.h)):
				hid = e
	if hid != Vector3.INF:
		sense_for(hid, 0.3)
	says("behind a hill: not seen", hid != Vector3.INF and not w.in_sight)
	var tr: Object = game.scene.trees           # (under a tree's crown: covered)
	var best := -1
	var top := 0.0
	for id in tr.near(w.pos.x, w.pos.y, 300.0):
		var t: PackedFloat32Array = tr.tree(id)
		if int(t[4]) != 2 and t[2] > top and t[3] > 2.0:
			top = t[2]
			best = id
	var keep: Vector2 = w.pos
	var t: PackedFloat32Array = tr.tree(best)
	w.pos = Vector2(t[0] + 0.5, t[1])
	w.sense_in = 0.0
	P.sense(Vector3(w.pos.x, w.pos.y, w.z + 80.0), DT)
	says("under a tree's crown: seen, covered", best >= 0 and w.covered, "a tree %.0f m tall" % top)
	w.pos = keep


func near_them() -> void:                # the quadcopter by the two: their figures, red on the view
	var a: Object = P.walkers[0]
	var b: Object = P.walkers[1]
	for i in 60 * 4:
		P.step(DT, FAR, false)
	var q: Object = game.quad
	var mid: Vector2 = (a.pos + b.pos) / 2.0
	var at: Vector2 = mid + P.right_of(a.yaw) * 7.0 + P.ahead_of(a.yaw) * 6.0
	q.x = at.x; q.y = at.y; q.z = game.scene.surface_at(at.x, at.y) + 2.0
	q.falling = false; q.spinning = 0.0; q.braking = false
	q.state = 1; q.v = 0.0; q.vz = 0.0; q.throttle = 0.0
	var d: Vector3 = Vector3(mid.x - q.x, mid.y - q.y, a.z - 0.4 - q.z)
	c.aim_yaw = atan2(d.x, d.y)
	c.aim_pitch = atan2(d.z, Vector2(d.x, d.y).length())
	q.hdg = c.aim_yaw
	for i in 90:
		P.step(DT, FAR, false)
		P.sense(c._eye(), DT)
	game.refresh()
	steps.push_front(func() -> void:
		var img: Image = game.get_viewport().get_texture().get_image()
		var red := 0
		for y in range(0, img.get_height(), 2):
			for x in range(300, img.get_width(), 2):
				var col := img.get_pixel(x, y)
				if col.r > 0.85 and col.g < 0.35 and col.b < 0.35:
					red += 1
		says("by the two, 9 m off: known, their figures drawn red on the view", P.known(a) and P.known(b)
				and a.dist < P.FIGURE_FAR and red > 150, "%d red pixels (of every fourth)" % red)
		var e := eye_from(a, 450.0, 120.0)  # (from 450 m: a return)
		q.x = e.x; q.y = e.y; q.z = e.z
		var to: Vector3 = Vector3(a.pos.x - e.x, a.pos.y - e.y, a.z - e.z)
		c.aim_yaw = atan2(to.x, to.y)
		c.aim_pitch = atan2(to.z, Vector2(to.x, to.y).length())
		q.hdg = c.aim_yaw
		a.seen = 0.0
		b.seen = 0.0
		for i in 30:
			P.sense(c._eye(), DT)
		game.refresh()
		shot("people_2_far"))
	shot("people_1_near")


func the_look() -> void:                 # P: the LiDAR's look (webs, a split and trembling frame) on and off again
	var m: ShaderMaterial = c._view.material
	var was_off: bool = not c.plexus and m.get_shader_parameter("glitch") == 0.0
	key(KEY_P)
	var on: bool = c.plexus and m.get_shader_parameter("glitch") == 1.0
	key(KEY_P)
	says("P: the LiDAR's look on (webs, the frame split) and off again (stick figures, the frame clean: as for now)",
			was_off and on and not c.plexus and m.get_shader_parameter("glitch") == 0.0)
