extends RefCounted
## People on the tracks and paths near the airstrip (a probe; Adrian, 10 Dec: "the sensor would pick the people out
## and draw them on the screen as red stick figures"). Each walks the LiDAR's roads (lidar_road_*, as lidar.gd reads
## them: WALKED, the tracks, the paths and the village's lanes, never the main roads or the railway): at a junction
## it picks a way (straight on, mostly), at a dead end (or too far from where it began) it stops, turns round and
## goes back; now and then it stops a while and looks round. Its walk made as a body walks: its steps' length by its
## height and pace, each foot set down on the ground at 2 m and kept there while the body passes over it (it does not
## slide; its heel lifts, its toe stays), then lifted and swung to where it will next be set down; the hips over the
## feet as high as the legs reach (so they fall a little as the feet part and rise as one passes under them), swaying
## over the foot that bears them, turning with the legs; the knees bent forward to meet the feet; the arms swinging
## against the legs; stopping, the back foot brought beside the front one; turning where it stands, a foot at a time.
## The drone heard (in the air, within HEAR m): it stops, turns to it and watches, its head back as it is high; some
## wave, some point at it; gone, they walk on. What the sensors make of them (sense): a return from far, the shape
## known as a person once seen a while nearer, the figure drawn near; none behind a hill, broken under the trees.
## Places: the scene's (x east, y north, z up); a heading in radians from the north, clockwise.

const SceneData := preload("res://scripts/scene_data.gd")

const WALKED := [3, 4, 5, 6]        # the roads' kinds walked (lidar.json's roads.kinds): unclassified, residential,
                                    # track, path (paved or not)
const START_ON := [5, 6]            # where they start: a track or a path
const COUNT := 6
const NEAR := 750.0                 # m from the strip's middle: where they start
const KEEP := 1200.0                # m from where one began: past this it turns back
const HEAR := 70.0                  # m: the drone heard (in the air)
const GONE := 110.0                 # m: and no longer
const SEEN_FAR := 600.0             # m: a return seen
const KNOWN_FAR := 350.0            # m: the shape known as a person, once seen KNOWN_AFTER s within this
const KNOWN_AFTER := 1.0
const FIGURE_FAR := 180.0           # m: the figure drawn
const TOL := 0.05                   # m: a road through a point
const AHEAD := 25.0                 # m of its way planned ahead
const BEHIND := 6.0                 # m of it kept behind
const SMOOTH := 0.45                # m between the five points of its way the hips follow (the corners cut)
const ACCEL := 1.2                  # m/s²: starting
const DUTY := 0.62                  # of a stride a foot bears the body (walking)
const LAND := 0.37                  # of the hips' way while it bears them: how far ahead of them a foot is set down
const ROLL := 1.0                   # rad: how far a foot rolls onto its toe before it leaves the ground (its heel up)
const TOES_UP := 0.2                # rad: set down on its heel, its toes up
const STEP := 1.0 / 60.0            # s: the walk's step

enum { WALK, STOPPING, CLOSING, STAND, TURN }


class Walker:
	var id := 0
	var h := 1.75                   # m tall
	var pace := 1.35                # m/s: its walk
	var side := 0.0                 # m right of the way's middle
	var stride := 1.47              # m: two steps
	var way_rng := RandomNumberGenerator.new()  # the ways it picks (a pair: the same)
	var mood := RandomNumberGenerator.new()     # its pauses, its gestures
	var waver := false
	var pointer := false
	var home := Vector2.ZERO
	# its way: points behind and ahead, their running lengths; where it is along it
	var way := PackedVector2Array()
	var run := PackedFloat32Array()
	var s := 0.0
	var end_dir := Vector2.ZERO     # the way's last piece's direction (planned on from its last point)
	var dead := false               # the way ends at its last point (a dead end, or too far)
	var kind := 5                   # the road it last took
	# the body
	var pos := Vector2.ZERO         # the hips, over the ground
	var off := Vector2.ZERO         # (stood off its way: brought back to it as it walks on)
	var z := 0.0                    # the hips' height
	var yaw := 0.0                  # where it faces
	var v := 0.0
	var phase := 0.0                # of its stride: the left foot set down at 0, the right at 0.5
	var amount := 0.0               # how much it walks (0 standing, 1 at its pace): the arms' swing, the hips' sway
	var state := 0
	var until := 0.0                # (standing) until when
	var pause_at := 0.0             # (walking) the distance walked it next pauses at
	var walked := 0.0
	var turn_to := 0.0
	var deeds: Array = []           # what it does next: ["stand", s], ["turn", by], ["way"], ["back"]
	var clock := 0.0
	var close_t := 0.0              # (closing) when it began, from where, to where, for how long
	var close_from := Vector2.ZERO
	var close_to := Vector2.ZERO
	var close_for := 0.5
	var close_s := 0.0
	var last_step := 0.0
	# the feet (0 left, 1 right): where each stands (under its ankle), which way, lifted (from, to), its pitch
	var foot := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var foot_yaw := PackedFloat32Array([0.0, 0.0])
	var lifted := [false, false]
	var from := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var to := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var to_yaw := PackedFloat32Array([0.0, 0.0])
	var from_yaw := PackedFloat32Array([0.0, 0.0])
	var start := PackedFloat32Array([DUTY, DUTY])   # (lifted with the stride) the phase it was lifted at
	var by_time := [false, false]   # (lifted by the clock: stopping, turning) when, for how long
	var lift_t := PackedFloat32Array([0.0, 0.0])
	var lift_for := PackedFloat32Array([0.3, 0.3])
	var pitch := PackedFloat32Array([0.0, 0.0])     # rad: heel up (rolled onto the toe), or below 0: toes up
	var pitch_from := PackedFloat32Array([0.0, 0.0])
	var air := PackedFloat32Array([0.0, 0.0])   # how high a lifted foot is
	# the drone
	var looks := false
	var away_for := 0.0
	var watched := 0.0
	var deaf_until := 0.0
	var drone := Vector3.ZERO
	var wave := 0.0
	var point := 0.0
	var look_up := 0.0
	# what the sensors make of it
	var dist := INF
	var in_sight := false
	var covered := false
	var seen := 0.0
	var sense_in := 0.0


