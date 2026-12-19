extends RefCounted
## The fauna, first the deer (Adrian, 19 Dec 2026: "can we add fauna too?", then "yes, start with the deer"; the
## bible: animals as orange vector silhouettes in the LiDAR layer). Small herds (3 to 6) at the forest's edges and in
## its clearings, round the one flown wherever it goes: a herd left far behind is set down again ahead, out of sight.
## They graze, heads down, now and then stepping on a little, the herd keeping together; the drone near (the robot on
## the ground, a quadcopter low over them), or a shot heard, their heads come up and they watch it; nearer still, or
## fired at near, they bound away from it, into the trees, and settle again further off. Not hit by the weapon (the
## ground and the trees only, Adrian). What the sensors make of them, as of the people: a return from far, the shape
## known as a deer once seen a while nearer, the figure drawn near; none behind a hill, broken under the trees.
## Then the wolves (Adrian, 19 Dec 2026: "on to the wolves"): two packs of 3 to 6 in the forest, trotting in a
## file behind the one leading from place to place; a herd of deer near, they hunt it (the deer bolt, the wolves
## gallop after them a while, then give up: nothing is caught); the drone near, they stop and watch it, nearer they
## slink off, a shot heard and they run.
## Then the bears (Adrian, 19 Dec 2026: "on to the bears"): three, alone or a sow with her cubs, foraging slowly in
## the forest, nose down; the drone near, they stop and rise on their hind legs to look at it; nearer, a lone bear
## lumbers off, a sow with cubs charges it (a bluff: she stops short of it, stares, then leads the cubs away); a
## shot heard and they run.
## Then the birds (Adrian, 19 Dec 2026: "on to the birds"): flocks of small birds feeding on the ground in the
## clearings, flushed by the drone near or a shot (up together, a loose flock wheeling off at some 20 to 35 m over
## the land, down again in another clearing a few hundred metres off); and raptors soaring in wide circles high over
## the forest, drifting with the wind.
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
const PACKS := 2                    # the wolves
const PACK_WARY := 130.0            # m: the drone so near, they stop and watch it
const PACK_BACK := 55.0             # m: so near, they slink off (a trot, looking back)
const TROT := 2.4                   # m/s: on the move
const WOLF_RUN := 11.0              # m/s: hunting, or a shot heard
const HUNT_NEAR := 170.0            # m: a herd of deer so near, they hunt it
const HUNT_FOR := 20.0              # s: then they give up,
const HUNT_REST := 90.0             # s: and rest from it so long
const SCARE := Vector2(60.0, 140.0) # m: the deer bolt from a wolf so near (from a hunting one: the second)

const BEARS := 3
const BEAR_WARY := 110.0            # m: the drone so near, they stop and rise to look at it
const BEAR_CLOSE := 40.0            # m: so near, off (alone), or a bluff charge (a sow with cubs)
const FORAGE := 0.7                 # m/s: foraging on
const BEAR_RUN := 9.0               # m/s: a shot heard; charging, a little more
const CHARGE_STOP := 18.0           # m: a charge stops so short of the drone (she skids on some 6 m) (or after CHARGE_FOR s)
const CHARGE_FOR := 4.0
const BEAR_SCARE := 50.0            # m: the deer bolt from a bear so near

const FLOCKS := 3
const RAPTORS := 2
const BIRD_FLUSH := 45.0            # m: the drone so near, a flock is up
const BIRD_HEARD := 300.0           # m: a shot so near, too
const FLY_PACE := 13.0              # m/s: a flock on the wing
const SOAR_PACE := 9.0              # m/s: a raptor circling
const WIND := Vector2(0.5, 0.25)    # m/s: the raptors' circles drift so

enum { GRAZE, WATCH, RUN, ROAM, HUNT, CHARGE, FEED, FLY, SOAR }


class Animal:
	var id := 0
	var herd := 0
	var size := 1.0                 # (a fawn smaller, a stag bigger)
	var stag := false
	var wolf := false               # (a wolf; else a deer)
	var bear := false               # (a bear, a cub if small)
	var stand := 0.0                # (a bear) 0 on all fours, 1 up on its hind legs
	var bird := false               # (a bird: z its body's height, not the ground's; a raptor; its place in the flock)
	var raptor := false
	var off := Vector3.ZERO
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
	var members: Array = []
	var wolf := false               # (a pack: its mode, where it is going, how fast, what it hunts)
	var mode := ROAM
	var goal := Vector2.ZERO
	var pace := 0.0
	var prey: Herd = null
	var clock := 0.0
	var calm_at := 0.0
	var hunt_until := 0.0
	var cool := 0.0
	var watch_from := Vector2.ZERO
	var bear := false               # (bears: alone, or a sow and her cubs; when she charged; foraging on or still)
	var charged := -1.0
	var until := 0.0
	var foraging := false
	var birds := false              # (birds: a flock or a raptor; the flock's middle in the air, its height over the
	var center := Vector3.ZERO      # land, which way it flies, where it lands; a raptor's circle and where on it)
	var cruise := 0.0
	var yaw := 0.0
	var land := Vector2.ZERO
	var radius := 0.0
	var turn := 0.0


