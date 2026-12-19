extends RefCounted
## The fauna, first the deer (Adrian, 19 Dec 2026: "can we add fauna too?", then "yes, start with the deer"; the
## bible: animals as orange vector silhouettes in the LiDAR layer). Small herds (3 to 6) at the forest's edges and in
## its clearings, round the one flown wherever it goes: a herd left far behind is set down again ahead, out of sight.
## They graze, heads down, now and then stepping on a little, the herd keeping together; the drone near (the robot on
## the ground, a quadcopter low over them), or a shot heard, their heads come up and they watch it; nearer still, or
## fired at near, they bound away from it, into the trees, and settle again further off. Not hit by the weapon (the
## ground and the trees only, Adrian). What the sensors make of them, as of the people: a return from far, the shape
## known as a deer once seen a while nearer, the figure drawn near; none behind a hill, broken under the trees.
## Places: the scene's (x east, y north, z up); a heading in radians from the north, clockwise.

const SceneData := preload("res://scripts/scene_data.gd")

const HERDS := 8
const AROUND := Vector2(250.0, 1400.0)  # m from the one flown: where a herd is set down
const LEFT_FAR := 2200.0            # m: a herd so far from it set down again
const WARY := 90.0                  # m: the drone so near, they look up and watch it
const FLEE := 45.0                  # m: so near, they run
const SHOT_HEARD := 250.0           # m: a shot within so far: they watch; within FLEE * 3: they run
const LOW := 60.0                   # m: a quadcopter lower than this over the ground is the drone near
const CALM_AFTER := 9.0             # s of nothing near: grazing again
const GRAZE_PACE := 0.35            # m/s: stepping on, grazing
const RUN_PACE := 9.0               # m/s: bounding away
const SEEN_FAR := 600.0             # m: a return seen
const KNOWN_FAR := 350.0            # m: known as a deer, once seen KNOWN_AFTER s within this
const KNOWN_AFTER := 1.0
const FIGURE_FAR := 220.0           # m: the figure drawn
const STEP := 1.0 / 30.0            # s

enum { GRAZE, WATCH, RUN }


class Deer:
	var id := 0
	var herd := 0
	var size := 1.0                 # (a fawn smaller, a stag bigger)
	var stag := false
	var pos := Vector2.ZERO
	var z := 0.0                    # the ground under it
	var yaw := 0.0
	var v := 0.0
	var phase := 0.0                # of its stride
	var head := 0.0                 # 0 down, grazing; 1 up
	var state := GRAZE
	var until := 0.0                # (grazing) its next step on, or its stop
	var stepping := false
	var aim := Vector2.ZERO         # (stepping or running) where to
	var calm_at := 0.0              # when nothing was last near
	var clock := 0.0
	# what the sensors make of it
	var dist := INF
	var in_sight := false
	var covered := false
	var seen := 0.0
	var sense_in := 0.0


class Herd:
	var id := 0
	var home := Vector2.ZERO        # its middle
	var deer: Array = []


var deer: Array[Deer] = []
var herds: Array[Herd] = []
var scene: SceneData
var rng := RandomNumberGenerator.new()
var _left := 0.0
var _check := 0.0


## Herds set down round a place (the scene's), at the forest's edges. False when there is no forest (the trees not
## read yet).
func start(a_scene: SceneData, at: Vector2) -> bool:
	scene = a_scene
	deer.clear()
	herds.clear()
	rng.seed = 20261219
	if scene.trees == null or not scene.trees.ready():
		return false
	for k in HERDS:
		var h := Herd.new()
		h.id = k
		herds.append(h)
		_place(h, at, false)
	return true


## A spot at the forest's edge or in a clearing: open ground (no trunk within 7 m), trees round it (four within
## 30 m), not steep, so far from a place; INF when none was found.
func edge_near(at: Vector2, reach: Vector2, away_from := Vector3.INF) -> Vector2:
	for tries in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(reach.x, reach.y)
		var p := at + Vector2(sin(a), cos(a)) * d
		if away_from != Vector3.INF and Vector2(away_from.x, away_from.y).distance_to(p) < reach.x:
			continue
		if _open_edge(p):
			return p
	return Vector2.INF