var walkers: Array[Walker] = []
var scene: SceneData
var _r := {}
var _cells: PackedByteArray
var _parts: PackedByteArray
var _left := 0.0


## People set walking near the strip, on the roads the LiDAR holds (roads: lidar.gd's roads(): lidar.json's roads,
## its squares' bytes, its pieces'). False when there are none to walk.
func start(a_scene: SceneData, roads: Array) -> bool:
	walkers.clear()
	scene = a_scene
	if roads.size() < 3 or scene.strip.is_empty():
		return false
	_r = roads[0]
	_cells = roads[1]
	_parts = roads[2]
	var middle := Vector2(scene.strip.x, scene.strip.y)
	var spots := _spots(middle, NEAR)   # [point, a, b] on the tracks and paths, every 15 m
	if spots.is_empty():
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210
	var nearest: Array = spots[0]
	for sp: Array in spots:
		if (sp[0] as Vector2).distance_to(middle) < (nearest[0] as Vector2).distance_to(middle):
			nearest = sp
	var pair_seed := rng.randi()
	var pair_dir := rng.randf() < 0.5
	for k in 2:                         # two walking together, side by side (the same pace, the same ways)
		_add(nearest, pair_dir, 1.62 + 0.2 * k, 1.25, -0.35 + 0.7 * k, pair_seed, rng.randi())
	walkers[1].waver = not walkers[0].waver     # (of the two, one waves at the drone, the other points at it)
	walkers[1].pointer = not walkers[1].waver
	walkers[0].pointer = not walkers[0].waver
	var tries := 0
	while walkers.size() < COUNT and tries < 500:
		tries += 1
		var sp: Array = spots[rng.randi() % spots.size()]
		var p: Vector2 = sp[0]
		if p.distance_to(middle) < 150.0:
			continue
		var apart := true
		for w in walkers:
			apart = apart and w.home.distance_to(p) > 150.0
		if apart:
			_add(sp, rng.randf() < 0.5, rng.randf_range(1.58, 1.9), rng.randf_range(1.2, 1.5),
					rng.randf_range(-0.4, 0.4), rng.randi(), rng.randi())
	return not walkers.is_empty()


func _add(sp: Array, toward_b: bool, h: float, pace: float, side: float, way_seed: int, mood_seed: int) -> void:
	var w := Walker.new()
	w.id = walkers.size()
	w.h = h
	w.pace = pace
	w.side = side
	w.stride = 2.0 * 0.42 * h * pow(pace / 1.35, 0.55)
	w.way_rng.seed = way_seed
	w.mood.seed = mood_seed
	w.waver = w.mood.randf() < 0.5
	w.pointer = not w.waver and w.mood.randf() < 0.6
	var p: Vector2 = sp[0]
	var end: Vector2 = sp[2] if toward_b else sp[1]
	w.home = p
	w.way = PackedVector2Array([p, end])
	w.run = PackedFloat32Array([0.0, p.distance_to(end)])
	w.end_dir = (end - p).normalized()
	_plan(w)
	w.s = 0.0
	w.pos = _q(w, 0.0)
	var hd := _heading(w, 0.0)
	w.yaw = atan2(hd.x, hd.y)
	w.z = scene.surface_at(w.pos.x, w.pos.y) + _hip_h(w)
	for f in 2:
		var at := _stand_foot(w, f, w.yaw)
		w.foot[f] = Vector3(at.x, at.y, scene.surface_at(at.x, at.y))
		w.foot_yaw[f] = w.yaw
	w.pause_at = w.mood.randf_range(40.0, 160.0)
	walkers.append(w)
	_resume(w)