var animals: Array[Animal] = []
var herds: Array[Herd] = []         # (the deer)
var packs: Array[Herd] = []         # (the wolves)
var bears: Array[Herd] = []         # (the bears)
var flocks: Array[Herd] = []        # (the birds: flocks of small ones, and the raptors)
var scene: SceneData
var rng := RandomNumberGenerator.new()
var _left := 0.0
var _check := 0.0


## Herds set down round a place (the scene's), at the forest's edges. False when there is no forest (the trees not
## read yet).
func start(a_scene: SceneData, at: Vector2) -> bool:
	scene = a_scene
	animals.clear()
	herds.clear()
	packs.clear()
	bears.clear()
	flocks.clear()
	rng.seed = 20261219
	if scene.trees == null or not scene.trees.ready():
		return false
	for k in HERDS:
		var h := Herd.new()
		h.id = k
		herds.append(h)
		_place(h, at, false)
	for k in PACKS:
		var h := Herd.new()
		h.id = HERDS + k
		h.wolf = true
		packs.append(h)
		_place_pack(h, at, false)
	for k in BEARS:
		var h := Herd.new()
		h.id = HERDS + PACKS + k
		h.bear = true
		bears.append(h)
		_place_bears(h, at, false, Vector3.INF, k == 0 or rng.randf() < 0.3)
	for k in FLOCKS + RAPTORS:
		var h := Herd.new()
		h.id = HERDS + PACKS + BEARS + k
		h.birds = true
		flocks.append(h)
		if k < FLOCKS:
			_place_flock(h, at, false)
		else:
			_place_raptor(h, at, false)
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
	for d: Animal in h.members:
		animals.erase(d)
	h.members.clear()
	var n := rng.randi_range(3, 6)
	for k in n:
		var d := Animal.new()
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
		h.members.append(d)
		animals.append(d)