func _open_edge(p: Vector2) -> bool:
	var tr := scene.trees
	var round_it := 0
	for id in tr.near(p.x, p.y, 30.0):
		var t := tr.tree(id)
		var d := Vector2(t[0] - p.x, t[1] - p.y).length()
		if d < 7.0 and int(t[4]) != 2:
			return false
		if d < 30.0:
			round_it += 1
	if round_it < 4:
		return false
	var g := scene.surface_at(p.x, p.y)
	for o: Vector2 in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
		if absf(scene.surface_at(p.x + o.x, p.y + o.y) - g) > 3.5:     # (over 30 degrees)
			return false
	return true


func _place(h: Herd, at: Vector2, ahead: bool, eye := Vector3.INF) -> void:
	var p := edge_near(at, Vector2(AROUND.y * 0.6, AROUND.y) if ahead else AROUND, eye)
	if p == Vector2.INF:
		p = at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized() * AROUND.y
	h.home = p
	for d: Deer in h.deer:
		deer.erase(d)
	h.deer.clear()
	var n := rng.randi_range(3, 6)
	for k in n:
		var d := Deer.new()
		d.id = h.id * 10 + k
		d.herd = h.id
		d.stag = k == 0 and rng.randf() < 0.6
		d.size = 1.12 if d.stag else (rng.randf_range(0.62, 0.75) if k == n - 1 and n > 3 else rng.randf_range(0.92, 1.04))
		d.pos = p + Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0))
		d.z = scene.surface_at(d.pos.x, d.pos.y)
		d.yaw = rng.randf() * TAU
		d.phase = rng.randf()
		d.until = rng.randf_range(1.0, 8.0)
		d.clock = rng.randf() * 10.0
		h.deer.append(d)
		deer.append(d)