## Points on the tracks and paths within reach of a place, every 15 m: [the point, its piece's ends a, b].
func _spots(at: Vector2, reach: float) -> Array:
	var out := []
	var cell: float = _r.cell
	var seen := {}
	var j0 := maxi(0, floori((at.x - reach - _r.x0) / cell))
	var j1 := mini(int(_r.nx) - 1, floori((at.x + reach - _r.x0) / cell))
	var i0 := maxi(0, floori((_r.y1 - at.y - reach) / cell))
	var i1 := mini(int(_r.ny) - 1, floori((_r.y1 - at.y + reach) / cell))
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			for piece in _pieces(i, j):
				var code: int = piece[0]
				if not (code & 7) in START_ON:
					continue
				var a: Vector2 = piece[1]
				var b: Vector2 = piece[2]
				var key := Vector4(snappedf(a.x, 0.1), snappedf(a.y, 0.1), snappedf(b.x, 0.1), snappedf(b.y, 0.1))
				if seen.has(key):
					continue
				seen[key] = true
				var n := floori(a.distance_to(b) / 15.0)
				for k in range(1, n + 1):
					var p := a.lerp(b, (k - 0.5) / n)
					if p.distance_to(at) < reach:
						out.append([p, a, b])
	return out


func _pieces(i: int, j: int) -> Array:  # a square's pieces of road: [code, a, b] (the scene's places)
	var out := []
	if i < 0 or j < 0 or i >= int(_r.ny) or j >= int(_r.nx):
		return out
	var cell: float = _r.cell
	var o := (i * int(_r.nx) + j) * 4
	var first := _cells[o] + _cells[o + 1] * 256 + _cells[o + 2] * 65536
	var sw := Vector2(_r.x0 + j * cell - 64.0, _r.y1 - (i + 1) * cell - 64.0)
	for k in _cells[o + 3]:
		var b := (first + k) * 16
		var ex := _parts.decode_float(b)
		var ey := _parts.decode_float(b + 4)
		var code := floori(ex / 256.0)
		out.append([code, Vector2(ex - 256.0 * code, ey - 256.0 * floorf(ey / 256.0)) + sw,
				Vector2(_parts.decode_float(b + 8), _parts.decode_float(b + 12)) + sw])
	return out


## The ways on from a point of the roads walked: [direction, the far end, its length, its kind], one a direction (the
## pieces of a road cut to its squares overlap: the farthest kept).
func _ways(p: Vector2) -> Array:
	var cell: float = _r.cell
	var out := []
	for piece in _pieces(floori((_r.y1 - p.y) / cell), floori((p.x - _r.x0) / cell)):
		var code: int = piece[0]
		if not (code & 7) in WALKED:
			continue
		var a: Vector2 = piece[1]
		var b: Vector2 = piece[2]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) > TOL:
			continue
		for end: Vector2 in [a, b]:
			var length := end.distance_to(p)
			if length < 0.5:
				continue
			var dir := (end - p) / length
			var same := false
			for o: Array in out:
				if (o[0] as Vector2).dot(dir) > 0.9995:
					same = true
					if length > o[2]:
						o[1] = end
						o[2] = length
			if not same:
				out.append([dir, end, length, code & 7])
	return out


func _plan(w: Walker) -> void:          # its way planned AHEAD m on, the part BEHIND m back let go
	while not w.dead and w.run[w.run.size() - 1] - w.s < AHEAD:
		var at := w.way[w.way.size() - 1]
		var options := []
		if at.distance_to(w.home) < KEEP:
			for c: Array in _ways(at):
				if (c[0] as Vector2).dot(w.end_dir) > -0.95:
					options.append(c)
		if options.is_empty():
			w.dead = true
			break
		var total := 0.0
		var weights := PackedFloat32Array()
		for c: Array in options:
			var wt := 0.15 + pow(1.0 + (c[0] as Vector2).dot(w.end_dir), 2.0)
			if c[3] == w.kind:
				wt *= 1.5
			weights.append(wt)
			total += wt
		var pick := w.way_rng.randf() * total
		var chosen: Array = options[options.size() - 1]
		for k in options.size():
			pick -= weights[k]
			if pick <= 0.0:
				chosen = options[k]
				break
		w.way.append(chosen[1])
		w.run.append(w.run[w.run.size() - 1] + float(chosen[2]))
		w.end_dir = chosen[0]
		w.kind = chosen[3]
	while w.way.size() > 2 and w.s - w.run[1] > BEHIND:
		var cut := w.run[1]
		w.way.remove_at(0)
		w.run.remove_at(0)
		for k in w.run.size():
			w.run[k] -= cut
		w.s -= cut