## Time on (dt s): they graze, watch, run. drone: the one flown (the scene's place), near: whether it counts as near
## them (on the ground, or low in the air); shot: where a shot was fired just now (or INF).
func step(dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	_check -= dt
	if _check <= 0.0:                   # (herds left far behind set down again, ahead, out of sight)
		_check = 2.0
		for h in herds:
			if h.home.distance_to(Vector2(drone.x, drone.y)) > LEFT_FAR:
				_place(h, Vector2(drone.x, drone.y), true, drone)
		for h in packs:
			if h.home.distance_to(Vector2(drone.x, drone.y)) > LEFT_FAR:
				_place_pack(h, Vector2(drone.x, drone.y), true, drone)
		for h in flocks:
			if h.home.distance_to(Vector2(drone.x, drone.y)) > LEFT_FAR:
				if h.members[0].raptor:
					_place_raptor(h, Vector2(drone.x, drone.y), true, drone)
				else:
					_place_flock(h, Vector2(drone.x, drone.y), true, drone)
		for h in bears:
			if h.home.distance_to(Vector2(drone.x, drone.y)) > LEFT_FAR:
				_place_bears(h, Vector2(drone.x, drone.y), true, drone, h.members.size() > 1)
	_left = minf(_left + dt, 1.0)
	while _left >= STEP:
		_left -= STEP
		for h in herds:
			_step_herd(h, STEP, drone, near_ok, shot)
		for h in packs:
			_step_pack(h, STEP, drone, near_ok, shot)
		for h in bears:
			_step_bears(h, STEP, drone, near_ok, shot)
		for h in flocks:
			if h.members[0].raptor:
				_step_raptor(h, STEP)
			else:
				_step_flock(h, STEP, drone, near_ok, shot)
		shot = Vector3.INF               # (heard once)


func _step_herd(h: Herd, dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	var nearest := INF
	var from := Vector2.ZERO
	var middle := Vector2.ZERO
	for d: Animal in h.members:
		middle += d.pos
	middle /= maxf(h.members.size(), 1)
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
	var wolf_d := INF                    # (a wolf near: they bolt from it)
	for p in packs:
		for w: Animal in p.members:
			var dd := middle.distance_to(w.pos)
			if dd < (SCARE.y if p.mode == HUNT else SCARE.x) and dd < wolf_d:
				wolf_d = dd
				if dd < nearest:
					from = w.pos
	for b in bears:
		for w: Animal in b.members:
			var dd := middle.distance_to(w.pos)
			if dd < BEAR_SCARE and dd < wolf_d:
				wolf_d = dd
				if dd < nearest:
					from = w.pos
	if wolf_d < INF:
		run = true
	var flee_to := Vector2.INF
	if run:                              # (the herd away together, the same way: each keeps its place in it)
		var away := (middle - from).normalized() if middle.distance_to(from) > 0.1 else Vector2(1, 0)
		flee_to = middle + away.rotated(rng.randf_range(-0.3, 0.3)) * rng.randf_range(110.0, 160.0)
	for d: Animal in h.members:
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


func _graze(d: Animal, h: Herd, dt: float) -> void:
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


func _turn_to(d: Animal, yaw: float, most: float) -> void:
	d.yaw = fposmod(d.yaw + clampf(wrapf(yaw - d.yaw, -PI, PI), -most, most), TAU)


func _move(d: Animal, dt: float) -> void:
	var ahead := Vector2(sin(d.yaw), cos(d.yaw))
	var to := d.pos + ahead * d.v * dt
	var rise := scene.surface_at(to.x, to.y) - d.z
	if d.v * dt > 1e-4 and rise / (d.v * dt) > 1.2:    # (a slope too steep ahead: round it)
		d.yaw = fposmod(d.yaw + 0.6, TAU)
		return
	d.pos = to
	d.z = scene.surface_at(d.pos.x, d.pos.y)
	var stride := (3.6 if d.state == RUN or d.state == HUNT else (1.5 if d.wolf else (1.0 if d.bear else 1.3))) * d.size
	d.phase = fposmod(d.phase + d.v * dt / stride, 1.0)


## Its figure, as the sensors draw it: lines (pairs of points), its head's place, its eye's height for brackets.
func figure(d: Animal) -> Dictionary:
	if d.bird:
		return _bird_figure(d)
	if d.wolf:
		return _wolf_figure(d)
	if d.bear:
		return _bear_figure(d)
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
	_legs(lines, d, shoulders, hips, f, r, belly, 0.55 * s, running)
	return {"lines": lines, "head": nose, "top": maxf(neck_top.z, (ear.z)) + (0.3 * s if d.stag else 0.0)}


## What the sensors make of them from an eye (dt s on), as of the people.
func sense(eye: Vector3, dt: float) -> void:
	for d in animals:
		var body := chest(d)
		d.dist = eye.distance_to(body)
		d.sense_in -= dt
		if d.sense_in <= 0.0:
			d.sense_in = 0.1 + 0.05 * (d.id % 3)
			d.in_sight = d.dist < SEEN_FAR and _clear(eye, body)
			d.covered = d.in_sight and _under_trees(d) and not (d.bird and d.state != FEED)
		if d.in_sight and d.dist < KNOWN_FAR:
			d.seen = minf(d.seen + dt, 4.0)
		else:
			d.seen = maxf(d.seen - 0.5 * dt, 0.0)


func known(d: Animal) -> bool:
	return d.seen >= KNOWN_AFTER


func sure(d: Animal) -> float:
	var near := 1.0 - clampf(d.dist / KNOWN_FAR, 0.0, 1.0)
	return clampf(0.55 + 0.4 * near + 0.03 * minf(d.seen - KNOWN_AFTER, 2.0) - (0.2 if d.covered else 0.0), 0.3, 0.99)


func _clear(eye: Vector3, p: Vector3) -> bool:
	var n := clampi(int(eye.distance_to(p) / 12.0), 6, 50)
	for k in range(1, n):
		var q := eye.lerp(p, float(k) / n)
		if scene.surface_at(q.x, q.y) > q.z + 0.2:
			return false
	return true


func _under_trees(d: Animal) -> bool:
	for id in scene.trees.near(d.pos.x, d.pos.y, 0.0):
		var t := scene.trees.tree(id)
		if int(t[4]) != 2 and t[2] > 2.0:
			return true
	return false


## Four legs (pairs of points onto lines) from the shoulders and the hips: walking or trotting, two by two across
## (the left fore with the right hind); running, bounding (the fores, then the hinds).
func _legs(lines: PackedVector3Array, d: Animal, shoulders: Vector3, hips: Vector3, f: Vector3, r: Vector3, belly: float,
		leg: float, running: bool) -> void:
	var s := d.size
	var up := Vector3(0, 0, 1)
	# the legs: walking, two by two across (left fore with right hind); running, bounding (the fores, then the hinds)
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


## A wolf's figure: lower and longer than a deer's, its head carried forward (low, on the move; up, watching), its
## ears pricked, its tail hanging (straight out behind, running).
func _wolf_figure(d: Animal) -> Dictionary:
	var s := d.size
	var f2 := Vector2(sin(d.yaw), cos(d.yaw))
	var f := Vector3(f2.x, f2.y, 0.0)
	var r := Vector3(f2.y, -f2.x, 0.0)
	var up := Vector3(0, 0, 1)
	var base := Vector3(d.pos.x, d.pos.y, d.z)
	var running := (d.state == RUN or d.state == HUNT) and d.v > 3.0
	var bob := (0.05 * absf(sin(TAU * d.phase)) if running else 0.0) * s
	var shoulders := base + f * 0.5 * s + up * (0.76 * s + bob)
	var hips := base - f * 0.5 * s + up * (0.72 * s + bob)
	var lines := PackedVector3Array()
	var belly := 0.2 * s
	lines.append_array([hips, shoulders, hips - up * belly * 0.5, shoulders - up * belly])
	var h := d.head
	var neck_top := shoulders + (f * (0.9 - 0.3 * h) + up * (-0.1 + 0.7 * h)).normalized() * 0.32 * s
	var nose := neck_top + (f * 0.95 + up * (-0.3 + 0.15 * h)).normalized() * 0.3 * s
	var jaw := neck_top - up * 0.09 * s + f * 0.05 * s
	lines.append_array([shoulders, neck_top, neck_top, nose, nose, jaw])
	for side in [-1.0, 1.0]:            # its ears: pricked, pointed
		var e0: Vector3 = neck_top + r * side * 0.05 * s
		var tip: Vector3 = e0 + (up * 0.9 - f * 0.25 + r * side * 0.15).normalized() * 0.13 * s
		lines.append_array([e0, tip, tip, e0 - f * 0.07 * s])
	var t1 := hips + (-f * 0.6 + up * (0.1 if running else -0.75)).normalized() * 0.24 * s
	var t2 := t1 + (-f * 0.8 + up * (0.05 if running else -0.6)).normalized() * 0.24 * s
	lines.append_array([hips, t1, t1, t2])
	_legs(lines, d, shoulders, hips, f, r, belly, 0.5 * s, running)
	return {"lines": lines, "head": nose, "top": maxf(neck_top.z, nose.z) + 0.13 * s}


## A spot in the forest: trees round (eight within 25 m), a gap for a wolf (no trunk within 2.5 m), not steep.
func _in_forest(p: Vector2) -> bool:
	var tr := scene.trees
	var round_it := 0
	for id in tr.near(p.x, p.y, 25.0):
		var t := tr.tree(id)
		var d := Vector2(t[0] - p.x, t[1] - p.y).length()
		if d < 2.5 and int(t[4]) != 2:
			return false
		if d < 25.0:
			round_it += 1
	if round_it < 8:
		return false
	var g := scene.surface_at(p.x, p.y)
	for o: Vector2 in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
		if absf(scene.surface_at(p.x + o.x, p.y + o.y) - g) > 3.5:
			return false
	return true


func forest_near(at: Vector2, reach: Vector2, away_from := Vector3.INF) -> Vector2:
	for tries in 60:
		var a := rng.randf() * TAU
		var p := at + Vector2(sin(a), cos(a)) * rng.randf_range(reach.x, reach.y)
		if away_from != Vector3.INF and Vector2(away_from.x, away_from.y).distance_to(p) < reach.x:
			continue
		if _in_forest(p):
			return p
	return at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized() * reach.y


func _place_pack(h: Herd, at: Vector2, ahead: bool, eye := Vector3.INF) -> void:
	var p := forest_near(at, Vector2(AROUND.y * 0.6, AROUND.y) if ahead else AROUND, eye)
	h.home = p
	for d: Animal in h.members:
		animals.erase(d)
	h.members.clear()
	h.mode = ROAM
	h.goal = forest_near(p, Vector2(250.0, 700.0))
	h.cool = rng.randf_range(0.0, 30.0)
	h.prey = null
	var n := rng.randi_range(3, 6)
	for k in n:
		var d := Animal.new()
		d.wolf = true
		d.id = h.id * 10 + k
		d.herd = h.id
		d.size = 1.1 if k == 0 else rng.randf_range(0.9, 1.0)
		var back := (p - h.goal).normalized()
		d.pos = p + back * 2.6 * k + Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
		d.z = scene.surface_at(d.pos.x, d.pos.y)
		d.yaw = atan2(-back.x, -back.y)
		d.phase = rng.randf()
		d.head = 0.35
		d.state = ROAM
		h.members.append(d)
		animals.append(d)


func _mode(h: Herd, mode: int) -> void:
	h.mode = mode
	for d: Animal in h.members:
		d.state = mode


## A pack off (away from a place), so fast, so far: together, the way it is going.
func _pack_off(h: Herd, middle: Vector2, from: Vector2, pace: float, far: float) -> void:
	var away := (middle - from).normalized() if middle.distance_to(from) > 0.1 else Vector2(1, 0)
	h.goal = middle + away.rotated(rng.randf_range(-0.3, 0.3)) * far
	h.pace = pace
	_mode(h, RUN)


func _go(d: Animal, to: Vector2, pace: float, dt: float, turn := 3.0) -> void:
	var gap := to - d.pos
	if gap.length() > 0.3:
		_turn_to(d, atan2(gap.x, gap.y), turn * dt)
	var want := pace if gap.length() > 0.3 else 0.0
	d.v = move_toward(d.v, want, 6.0 * dt)


func _step_pack(h: Herd, dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	h.clock += dt
	h.cool -= dt
	var middle := Vector2.ZERO
	for d: Animal in h.members:
		middle += d.pos
	middle /= maxf(h.members.size(), 1)
	h.home = middle
	var dr := Vector2(drone.x, drone.y)
	var nearest := middle.distance_to(dr) if near_ok else INF
	var heard := middle.distance_to(Vector2(shot.x, shot.y)) if shot != Vector3.INF else INF
	if heard < SHOT_HEARD:
		_pack_off(h, middle, Vector2(shot.x, shot.y), WOLF_RUN, 250.0)
	elif nearest < PACK_BACK and h.mode != RUN:
		_pack_off(h, middle, dr, TROT * 2.0, 170.0)
	elif nearest < PACK_WARY and (h.mode == ROAM or h.mode == HUNT):
		_mode(h, WATCH)
	if nearest < PACK_WARY or heard < SHOT_HEARD:
		h.calm_at = h.clock
		h.watch_from = dr if nearest < PACK_WARY else Vector2(shot.x, shot.y)
	match h.mode:
		ROAM:
			if h.cool <= 0.0:
				for prey in herds:
					if prey.home.distance_to(middle) < HUNT_NEAR:
						h.prey = prey
						h.hunt_until = h.clock + HUNT_FOR
						_mode(h, HUNT)
						break
			if h.members[0].pos.distance_to(h.goal) < 8.0:
				h.goal = forest_near(h.goal, Vector2(250.0, 700.0))
		WATCH:
			if h.clock - h.calm_at > 10.0:
				_mode(h, ROAM)
		RUN:
			if middle.distance_to(h.goal) < 10.0:
				_mode(h, WATCH)
				h.calm_at = h.clock - 4.0
		HUNT:
			if h.clock > h.hunt_until or h.prey == null or h.prey.home.distance_to(middle) > 260.0:
				_mode(h, ROAM)
				h.cool = HUNT_REST
				h.prey = null
				h.goal = forest_near(middle, Vector2(250.0, 700.0))
	for k in h.members.size():
		var d: Animal = h.members[k]
		d.clock += dt
		match h.mode:
			ROAM:
				d.head = move_toward(d.head, 0.35, dt)
				if k == 0:
					_go(d, h.goal, TROT, dt, 1.5)
				else:                    # (in a file, each behind the one ahead)
					var ahead: Animal = h.members[k - 1]
					var spot := ahead.pos - Vector2(sin(ahead.yaw), cos(ahead.yaw)) * 2.6
					_go(d, spot, clampf(d.pos.distance_to(spot) * 1.2, 0.0, TROT * 1.6), dt)
			WATCH:
				d.head = move_toward(d.head, 1.0, 2.5 * dt)
				var to := h.watch_from - d.pos
				_turn_to(d, atan2(to.x, to.y), 2.0 * dt)
				d.v = move_toward(d.v, 0.0, 5.0 * dt)
			RUN:
				d.head = move_toward(d.head, 0.3, 2.0 * dt)
				_go(d, h.goal + (d.pos - middle) * 0.5, h.pace * (0.95 + 0.05 * d.size), dt, 4.0)
			HUNT:
				d.head = move_toward(d.head, 0.2, 2.0 * dt)
				var best := Vector2.INF
				for prey: Animal in h.prey.members:
					if best == Vector2.INF or prey.pos.distance_to(d.pos) < best.distance_to(d.pos):
						best = prey.pos
				_go(d, best, WOLF_RUN * (0.85 + 0.1 * d.size), dt, 4.0)
		_move(d, dt)


## A bear's figure: heavy, a hump over the shoulders, the head low and the snout long, small round ears, a stub of
## a tail; up on its hind legs (stand), the body upright on them, the forelegs hanging.
func _bear_figure(d: Animal) -> Dictionary:
	var s := d.size
	var f2 := Vector2(sin(d.yaw), cos(d.yaw))
	var f := Vector3(f2.x, f2.y, 0.0)
	var r := Vector3(f2.y, -f2.x, 0.0)
	var up := Vector3(0, 0, 1)
	var base := Vector3(d.pos.x, d.pos.y, d.z)
	var running := (d.state == RUN or d.state == CHARGE) and d.v > 2.5
	var bob := (0.06 * absf(sin(TAU * d.phase)) if running else 0.0) * s
	var st := d.stand
	var hips := base - f * 0.6 * s * (1.0 - st) + up * lerpf(0.85 * s + bob, 0.62 * s, st)
	var spine := (f * (1.0 - st) + up * st * 1.6).normalized()
	var shoulders := hips + spine * 1.2 * s
	var hump := hips + spine * 0.85 * s + (up * (1.0 - st) - f * st).normalized() * 0.16 * s
	var lines := PackedVector3Array()
	var below := (-up * (1.0 - st) + f * st).normalized()
	var belly := 0.34 * s
	lines.append_array([hips, hump, hump, shoulders])
	lines.append_array([hips + below * belly * 0.6, shoulders + below * belly])
	var h := d.head
	var neck_top := shoulders + (spine * 0.5 + f * 0.5 + up * (-0.45 + 0.6 * h)).normalized() * 0.3 * s
	var nose := neck_top + (f * 0.9 + up * (-0.35 + 0.25 * h + 0.3 * st)).normalized() * 0.34 * s
	var chin := neck_top + below * 0.16 * s + f * 0.12 * s
	lines.append_array([shoulders, neck_top, neck_top, nose, nose, chin, chin, shoulders + below * belly * 0.7])
	for side in [-1.0, 1.0]:            # its ears: small, round (a short hook)
		var e0: Vector3 = neck_top + r * side * 0.09 * s
		var e1: Vector3 = e0 + (up * 0.8 - f * 0.3 + r * side * 0.4).normalized() * 0.09 * s
		lines.append_array([e0, e1, e1, e1 - f * 0.06 * s])
	lines.append_array([hips, hips - spine * 0.12 * s + up * 0.03 * s])
	if st < 0.05:
		_legs(lines, d, shoulders, hips, f, r, belly, 0.62 * s, running)
	else:                                # (rising, or up on its hind legs: they hold it; the forelegs on the ground
		for side in [-1.0, 1.0]:         # still, rising; up, hanging before it)
			var top: Vector3 = hips + r * side * 0.15 * s
			var foot := Vector3(top.x - f.x * 0.1 * s, top.y - f.y * 0.1 * s, d.z)
			var knee: Vector3 = (top + foot) / 2.0 + f * 0.12 * s
			lines.append_array([top, knee, knee, foot])
			var sh: Vector3 = shoulders + below * belly * 0.6 + r * side * 0.16 * s
			if st < 0.4:
				var paw := Vector3(sh.x + f.x * 0.1 * s, sh.y + f.y * 0.1 * s, d.z)
				var elbow: Vector3 = (sh + paw) / 2.0 - f * 0.08 * s
				lines.append_array([sh, elbow, elbow, paw])
			else:
				var elbow: Vector3 = sh + (f * 0.6 - up * 0.8).normalized() * 0.3 * s
				lines.append_array([sh, elbow, elbow, elbow + (f * 0.3 - up).normalized() * 0.25 * s])
	return {"lines": lines, "head": nose, "top": maxf(neck_top.z, maxf(hump.z, nose.z)) + 0.09 * s}


func _place_bears(h: Herd, at: Vector2, ahead: bool, eye := Vector3.INF, cubs := false) -> void:
	var p := forest_near(at, Vector2(AROUND.y * 0.6, AROUND.y) if ahead else AROUND, eye)
	h.home = p
	for d: Animal in h.members:
		animals.erase(d)
	h.members.clear()
	h.mode = ROAM
	h.goal = p
	h.until = 0.0
	h.charged = -1.0
	var n := (1 + rng.randi_range(1, 2)) if cubs else 1
	for k in n:
		var d := Animal.new()
		d.bear = true
		d.id = h.id * 10 + k
		d.herd = h.id
		d.size = rng.randf_range(0.95, 1.1) if k == 0 else rng.randf_range(0.42, 0.5)
		d.pos = p + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)) * (0.0 if k == 0 else 1.0)
		d.z = scene.surface_at(d.pos.x, d.pos.y)
		d.yaw = rng.randf() * TAU
		d.phase = rng.randf()
		d.state = ROAM
		h.members.append(d)
		animals.append(d)


func _step_bears(h: Herd, dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	h.clock += dt
	var sow: Animal = h.members[0]
	var middle := sow.pos
	h.home = middle
	var dr := Vector2(drone.x, drone.y)
	var nearest := middle.distance_to(dr) if near_ok else INF
	var heard := middle.distance_to(Vector2(shot.x, shot.y)) if shot != Vector3.INF else INF
	var cubs := h.members.size() > 1
	if heard < SHOT_HEARD and h.mode != RUN:
		_pack_off(h, middle, Vector2(shot.x, shot.y), BEAR_RUN, 250.0)
	elif nearest < BEAR_CLOSE and (h.mode == ROAM or h.mode == WATCH) and h.charged < 0.0:
		if cubs:                         # (a bluff: at it, then short of it)
			_mode(h, CHARGE)
			h.charged = h.clock
		else:
			_pack_off(h, middle, dr, BEAR_RUN * 0.5, 160.0)
	elif nearest < BEAR_WARY and h.mode == ROAM:
		_mode(h, WATCH)
		h.until = h.clock + rng.randf_range(2.5, 5.0)     # (up on its hind legs so long)
	if nearest < BEAR_WARY or heard < SHOT_HEARD:
		h.calm_at = h.clock
		h.watch_from = dr if nearest < BEAR_WARY else Vector2(shot.x, shot.y)
	match h.mode:
		ROAM:
			if h.clock >= h.until:      # (foraging: a few steps on, nose down; still a while, rooting)
				h.foraging = not h.foraging
				if h.foraging:
					h.goal = sow.pos + Vector2(sin(sow.yaw), cos(sow.yaw)).rotated(rng.randf_range(-1.0, 1.0)) \
							* rng.randf_range(8.0, 25.0)
					if not _in_forest(h.goal) and rng.randf() < 0.7:
						h.goal = sow.pos - (h.goal - sow.pos)
					h.until = h.clock + rng.randf_range(10.0, 30.0)
				else:
					h.until = h.clock + rng.randf_range(4.0, 12.0)
		WATCH:
			if h.charged >= 0.0 and h.clock - h.charged > CHARGE_FOR + 3.0:
				_pack_off(h, middle, h.watch_from, BEAR_RUN * 0.4, 160.0)    # (the stare over: she leads them off)
			elif h.clock - h.calm_at > 12.0:
				_mode(h, ROAM)
				h.charged = -1.0
		CHARGE:
			if nearest < CHARGE_STOP or h.clock - h.charged > CHARGE_FOR or nearest == INF:
				_mode(h, WATCH)
				h.until = h.clock + 1.5
		RUN:
			if middle.distance_to(h.goal) < 10.0:
				_mode(h, ROAM)
				h.charged = -1.0
				h.until = h.clock + rng.randf_range(4.0, 12.0)
	for k in h.members.size():
		var d: Animal = h.members[k]
		d.clock += dt
		var grown := k == 0
		var up_now := h.mode == WATCH and h.clock < h.until and h.charged < 0.0 and grown
		d.stand = move_toward(d.stand, 1.0 if up_now else 0.0, dt / 0.5)
		match h.mode:
			ROAM:
				d.head = move_toward(d.head, 0.1, dt)
				if grown:
					_go(d, h.goal if h.foraging else d.pos, FORAGE, dt, 1.0)
				else:                    # (the cubs at her side, a little behind)
					var side := -1.0 if k == 1 else 1.0
					var spot := sow.pos + Vector2(sin(sow.yaw), cos(sow.yaw)).rotated(side * 2.3) * 2.5
					_go(d, spot, clampf(d.pos.distance_to(spot) * 0.8, 0.0, 2.5), dt)
			WATCH:
				d.head = move_toward(d.head, 1.0, 2.0 * dt)
				var to := h.watch_from - d.pos
				_turn_to(d, atan2(to.x, to.y), 2.0 * dt)
				d.v = move_toward(d.v, 0.0, 8.0 * dt)
			CHARGE:
				if grown:
					d.head = move_toward(d.head, 0.4, 2.0 * dt)
					_go(d, h.watch_from, BEAR_RUN * 1.2, dt, 5.0)
				else:
					d.v = move_toward(d.v, 0.0, 6.0 * dt)
			RUN:
				d.head = move_toward(d.head, 0.4, 2.0 * dt)
				var aim := h.goal if grown else sow.pos - Vector2(sin(sow.yaw), cos(sow.yaw)) * 2.5 * k
				_go(d, aim, h.pace if grown else h.pace * 1.2, dt, 4.0)
		if d.stand < 0.05:
			_move(d, dt)
		else:
			d.v = 0.0


## Where the sensors look for it: a beast's chest, a bird's body.
func chest(d: Animal) -> Vector3:
	return Vector3(d.pos.x, d.pos.y, d.z + (0.06 if d.bird else 0.8 * d.size))


func _place_flock(h: Herd, at: Vector2, ahead: bool, eye := Vector3.INF) -> void:
	var p := edge_near(at, Vector2(AROUND.y * 0.6, AROUND.y) if ahead else AROUND, eye)
	if p == Vector2.INF:
		p = at + Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized() * AROUND.y
	h.home = p
	h.land = p
	for d: Animal in h.members:
		animals.erase(d)
	h.members.clear()
	h.mode = FEED
	for k in rng.randi_range(8, 20):
		var d := Animal.new()
		d.bird = true
		d.id = h.id * 100 + k
		d.herd = h.id
		d.size = rng.randf_range(0.9, 1.1)
		d.pos = p + Vector2(rng.randf_range(-5.0, 5.0), rng.randf_range(-5.0, 5.0))
		d.z = scene.surface_at(d.pos.x, d.pos.y)
		d.yaw = rng.randf() * TAU
		d.phase = rng.randf()
		d.until = rng.randf_range(0.3, 3.0)
		d.state = FEED
		h.members.append(d)
		animals.append(d)


func _place_raptor(h: Herd, at: Vector2, ahead: bool, eye := Vector3.INF) -> void:
	var a := rng.randf() * TAU
	var p := at + Vector2(sin(a), cos(a)) * (AROUND.y * 0.8 if ahead else rng.randf_range(AROUND.x, AROUND.y))
	h.home = p
	h.center = Vector3(p.x, p.y, 0.0)
	h.radius = rng.randf_range(50.0, 110.0)
	h.cruise = rng.randf_range(70.0, 140.0)
	h.turn = rng.randf() * TAU
	h.mode = SOAR
	for d: Animal in h.members:
		animals.erase(d)
	h.members.clear()
	var d := Animal.new()
	d.bird = true
	d.raptor = true
	d.id = h.id * 100
	d.herd = h.id
	d.size = rng.randf_range(0.95, 1.1)
	d.state = SOAR
	h.members.append(d)
	animals.append(d)
	_step_raptor(h, 0.0)


func _step_raptor(h: Herd, dt: float) -> void:
	h.turn = fposmod(h.turn + SOAR_PACE / h.radius * dt, TAU)
	h.center += Vector3(WIND.x, WIND.y, 0.0) * dt
	h.home = Vector2(h.center.x, h.center.y)
	var d: Animal = h.members[0]
	d.pos = h.home + Vector2(sin(h.turn), cos(h.turn)) * h.radius
	d.yaw = atan2(cos(h.turn), -sin(h.turn))
	d.z = scene.surface_at(h.center.x, h.center.y) + h.cruise + 6.0 * sin(h.turn * 2.0)
	d.v = SOAR_PACE
	d.phase = fposmod(d.phase + dt * 0.15, 1.0)     # (a few wingbeats now and then)


func _step_flock(h: Herd, dt: float, drone: Vector3, near_ok: bool, shot: Vector3) -> void:
	h.clock += dt
	if h.mode == FEED:
		var middle := Vector2.ZERO
		for d: Animal in h.members:
			middle += d.pos
		middle /= maxf(h.members.size(), 1)
		h.home = middle
		var nearest := middle.distance_to(Vector2(drone.x, drone.y)) if near_ok else INF
		var heard := middle.distance_to(Vector2(shot.x, shot.y)) if shot != Vector3.INF else INF
		if nearest < BIRD_FLUSH or heard < BIRD_HEARD:      # (flushed: up together, away)
			var from := Vector2(drone.x, drone.y) if nearest < BIRD_FLUSH else Vector2(shot.x, shot.y)
			var away := (middle - from).normalized() if middle.distance_to(from) > 0.1 else Vector2(0, 1)
			h.land = edge_near(middle + away * 350.0, Vector2(0.0, 150.0), drone)
			if h.land == Vector2.INF:
				h.land = middle + away * 350.0
			h.center = Vector3(middle.x, middle.y, scene.surface_at(middle.x, middle.y) + 0.5)
			h.yaw = atan2(away.x, away.y)
			h.cruise = rng.randf_range(20.0, 35.0)
			h.mode = FLY
			for d: Animal in h.members:
				d.state = FLY
				d.off = Vector3(d.pos.x - middle.x, d.pos.y - middle.y, 0.0) * 0.8 \
						+ Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0), rng.randf_range(-2.0, 2.0))
				d.phase = rng.randf()
			return
		for d: Animal in h.members:     # (feeding: pecking, now and then a hop)
			d.clock += dt
			if d.clock >= d.until:
				d.until = d.clock + rng.randf_range(0.4, 3.0)
				var hop := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
				if (d.pos + hop).distance_to(h.land) < 7.0:
					d.pos += hop
					d.yaw = atan2(hop.x, hop.y)
				d.z = scene.surface_at(d.pos.x, d.pos.y)
			d.head = 0.0 if fposmod(d.clock * 1.7 + d.phase, 1.0) < 0.3 else 1.0
		return
	var to := h.land - Vector2(h.center.x, h.center.y)
	var dist := to.length()
	var g := scene.surface_at(h.center.x, h.center.y)
	var want := g + h.cruise * clampf(dist / 90.0, 0.03, 1.0)
	var wobble := 0.35 * sin(h.clock * 0.7)            # (a flock wheels as it goes)
	h.yaw = fposmod(h.yaw + clampf(wrapf(atan2(to.x, to.y) + wobble * clampf(dist / 150.0, 0.0, 1.0) - h.yaw, -PI, PI),
			-0.9 * dt, 0.9 * dt), TAU)
	var pace := minf(FLY_PACE, 2.0 + dist * 0.25)
	var ahead := Vector2(sin(h.yaw), cos(h.yaw))
	h.center += Vector3(ahead.x, ahead.y, 0.0) * pace * dt
	h.center.z = maxf(move_toward(h.center.z, want, 5.0 * dt), g + 0.3)
	h.home = Vector2(h.center.x, h.center.y)
	var r := Vector2(ahead.y, -ahead.x)
	var landing := dist < 4.0
	for d: Animal in h.members:
		d.clock += dt
		var o := d.off
		var sway := Vector3(sin(h.clock * 1.3 + d.phase * TAU), cos(h.clock * 1.1 + d.phase * 5.0), sin(h.clock * 0.9 + d.phase * 3.0))
		var at := Vector2(h.center.x, h.center.y) + r * (o.x + sway.x) + ahead * (o.y + sway.y)
		d.pos = at
		d.yaw = h.yaw
		d.v = pace
		d.z = maxf(h.center.z + o.z * 0.6 + sway.z * 0.8, scene.surface_at(at.x, at.y) + 0.1)
		d.phase = fposmod(d.phase + dt * 9.0, 1.0)
		if landing:
			d.state = FEED
			d.v = 0.0
			d.z = scene.surface_at(d.pos.x, d.pos.y)
			d.until = d.clock + rng.randf_range(0.5, 3.0)
	if landing:
		h.mode = FEED
		h.land = Vector2(h.center.x, h.center.y)