## Time on (dt s): they graze, watch, run. drone: the one flown (the scene's place), near: whether it counts as near
## them (on the ground, or low in the air); shot: where a shot was fired just now (or INF).
func step(dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	_check -= dt
	if _check <= 0.0:                   # (herds left far behind set down again, ahead, out of sight)
		_check = 2.0
		for h in herds:
			if h.home.distance_to(Vector2(drone.x, drone.y)) > LEFT_FAR:
				_place(h, Vector2(drone.x, drone.y), true, drone)
	_left = minf(_left + dt, 1.0)
	while _left >= STEP:
		_left -= STEP
		for h in herds:
			_step_herd(h, STEP, drone, near_ok, shot)
		shot = Vector3.INF               # (heard once)


func _step_herd(h: Herd, dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	var nearest := INF
	var from := Vector2.ZERO
	var middle := Vector2.ZERO
	for d: Deer in h.deer:
		middle += d.pos
	middle /= maxf(h.deer.size(), 1)
	h.home = middle
	if near_ok:
		nearest = middle.distance_to(Vector2(drone.x, drone.y))
		from = Vector2(drone.x, drone.y)
	var heard := INF
	if shot != Vector3.INF:
		heard = middle.distance_to(Vector2(shot.x, shot.y))
	var run := nearest < FLEE or heard < FLEE * 3.0
	var watch := nearest < WARY or heard < SHOT_HEARD
	if heard < SHOT_HEARD and nearest == INF:
		from = Vector2(shot.x, shot.y)
	var flee_to := Vector2.INF
	if run:                              # (the herd away together, the same way: each keeps its place in it)
		var away := (middle - from).normalized() if middle.distance_to(from) > 0.1 else Vector2(1, 0)
		flee_to = middle + away.rotated(rng.randf_range(-0.3, 0.3)) * rng.randf_range(110.0, 160.0)
	for d: Deer in h.deer:
		d.clock += dt
		if run and d.state != RUN:
			d.state = RUN
			d.aim = flee_to + (d.pos - middle) * 0.6
			d.phase = rng.randf()
		elif watch and d.state == GRAZE:
			d.state = WATCH
		if run or watch:
			d.calm_at = d.clock
		match d.state:
			GRAZE:
				_graze(d, h, dt)
			WATCH:
				d.v = maxf(d.v - 3.0 * dt, 0.0)
				d.head = minf(d.head + dt / 0.4, 1.0)
				var to := from - d.pos
				_turn_to(d, atan2(to.x, to.y), 2.0 * dt)
				if d.clock - d.calm_at > CALM_AFTER * 0.5:
					d.state = GRAZE
					d.until = d.clock + rng.randf_range(1.0, 4.0)
			RUN:
				d.head = minf(d.head + dt / 0.2, 1.0)
				var to := d.aim - d.pos
				if to.length() < 4.0 or d.clock - d.calm_at > CALM_AFTER:
					d.state = WATCH if d.clock - d.calm_at < CALM_AFTER else GRAZE
					d.until = d.clock + rng.randf_range(2.0, 6.0)
				else:
					_turn_to(d, atan2(to.x, to.y), 4.0 * dt)
					d.v = minf(d.v + 8.0 * dt, RUN_PACE * (0.9 + 0.2 * d.size))
		if d.state != RUN and d.state != GRAZE:
			d.v = maxf(d.v - 4.0 * dt, 0.0)
		if d.state == RUN and d.v < 0.5 and d.aim.distance_to(d.pos) < 4.0:
			d.v = 0.0
		_move(d, dt)


func _graze(d: Deer, h: Herd, dt: float) -> void:
	d.head = maxf(d.head - dt / 0.8, 0.0) if not d.stepping or d.v < 0.2 else minf(d.head + dt / 0.6, 0.45)
	if d.clock >= d.until:
		d.stepping = not d.stepping
		if d.stepping:                  # a few steps on, kept near the herd's middle
			var off := d.pos - h.home
			var dir := Vector2(sin(d.yaw), cos(d.yaw)).rotated(rng.randf_range(-1.2, 1.2))
			if off.length() > 10.0:
				dir = -off.normalized()
			d.aim = d.pos + dir * rng.randf_range(1.5, 5.0)
			d.until = d.clock + rng.randf_range(3.0, 8.0)
		else:
			d.until = d.clock + rng.randf_range(4.0, 14.0)
	if d.stepping:
		var to := d.aim - d.pos
		if to.length() < 0.3:
			d.stepping = false
			d.until = d.clock + rng.randf_range(4.0, 14.0)
		else:
			_turn_to(d, atan2(to.x, to.y), 1.5 * dt)
			d.v = minf(d.v + 1.0 * dt, GRAZE_PACE)
	else:
		d.v = maxf(d.v - 1.0 * dt, 0.0)


func _turn_to(d: Deer, yaw: float, most: float) -> void:
	d.yaw = fposmod(d.yaw + clampf(wrapf(yaw - d.yaw, -PI, PI), -most, most), TAU)


func _move(d: Deer, dt: float) -> void:
	var ahead := Vector2(sin(d.yaw), cos(d.yaw))
	var to := d.pos + ahead * d.v * dt
	var rise := scene.surface_at(to.x, to.y) - d.z
	if d.v * dt > 1e-4 and rise / (d.v * dt) > 1.2:    # (a slope too steep ahead: round it)
		d.yaw = fposmod(d.yaw + 0.6, TAU)
		return
	d.pos = to
	d.z = scene.surface_at(d.pos.x, d.pos.y)
	var stride := (1.3 if d.state != RUN else 3.6) * d.size
	d.phase = fposmod(d.phase + d.v * dt / stride, 1.0)


## Its figure, as the sensors draw it: lines (pairs of points), its head's place, its eye's height for brackets.
func figure(d: Deer) -> Dictionary:
	var s := d.size
	var f2 := Vector2(sin(d.yaw), cos(d.yaw))
	var f := Vector3(f2.x, f2.y, 0.0)
	var r := Vector3(f2.y, -f2.x, 0.0)
	var up := Vector3(0, 0, 1)
	var base := Vector3(d.pos.x, d.pos.y, d.z)
	var running := d.state == RUN and d.v > 2.0
	var ph := TAU * d.phase
	var bob := (0.06 * absf(sin(ph)) if running else 0.0) * s
	var shoulder_h := 0.95 * s + bob
	var hip_h := 0.92 * s + bob
	var half := 0.55 * s
	var shoulders := base + f * half + up * shoulder_h
	var hips := base - f * half + up * hip_h
	var lines := PackedVector3Array()
	lines.append_array([hips, shoulders])
	var belly := 0.18 * s
	lines.append_array([hips - up * belly * 0.6, shoulders - up * belly])
	# the neck and the head: up (watching, running) or down to the grass
	var up_k := d.head
	var neck_dir := (f * (0.55 - 0.15 * up_k) + up * (-0.75 + 1.6 * up_k)).normalized()
	var neck_top := shoulders + neck_dir * 0.55 * s
	var nose_dir := (f * 0.9 + up * (-0.6 + 0.3 * up_k)).normalized()
	var nose := neck_top + nose_dir * 0.26 * s
	lines.append_array([shoulders, neck_top, neck_top, nose])
	var ear := neck_top + (up * 0.9 - f * 0.4).normalized() * 0.13 * s
	lines.append_array([neck_top + r * 0.04 * s, ear + r * 0.06 * s, neck_top - r * 0.04 * s, ear - r * 0.06 * s])
	if d.stag:                          # its antlers
		for side in [-1.0, 1.0]:
			var b0: Vector3 = neck_top + r * side * 0.05 * s
			var b1: Vector3 = b0 + (up * 0.9 + r * side * 0.35 - f * 0.2).normalized() * 0.32 * s
			var b2: Vector3 = b1 + (up * 0.8 + r * side * 0.3 - f * 0.4).normalized() * 0.22 * s
			lines.append_array([b0, b1, b1, b2, b1, b1 + (f * 0.8 + up * 0.6).normalized() * 0.14 * s])
	var tail := hips + (-f * 0.8 + up * (0.4 if running else -0.4)).normalized() * 0.15 * s
	lines.append_array([hips, tail])
	# the legs: walking, two by two across (left fore with right hind); running, bounding (the fores, then the hinds)
	var leg := 0.55 * s
	for k in 4:
		var fore := k < 2
		var side := -1.0 if k % 2 == 0 else 1.0
		var top: Vector3 = (shoulders if fore else hips) - up * (belly * (1.0 if fore else 0.6)) + r * side * 0.1 * s
		var off := 0.0
		if running:
			off = 0.0 if fore else 0.5
			off += 0.08 if side > 0.0 else 0.0
		else:
			off = (0.0 if (fore == (side < 0.0)) else 0.5)
		var a := TAU * (d.phase + off)
		var amp := clampf(d.v / (3.0 if not running else 6.0), 0.0, 1.0) * (0.55 if running else 0.32)
		var swing := sin(a) * amp
		var lift := maxf(0.0, cos(a)) * amp * 0.5
		var knee_dir := (-up * cos(swing) + f * sin(swing)).normalized()
		var knee := top + knee_dir * leg * 0.5
		var bend := (0.35 + lift) * (1.0 if fore else -1.0)    # (the fore knee bends back, the hock forward)
		var low_dir := (-up * cos(swing + bend * 0.6) + f * sin(swing - bend * 0.6)).normalized()
		var hoof := knee + low_dir * leg * 0.55
		hoof.z = maxf(hoof.z, d.z + lift * 0.2 * s)
		lines.append_array([top, knee, knee, hoof])
	return {"lines": lines, "head": nose, "top": maxf(neck_top.z, (ear.z)) + (0.3 * s if d.stag else 0.0)}


## What the sensors make of them from an eye (dt s on), as of the people.
func sense(eye: Vector3, dt: float) -> void:
	for d in deer:
		var chest := Vector3(d.pos.x, d.pos.y, d.z + 0.8 * d.size)
		d.dist = eye.distance_to(chest)
		d.sense_in -= dt
		if d.sense_in <= 0.0:
			d.sense_in = 0.1 + 0.05 * (d.id % 3)
			d.in_sight = d.dist < SEEN_FAR and _clear(eye, chest)
			d.covered = d.in_sight and _under_trees(d)
		if d.in_sight and d.dist < KNOWN_FAR:
			d.seen = minf(d.seen + dt, 4.0)
		else:
			d.seen = maxf(d.seen - 0.5 * dt, 0.0)


func known(d: Deer) -> bool:
	return d.seen >= KNOWN_AFTER


func sure(d: Deer) -> float:
	var near := 1.0 - clampf(d.dist / KNOWN_FAR, 0.0, 1.0)
	return clampf(0.55 + 0.4 * near + 0.03 * minf(d.seen - KNOWN_AFTER, 2.0) - (0.2 if d.covered else 0.0), 0.3, 0.99)


func _clear(eye: Vector3, p: Vector3) -> bool:
	var n := clampi(int(eye.distance_to(p) / 12.0), 6, 50)
	for k in range(1, n):
		var q := eye.lerp(p, float(k) / n)
		if scene.surface_at(q.x, q.y) > q.z + 0.2:
			return false
	return true


func _under_trees(d: Deer) -> bool:
	for id in scene.trees.near(d.pos.x, d.pos.y, 0.0):
		var t := scene.trees.tree(id)
		if int(t[4]) != 2 and t[2] > 2.0:
			return true
	return false