func _at(w: Walker, s: float) -> Vector2:   # a point of its way (beyond its ends: on along their lines)
	var n := w.way.size()
	if s <= w.run[1] or n == 2:
		return w.way[0] + (w.way[1] - w.way[0]).normalized() * s
	if s >= w.run[n - 1]:
		return w.way[n - 1] + (w.way[n - 1] - w.way[n - 2]).normalized() * (s - w.run[n - 1])
	var k := 1
	while w.run[k + 1] < s:
		k += 1
	return w.way[k].lerp(w.way[k + 1], (s - w.run[k]) / maxf(w.run[k + 1] - w.run[k], 0.001))


func _mid(w: Walker, s: float) -> Vector2:  # its way smoothed (the corners cut)
	var p := Vector2.ZERO
	for k in range(-2, 3):
		p += _at(w, s + k * SMOOTH)
	return p / 5.0


func _heading(w: Walker, s: float) -> Vector2:
	var d := _mid(w, s + 0.3) - _mid(w, s - 0.3)
	return d.normalized() if d.length_squared() > 1e-8 else Vector2(sin(w.yaw), cos(w.yaw))


func _q(w: Walker, s: float) -> Vector2:    # where its hips go: the smoothed way, its side of it
	var hd := _heading(w, s)
	return _mid(w, s) + Vector2(hd.y, -hd.x) * w.side