## A bird's figure: small ones on the ground a body, a head pecking, on the wing two beating wings; a raptor
## gliding, its wings broad and long, a little raised, its fingered tips, a fanned tail.
func _bird_figure(d: Animal) -> Dictionary:
	var s := d.size
	var f2 := Vector2(sin(d.yaw), cos(d.yaw))
	var f := Vector3(f2.x, f2.y, 0.0)
	var r := Vector3(f2.y, -f2.x, 0.0)
	var up := Vector3(0, 0, 1)
	var body := Vector3(d.pos.x, d.pos.y, d.z)
	var lines := PackedVector3Array()
	if d.state == FEED:
		var mid := body + up * 0.07 * s
		var head := mid + f * 0.07 * s + up * (0.05 if d.head > 0.5 else -0.05) * s
		lines.append_array([mid - f * 0.09 * s + up * 0.02 * s, mid, mid, head, mid, body])
		return {"lines": lines, "head": head, "top": head.z + 0.03}
	if d.raptor:
		var span := 0.62 * s
		var flap := sin(TAU * d.phase * 6.0) * 0.4 if fposmod(d.phase, 1.0) < 0.08 else 0.0
		lines.append_array([body - f * 0.3 * s, body + f * 0.25 * s])
		for side in [-1.0, 1.0]:
			var elbow: Vector3 = body + r * side * span * 0.45 + up * (0.08 + flap * 0.2) * s + f * 0.06 * s
			var tip: Vector3 = body + r * side * span + up * (0.16 + flap * 0.5) * s - f * 0.02 * s
			lines.append_array([body + f * 0.05 * s, elbow, elbow, tip, tip, elbow - f * 0.16 * s, elbow - f * 0.16 * s, body - f * 0.08 * s])
			lines.append_array([tip, tip + r * side * 0.07 * s - f * 0.05 * s])     # (its fingers)
			lines.append_array([body - f * 0.3 * s, body - f * 0.42 * s + r * side * 0.07 * s])
		return {"lines": lines, "head": body + f * 0.25 * s, "top": body.z + 0.25 * s}
	var flap := sin(TAU * d.phase)
	var span := 0.2 * s
	lines.append_array([body - f * 0.09 * s, body + f * 0.08 * s])
	for side in [-1.0, 1.0]:
		var elbow: Vector3 = body + r * side * span * 0.5 + up * flap * 0.06 * s
		var tip: Vector3 = body + r * side * span * cos(flap * 0.6) + up * flap * 0.14 * s
		lines.append_array([body, elbow, elbow, tip])
	return {"lines": lines, "head": body + f * 0.08 * s, "top": body.z + 0.15 * s}