static func ahead_of(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


static func right_of(yaw: float) -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


# its body's measures (by its height: Drillis and Contini's shares)
func _hip_h(w: Walker) -> float: return 0.53 * w.h
func _thigh(w: Walker) -> float: return 0.245 * w.h
func _shin(w: Walker) -> float: return 0.246 * w.h
func _ankle_h(w: Walker) -> float: return 0.039 * w.h
func _hip_w(w: Walker) -> float: return 0.05 * w.h
func _walk_w(w: Walker) -> float: return 0.035 * w.h    # a foot's way off the middle, walking
func _stand_w(w: Walker) -> float: return 0.06 * w.h    # and standing
func _toe(w: Walker) -> float: return 0.11 * w.h


func _stand_foot(w: Walker, f: int, yaw: float) -> Vector2:
	return w.pos + right_of(yaw) * (_stand_w(w) * (1.0 if f == 1 else -1.0))


## Time on, dt s: the people walk, stop, turn, watch the drone (where it is; flying: in the air).
func step(dt: float, drone: Vector3, flying: bool) -> void:
	_left = minf(_left + dt, 2.0)
	while _left >= STEP:
		_left -= STEP
		for w in walkers:
			_step(w, STEP, drone, flying)


func _step(w: Walker, dt: float, drone: Vector3, flying: bool) -> void:
	w.clock += dt
	w.drone = drone
	var near := Vector3(w.pos.x, w.pos.y, w.z).distance_to(drone)
	if not w.looks and flying and near < HEAR and w.clock > w.deaf_until:
		w.looks = true                  # heard: it stops (or stands) and watches
		w.watched = 0.0
		w.away_for = 0.0
		w.deeds.clear()
		if w.state == WALK:
			w.state = STOPPING
	elif w.looks:
		w.watched += dt
		w.away_for = w.away_for + dt if not flying or near > GONE else 0.0
		if w.away_for > 3.0 or w.watched > 40.0:
			w.looks = false             # gone (or watched long enough): on its way, after a moment
			w.deaf_until = w.clock + (60.0 if w.away_for <= 3.0 else 5.0)
			w.deeds = [["stand", w.mood.randf_range(0.8, 1.6)]]
	var looking := w.looks and w.watched > 1.2 and w.state == STAND
	var cycle := fmod(w.watched - 1.2, 9.0)
	w.wave = move_toward(w.wave, 1.0 if looking and w.waver and cycle < 4.0 else 0.0, dt * 2.5)
	w.point = move_toward(w.point, 1.0 if looking and w.pointer and cycle < 3.0 else 0.0, dt * 2.0)
	var head := Vector3(w.pos.x, w.pos.y, w.z + 0.4 * w.h)
	var rise := 0.0
	if w.looks:
		var d := drone - head
		rise = clampf(atan2(d.z, Vector2(d.x, d.y).length()), 0.0, 1.1)
	w.look_up = move_toward(w.look_up, rise, dt * 1.5)
	match w.state:
		WALK, STOPPING:
			_walk(w, dt)
		CLOSING:
			_close(w, dt)
		STAND:
			_stand(w, dt)
		TURN:
			_turn(w, dt)
	w.amount = move_toward(w.amount, clampf(w.v / w.pace, 0.0, 1.0) if w.state in [WALK, STOPPING] else 0.0, dt * 3.0)
	_settle_hips(w, dt)


func _walk(w: Walker, dt: float) -> void:
	w.v = move_toward(w.v, w.pace, ACCEL * dt)
	w.s += w.v * dt
	_plan(w)
	w.off *= exp(-w.v * dt / 3.0)
	var q := _q(w, w.s) + w.off
	var moved := q.distance_to(w.pos)
	w.pos = q
	w.walked += moved
	var hd := _heading(w, w.s)
	w.yaw = lerp_angle(w.yaw, atan2(hd.x, hd.y), 1.0 - exp(-dt / 0.15))
	var old := w.phase
	w.phase += moved / w.stride
	for f in 2:
		var o := old - 0.5 * f
		var n := w.phase - 0.5 * f
		if w.lifted[f] and not w.by_time[f] and floorf(o) != floorf(n):
			_set_down(w, f)
			if w.state == STOPPING:     # (stopping: the other foot brought beside this one)
				_begin_close(w, f)
				return
		elif not w.lifted[f] and floorf(o - DUTY) != floorf(n - DUTY):
			_lift_with_stride(w, f, DUTY)
	for f in 2:
		_place_foot(w, f)
	if w.state == WALK:
		if w.dead and w.run[w.run.size() - 1] - w.s < 1.0:
			w.state = STOPPING          # the way ends: stop, a moment, back
			w.deeds = [["stand", w.mood.randf_range(1.0, 2.0)], ["back"]]
		elif w.walked > w.pause_at:
			w.state = STOPPING          # a pause: it stands, perhaps looks round
			w.deeds = [["stand", w.mood.randf_range(1.5, 4.0)]]
			if w.mood.randf() < 0.6:
				var by := w.mood.randf_range(0.7, 1.6) * (1.0 if w.mood.randf() < 0.5 else -1.0)
				w.deeds += [["turn", by], ["stand", w.mood.randf_range(1.5, 4.0)], ["way"]]


func _lift_with_stride(w: Walker, f: int, at_phase: float) -> void:
	w.lifted[f] = true
	w.by_time[f] = false
	w.start[f] = at_phase
	w.from[f] = w.foot[f]
	w.from_yaw[f] = w.foot_yaw[f]
	w.pitch_from[f] = w.pitch[f]
	var left := (1.0 - fposmod(w.phase - 0.5 * f, 1.0)) * w.stride   # (how far the hips go until it is set down)
	var s := w.s + left + LAND * DUTY * w.stride
	var hd := _heading(w, s)
	var p := _q(w, s) + w.off * exp(-left / 3.0) + Vector2(hd.y, -hd.x) * (_walk_w(w) * (1.0 if f == 1 else -1.0))
	w.to[f] = Vector3(p.x, p.y, scene.surface_at(p.x, p.y))
	w.to_yaw[f] = atan2(hd.x, hd.y)


func _lift_by_time(w: Walker, f: int, to: Vector2, yaw: float, time: float) -> void:
	w.lifted[f] = true
	w.by_time[f] = true
	w.lift_t[f] = w.clock
	w.lift_for[f] = time
	w.from[f] = w.foot[f]
	w.from_yaw[f] = w.foot_yaw[f]
	w.pitch_from[f] = w.pitch[f]
	w.to[f] = Vector3(to.x, to.y, scene.surface_at(to.x, to.y))
	w.to_yaw[f] = yaw
	w.last_step = w.clock


func _set_down(w: Walker, f: int) -> void:
	w.lifted[f] = false
	w.foot[f] = w.to[f]
	w.foot_yaw[f] = w.to_yaw[f]
	w.pitch[f] = 0.0 if w.by_time[f] else -TOES_UP
	w.by_time[f] = false
	w.air[f] = 0.0


func _place_foot(w: Walker, f: int) -> void:   # a foot as the stride (or the clock) has it: down (its toes coming
	if not w.lifted[f]:                         # down, then its heel rising, the toe kept where it is), or lifted
		var ph := fposmod(w.phase - 0.5 * f, 1.0)
		if w.state in [WALK, STOPPING] and ph < DUTY:
			w.pitch[f] = minf(w.pitch[f] + STEP * 4.0, 0.0) if ph < 0.3 else ROLL * pow(smoothstep(0.3, DUTY, ph), 2.0)
		else:
			w.pitch[f] = move_toward(w.pitch[f], 0.0, STEP * 3.0)
		return
	var u := 0.0
	if w.by_time[f]:
		u = clampf((w.clock - w.lift_t[f]) / w.lift_for[f], 0.0, 1.0)
	else:
		var ph := fposmod(w.phase - 0.5 * f, 1.0)
		if ph < w.start[f]:
			ph = 1.0
		u = clampf((ph - w.start[f]) / maxf(1.0 - w.start[f], 0.01), 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var p := w.from[f].lerp(w.to[f], e)
	w.foot[f] = p
	w.foot_yaw[f] = lerp_angle(w.from_yaw[f], w.to_yaw[f], e)
	var clear := (0.07 if not w.by_time[f] else 0.04) * w.h / 1.75
	w.pitch[f] = w.pitch_from[f] * pow(1.0 - u, 1.5) - (0.0 if w.by_time[f] else TOES_UP * smoothstep(0.6, 1.0, u))
	w.air[f] = clear * sin(PI * pow(u, 0.7))
	if w.by_time[f] and u >= 1.0:
		_set_down(w, f)


func _begin_close(w: Walker, f: int) -> void:
	var g := 1 - f
	var r := right_of(w.yaw)
	var sign := 1.0 if g == 1 else -1.0
	var front := Vector2(w.foot[f].x, w.foot[f].y)
	var other := front + r * (sign * 2.0 * _stand_w(w)) - r * (sign * (_stand_w(w) - _walk_w(w)))
	_lift_by_time(w, g, other, w.yaw, 0.45)
	w.state = CLOSING
	w.close_t = w.clock
	w.close_from = w.pos
	w.close_to = (front + other) / 2.0
	var d := w.close_from.distance_to(w.close_to)
	w.close_for = clampf(3.0 * d / maxf(w.v, 0.3), 0.3, 1.0)
	w.close_s = w.s


func _close(w: Walker, _dt: float) -> void:
	var t := clampf((w.clock - w.close_t) / w.close_for, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 3.0)
	var before := w.pos
	w.pos = w.close_from.lerp(w.close_to, k)
	w.s += w.pos.distance_to(before)
	w.v = 3.0 * w.close_from.distance_to(w.close_to) / w.close_for * (1.0 - t) * (1.0 - t)
	for f in 2:
		_place_foot(w, f)
	if t >= 1.0 and not w.lifted[0] and not w.lifted[1]:
		w.v = 0.0
		_next(w)


func _stand(w: Walker, _dt: float) -> void:
	for f in 2:
		_place_foot(w, f)
	if w.looks:                         # watching: kept turned to the drone
		var d := w.drone - Vector3(w.pos.x, w.pos.y, w.z)
		var to := atan2(d.x, d.y)
		if Vector2(d.x, d.y).length() > 3.0 and absf(angle_difference(w.yaw, to)) > 0.6:
			_begin_turn(w, to)
		return
	if w.clock >= w.until:
		_next(w)


func _begin_turn(w: Walker, to: float) -> void:
	w.state = TURN
	w.turn_to = to


func _turn(w: Walker, dt: float) -> void:   # turned where it stands, a foot at a time
	var left := angle_difference(w.yaw, w.turn_to)
	w.yaw += clampf(left, -2.4 * dt, 2.4 * dt)
	var ahead := w.yaw + clampf(angle_difference(w.yaw, w.turn_to), -0.6, 0.6)
	var worst := -1
	var most := 0.0
	for f in 2:
		_place_foot(w, f)
		var want := _stand_foot(w, f, ahead)
		var miss := maxf(want.distance_to(Vector2(w.foot[f].x, w.foot[f].y)) / 0.1,
				absf(angle_difference(w.foot_yaw[f], ahead)) / 0.45)
		if miss > most:
			most = miss
			worst = f
	var settled := absf(left) < 0.01
	if not w.lifted[0] and not w.lifted[1] and w.clock - w.last_step > 0.08 and (most > 1.0 or settled and most > 0.3):
		_lift_by_time(w, worst, _stand_foot(w, worst, ahead), ahead, 0.3)
	elif settled and not w.lifted[0] and not w.lifted[1]:
		_next(w)


func _next(w: Walker) -> void:          # what it does once a deed is done
	if w.looks:
		w.state = STAND
		return
	if w.deeds.is_empty():
		_resume(w)
		return
	var d: Array = w.deeds.pop_front()
	match d[0]:
		"stand":
			w.state = STAND
			w.until = w.clock + float(d[1])
		"turn":
			_begin_turn(w, w.yaw + float(d[1]))
		"way":
			var hd := _heading(w, w.s)
			_begin_turn(w, atan2(hd.x, hd.y))
		"back":
			_reverse(w)
			var hd := _heading(w, w.s)
			_begin_turn(w, atan2(hd.x, hd.y))


func _reverse(w: Walker) -> void:       # its way back: the way it came, planned on from there
	var back := PackedVector2Array([_at(w, w.s)])
	for k in range(w.way.size() - 1, -1, -1):
		if w.run[k] < w.s - 0.01:
			back.append(w.way[k])
	if back.size() < 2:
		back.append(back[0] - ahead_of(w.yaw))
	w.way = back
	w.run = PackedFloat32Array([0.0])
	for k in range(1, back.size()):
		w.run.append(w.run[k - 1] + back[k].distance_to(back[k - 1]))
	w.end_dir = (back[back.size() - 1] - back[back.size() - 2]).normalized()
	w.dead = false
	w.s = 0.0
	if w.home.distance_to(w.pos) > KEEP * 0.8:
		w.home = w.pos.lerp(w.home, 0.5)   # (back towards where it began)
	_plan(w)


func _resume(w: Walker) -> void:        # walking on: turned to its way first, if it is not
	var hd := _heading(w, w.s)
	var to := atan2(hd.x, hd.y)
	if absf(angle_difference(w.yaw, to)) > 0.5:
		_begin_turn(w, to)
		w.deeds = []
		return
	w.state = WALK
	w.v = 0.0
	w.off = w.pos - _q(w, w.s)
	w.pause_at = w.walked + w.mood.randf_range(60.0, 200.0)
	var f_ahead := ahead_of(w.yaw)
	var first := 0 if Vector2(w.foot[0].x, w.foot[0].y).dot(f_ahead) <= Vector2(w.foot[1].x, w.foot[1].y).dot(f_ahead) else 1
	w.phase = 0.81 if first == 0 else 0.31  # (the foot behind lifted first; the other bearing the body)
	_lift_with_stride(w, first, fposmod(w.phase - 0.5 * first, 1.0))


func _hips(w: Walker) -> PackedVector3Array:   # its hips' joints (left, right) and their middle
	var f := ahead_of(w.yaw)
	var r := right_of(w.yaw)
	var a := w.amount
	var sway := -a * 0.022 * w.h / 1.75 * cos(TAU * (w.phase - 0.31))
	sway += (1.0 - a) * 0.008 * sin(w.clock * 1.3 + w.id)
	var turn := a * 0.07 * cos(TAU * w.phase)
	var mid := Vector3(w.pos.x, w.pos.y, w.z) + Vector3(r.x, r.y, 0.0) * sway
	var hw := _hip_w(w)
	var lft := -r * hw * cos(turn) + f * hw * sin(turn)
	return PackedVector3Array([mid + Vector3(lft.x, lft.y, 0.0), mid - Vector3(lft.x, lft.y, 0.0), mid])


func _ankle(w: Walker, f: int) -> Vector3:   # (rolled onto its toe: the ankle forward and up, round the toe)
	var base := w.foot[f] + Vector3(0.0, 0.0, w.air[f])
	var p := w.pitch[f]
	if p <= 0.0:
		return base + Vector3(0.0, 0.0, _ankle_h(w))
	var d := ahead_of(w.foot_yaw[f])
	var on := _toe(w) * (1.0 - cos(p))
	return base + Vector3(d.x * on, d.y * on, _toe(w) * sin(p) + _ankle_h(w) * cos(p))


func _toe_at(w: Walker, f: int) -> Vector3:   # (toes up: round the heel)
	var d := ahead_of(w.foot_yaw[f])
	var t := _toe(w)
	var p := minf(w.pitch[f], 0.0)
	return w.foot[f] + Vector3(d.x * t * cos(p), d.y * t * cos(p), 0.01 + w.air[f] - t * sin(p))


func _settle_hips(w: Walker, dt: float) -> void:   # the hips as high as the legs that bear them reach
	var want := scene.surface_at(w.pos.x, w.pos.y) + _hip_h(w) * lerpf(0.985, 0.96, w.amount)
	want += (1.0 - w.amount) * 0.003 * sin(w.clock * TAU * 0.25)    # (breathing)
	w.z = lerpf(w.z, want, 1.0 - exp(-dt / 0.08))
	var hips := _hips(w)
	var reach := (_thigh(w) + _shin(w)) * 0.99
	for f in 2:
		if w.lifted[f]:
			continue
		var a := _ankle(w, f)
		var flat := Vector2(hips[f].x - a.x, hips[f].y - a.y).length()
		w.z = minf(w.z, a.z + sqrt(maxf(reach * reach - flat * flat, 0.0)))


## Its figure as the sensors draw it: "lines" (pairs of points, the scene's), "head" (its middle) and "head_r", and its
## joints by name (the trials').
func figure(w: Walker) -> Dictionary:
	var f2 := ahead_of(w.yaw)
	var r2 := right_of(w.yaw)
	var f := Vector3(f2.x, f2.y, 0.0)
	var r := Vector3(r2.x, r2.y, 0.0)
	var up := Vector3(0, 0, 1)
	var hips := _hips(w)
	var lean := w.amount * 0.06 - w.look_up * 0.08
	var spine := (up * cos(lean) + f * sin(lean)).normalized()
	var turn := -0.7 * w.amount * 0.07 * cos(TAU * w.phase)
	var neck := hips[2] + spine * (0.31 * w.h) + up * (1.0 - w.amount) * 0.002 * sin(w.clock * TAU * 0.25)
	var chest := hips[2] + spine * (0.288 * w.h)
	var sw := 0.13 * w.h
	var sl := -r * sw * cos(turn) + f * sw * sin(turn)
	var shoulders: Array[Vector3] = [chest + sl, chest - sl]
	var tilt := w.look_up * 0.45
	var head := neck + (up * cos(tilt) - f * sin(tilt)) * (0.095 * w.h)
	var lines := PackedVector3Array()
	lines.append_array([hips[2], neck, shoulders[0], shoulders[1], hips[0], hips[1], neck, neck.lerp(head, 0.35)])
	var joints := {"hips": hips[2], "neck": neck, "head": head}
	var upper := 0.186 * w.h
	var fore := 0.19 * w.h
	var at_drone := (w.drone - shoulders[1]).normalized()
	for k in 2:                         # the arms: swung against the legs; or waving, or pointing (the right one)
		var sign := 1.0 if k == 1 else -1.0
		var swing := w.amount * 0.3 * cos(TAU * w.phase) * sign + 0.03
		var bend := 0.12 + w.amount * 0.25 * maxf(swing, 0.0) / 0.3
		var out := r * sign * 0.12
		var d1 := (-up * cos(swing) + f * sin(swing) + out).normalized()
		var d2 := (-up * cos(swing + bend) + f * sin(swing + bend) + out * 0.5).normalized()
		if k == 1 and w.wave > 0.0:
			var wv := 0.25 * sin(w.clock * TAU * 2.0) + 0.1
			d1 = d1.lerp((up * 0.87 + r * 0.5).normalized(), w.wave).normalized()
			d2 = d2.lerp((up * cos(wv) + r * sin(wv)).normalized(), w.wave).normalized()
		if k == 1 and w.point > 0.0:
			d1 = d1.lerp(at_drone, w.point).normalized()
			d2 = d2.lerp(at_drone, w.point).normalized()
		var elbow: Vector3 = shoulders[k] + d1 * upper
		var hand := elbow + d2 * fore
		lines.append_array([shoulders[k], elbow, elbow, hand])
		joints["elbow%d" % k] = elbow
		joints["hand%d" % k] = hand
	for k in 2:                         # the legs: the knees bent forward to meet the feet
		var ankle := _ankle(w, k)
		var hip: Vector3 = hips[k]
		var d := ankle - hip
		var a := _thigh(w)
		var b := _shin(w)
		var l := clampf(d.length(), 0.01, (a + b) * 0.9999)
		var u := d.normalized()
		ankle = hip + u * l
		var x := (a * a - b * b + l * l) / (2.0 * l)
		var y := sqrt(maxf(a * a - x * x, 0.0))
		var bend := (f - u * f.dot(u)).normalized()
		var knee := hip + u * x + bend * y
		var toe := _toe_at(w, k)
		lines.append_array([hip, knee, knee, ankle, ankle, toe])
		joints["knee%d" % k] = knee
		joints["ankle%d" % k] = ankle
		joints["toe%d" % k] = toe
		joints["hip%d" % k] = hip
	return {"lines": lines, "head": head, "head_r": 0.06 * w.h, "joints": joints}


## What the sensors make of them from an eye (dt s on): how far each is, whether the ground hides it, whether trees
## cover it, how long it has been seen within KNOWN_FAR (known as a person after KNOWN_AFTER s).
func sense(eye: Vector3, dt: float) -> void:
	for w in walkers:
		var chest := Vector3(w.pos.x, w.pos.y, w.z + 0.3 * w.h)
		w.dist = eye.distance_to(chest)
		w.sense_in -= dt
		if w.sense_in <= 0.0:
			w.sense_in = 0.1
			w.in_sight = w.dist < SEEN_FAR and _clear(eye, chest)
			w.covered = w.in_sight and _under_trees(w)
		if w.in_sight and w.dist < KNOWN_FAR:
			w.seen = minf(w.seen + dt, 4.0)
		else:
			w.seen = maxf(w.seen - 0.5 * dt, 0.0)


func known(w: Walker) -> bool:
	return w.seen >= KNOWN_AFTER


## How sure the sensors are it is a person (0 to 1).
func sure(w: Walker) -> float:
	var near := 1.0 - clampf(w.dist / KNOWN_FAR, 0.0, 1.0)
	return clampf(0.6 + 0.36 * near + 0.03 * minf(w.seen - KNOWN_AFTER, 2.0) - (0.2 if w.covered else 0.0), 0.3, 0.99)


func _clear(eye: Vector3, p: Vector3) -> bool:  # nothing of the ground between
	var n := clampi(int(eye.distance_to(p) / 12.0), 6, 50)
	for k in range(1, n):
		var q := eye.lerp(p, float(k) / n)
		if scene.surface_at(q.x, q.y) > q.z + 0.2:
			return false
	return true


func _under_trees(w: Walker) -> bool:
	for id in scene.trees.near(w.pos.x, w.pos.y, 0.0):
		var t := scene.trees.tree(id)
		if int(t[4]) != 2 and t[2] > w.h + 0.5:
			return true
	return false
