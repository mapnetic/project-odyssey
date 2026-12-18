extends "res://scripts/glider.gd"
## The walking robot, BOT-1 (Adrian, 18 Dec 2026: "how complex is it to make a biped robot that walks on the ground?",
## then "steps 1 and 2... let's put a weapon in its hand too... and I want it first person"): carried by the Mother,
## set down under her (its button in the drones' bar, where ROVER-1 waited), and walked in the first person: the
## mouse turns it where you look (the cockpit's aim, as the quadcopter's), W S ahead and back, A D sideways, Shift
## running. Its eye EYE_M over the ground under it; it steps up and down the ground as it is (the fine 2 m surface),
## refuses what is too steep, and keeps out of the trees (trees.gd: their trunks, their crowns where they come down
## to its height), sliding along them. Its head bobs as it steps.
## It is the Glider's fields (x, y, z, hdg, v...), so the cockpit, the map, the fleet read it as they read the others:
## z is its middle, EYE_M - 1 m over the ground (the cockpit's eye is 1 m over z), state GROUND always (it walks).

const EYE_M := 1.75                 # m: its eye over the ground (the cockpit's eye: z + 1)
const WALK := 1.6                   # m/s: walking (5.8 km/h)
const RUN := 4.2                    # m/s: Shift held (15 km/h)
const SIDE_K := 0.75                # sideways and back: so much of it
const ACC := 6.0                    # m/s2: to its pace, and to a stop
const STEEP := 38.0                 # degrees: no steeper ground walked up (down: as steep as it likes, carefully)
const UP_SLOW := 0.5                # uphill at the steepest: so much of its pace
const BODY := 0.35                  # m: its body's radius, against the trees
const STRIDE := 1.4                 # m: a step's length, walking (its head's bob: once a step)
const BOB := 0.035                  # m: the bob, up and down, walking (twice as much running)
const TURN_TAU := 0.05              # s: how slowly it turns to the aim (nearly at once: it is the head)
# its legs (step 2: Adrian, "steps 1 and 2"): each foot set on the ground and kept there while it bears the body, the
# other swung ahead in an arc to where it will bear it next; the knee where the two bones meet (robot_body.gd)
const HIP := 0.14                   # m: a foot's place off its middle, left and right
const HIP_UP := 0.95                # m: its hips over the ground
const LIFT := 0.13                  # m: a foot lifted so high at most, swung
const THIGH := 0.5                  # m: its bones
const SHIN := 0.5
# its weapon (Adrian: "let's put a weapon in its hand too"): the left button fires where it looks, RATE a second
# held; each shot's way followed from its muzzle to what it meets first, the ground or a tree, within RANGE
const RATE := 8.0
const RANGE := 400.0                # m
const KICK := deg_to_rad(0.6)       # its aim kicked up so much a shot (the cockpit's aim takes it: recoil)
const SPREAD := deg_to_rad(0.35)    # and its shots spread so much round the aim
const MUZZLE := Vector3(0.22, 0.55, 1.35)   # m: its muzzle, from its middle on the ground: right, ahead, up (as held)

var walk := Vector2.ZERO            # keys: x right (D +), y ahead (W +)
var running := false
var way := Vector2.ZERO             # m/s: its way over the ground now (east, north)
var phase := 0.0                    # its steps: a whole one each 2 PI (two steps: left, right)
var bob := 0.0                      # m: its head's bob now
var blocked := ""                   # why it could not go where it was asked (the last time)
var steps := 0                      # (counted, for the trials)
var look := 0.0                     # rad: where it looks, up from the level (the aim's pitch)
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # its feet, left and right (the scene's places)
var swinging: Array[bool] = [false, false]
var _lifted_at: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]   # where a swung foot left the ground
## Its practice range (Adrian, 18 Dec 2026: "training targets"): set out ahead of it where it is set down, steel
## plates on posts, each facing it, knocked flat by a hit and up again after a while.
const RANGE_AT := [[12.0, -2.5], [20.0, 3.5], [30.0, -5.0], [45.0, 6.0], [65.0, -8.0], [90.0, 9.0]]   # m: ahead, right
const PLATE := Vector2(0.5, 0.7)      # m: a plate, wide and high
const PLATE_UP := 1.1                 # m: its middle over the ground
const FALL_S := 0.25                  # s: knocked flat in so long
const UP_AFTER := 4.0                 # s: up again after so long (rising in 0.6 s)
var targets: Array[Dictionary] = []   # {at: its foot (the scene's), face: the way it faces (rad), fall: 0 up .. 1 flat,
									  #  t: s since it was hit (or -1), hits}
var hits := 0                         # (counted: its plates knocked down)
var trigger := false                # the left button held
var shots: Array[Dictionary] = []   # the shots fired lately: {from, to, hit ("ground", "tree", ""), t: s since}
var fired := 0                      # (counted)
var recoil := 0.0                   # rad: the kick not yet given to the aim (main.gd gives it)
var _cool := 0.0


func _init(s: SceneData) -> void:
	super(s)
	fuel = 100.0


func kind() -> String:
	return "robot"


func fuel_share() -> float:
	return fuel / 100.0


func velocity() -> Vector3:
	return Vector3(way.x, way.y, 0.0)


func agl() -> float:                    # (its eye's height: the cockpit's AGL reads so)
	return EYE_M


## Set down on the ground under a place (the Mother), facing as she faces, still.
func set_down(at: Vector2, facing: float) -> void:
	x = at.x; y = at.y; hdg = facing
	v = 0.0; vz = 0.0; vset = 0.0; bank = 0.0; pitch = 0.0; path = 0.0; throttle = 0.0
	way = Vector2.ZERO; walk = Vector2.ZERO; phase = 0.0; bob = 0.0; blocked = ""
	state = GROUND; why = ""; time_air = 0.0; dist = 0.0; goto = null
	_out_of_trees()
	z = _ground() + EYE_M - 1.0
	top = z
	for i in 2:
		var at2 := _rest(i)
		feet[i] = Vector3(at2.x, at2.y, scene.surface_at(at2.x, at2.y))
		swinging[i] = false
	shots.clear(); trigger = false; recoil = 0.0; _cool = 0.0
	_set_range()


## Its range, set out ahead of it: each plate on open ground (moved aside, out of a tree), facing it.
func _set_range() -> void:
	targets.clear()
	hits = 0
	var ahead := Vector2(sin(hdg), cos(hdg))
	var right := Vector2(cos(hdg), -sin(hdg))
	var tr := scene.trees
	for r: Array in RANGE_AT:
		var p := Vector2(x, y) + ahead * float(r[0]) + right * float(r[1])
		if tr != null and tr.ready():
			for k in 8:                 # (out of the trees: aside, a little more each time)
				var clear := true
				for id in tr.near(p.x, p.y, 1.0):
					var t := tr.tree(id)
					var g0 := scene.surface_at(p.x, p.y)
					if tr.outside(t, tr.foot(id, t), Vector3(p.x, p.y, g0 + PLATE_UP)).w < 0.8 \
							or tr.outside(t, tr.foot(id, t), Vector3(p.x, p.y, g0 + 0.3)).w < 0.8:
						clear = false
				if clear:
					break
				p += right * (2.0 + k) * (1.0 if float(r[1]) > 0.0 else -1.0)
		var to := Vector2(x, y) - p
		targets.append({at = Vector3(p.x, p.y, scene.surface_at(p.x, p.y)), face = atan2(to.x, to.y), fall = 0.0,
				t = -1.0, hits = 0})


## A plate's middle, and the way it faces (the scene's).
func plate(i: int) -> Array:
	var tg: Dictionary = targets[i]
	var f: float = tg.face
	return [tg.at + Vector3(0.0, 0.0, PLATE_UP), Vector3(sin(f), cos(f), 0.0)]


## Its plates knocked down get up again.
func _tend_range(dt: float) -> void:
	for tg in targets:
		if tg.t < 0.0:
			continue
		tg.t += dt
		if tg.t < UP_AFTER:
			tg.fall = minf(1.0, tg.fall + dt / FALL_S)
		else:
			tg.fall = maxf(0.0, tg.fall - dt / 0.6)
			if tg.fall <= 0.0:
				tg.t = -1.0


## Walked by the mouse: turned to the aim (aim_hdg), going as the keys ask (walk, running).
func step_aim(dt: float, _c_throttle: int, aim_hdg: float, aim_path: float, _c_brake: bool) -> void:
	hdg = fposmod(hdg + wrapf(aim_hdg - hdg, -PI, PI) * minf(1.0, dt / TURN_TAU), TAU)
	look = aim_path
	_walk(dt)
	_fire(dt)


## By the keys alone (the mouse let go): ← → turn it.
func step(dt: float, _c_throttle: int, c_turn: int, _c_nose: int, _c_brake: bool) -> void:
	hdg = fposmod(hdg + c_turn * deg_to_rad(90.0) * dt, TAU)
	look = 0.0
	_walk(dt)
	_fire(dt)


func _walk(dt: float) -> void:
	if state == CRASHED:
		return
	var ahead := Vector2(sin(hdg), cos(hdg))
	var right := Vector2(cos(hdg), -sin(hdg))
	var pace := RUN if running and walk.y > 0 else WALK
	var want := ahead * walk.y * (1.0 if walk.y > 0 else SIDE_K) + right * walk.x * SIDE_K
	if want.length() > 1.0:
		want = want.normalized()
	want *= pace
	way = way.move_toward(want, ACC * dt)
	blocked = ""
	if way.length() > 0.01:
		var from := Vector2(x, y)
		var to := from + way * dt
		var rise := (scene.surface_at(to.x, to.y) - scene.surface_at(from.x, from.y)) / maxf((to - from).length(), 1e-4)
		var deg := rad_to_deg(atan(rise))
		if deg > STEEP:                  # (too steep up: it stops there)
			blocked = "too steep (%d degrees)" % roundi(deg)
			way = Vector2.ZERO
		else:
			if deg > 0.0:                # (uphill: slower)
				to = from + way * dt * lerpf(1.0, UP_SLOW, deg / STEEP)
			x = to.x; y = to.y
			_out_of_trees()
	var moved := Vector2(x, y)
	var speed := way.length()
	v = speed
	vset = speed
	var was := phase
	phase += speed / STRIDE * PI * dt    # (a step each STRIDE m: half a turn)
	if floori(phase / PI) != floori(was / PI):
		steps += 1
	var k := clampf(speed / WALK, 0.0, 1.0) * (2.0 if speed > WALK * 1.5 else 1.0)
	bob = BOB * k * absf(sin(phase))     # (up as a foot is planted, twice a whole phase)
	var last := z
	z = _ground() + EYE_M - 1.0 + bob
	vz = (z - last) / maxf(dt, 1e-3)
	dist += speed * dt
	time_air += dt
	pitch = 0.0; bank = 0.0; path = 0.0
	x = moved.x; y = moved.y
	_step_feet(dt, speed)


func _rest(i: int) -> Vector2:          # a foot's place standing: under its hip
	var side := -HIP if i == 0 else HIP
	return Vector2(x + cos(hdg) * side, y - sin(hdg) * side)


## Its feet: the one bearing it kept where it stands; the other, its half of the steps, swung from where it left the
## ground to ahead of its hip (half a stride, the way it goes), in an arc. Still: both eased under its hips.
func _step_feet(dt: float, speed: float) -> void:
	var dir := way / speed if speed > 0.05 else Vector2.ZERO
	var reach := STRIDE * 0.5 * clampf(speed / WALK, 0.0, 1.6)
	for i in 2:
		var p := fposmod(phase + (PI if i == 1 else 0.0), TAU)
		var swing := speed > 0.05 and p < PI
		if swing and not swinging[i]:
			_lifted_at[i] = Vector2(feet[i].x, feet[i].y)
		swinging[i] = swing
		var at2: Vector2
		var up := 0.0
		if swing:
			var s := p / PI
			at2 = _lifted_at[i].lerp(_rest(i) + dir * reach, smoothstep(0.0, 1.0, s))
			up = sin(s * PI) * LIFT * clampf(speed / WALK, 0.5, 1.5)
		elif speed > 0.05:
			at2 = Vector2(feet[i].x, feet[i].y)
			if at2.distance_to(_rest(i)) > STRIDE * 1.2:   # (left far behind: brought under it)
				at2 = _rest(i)
		else:
			at2 = Vector2(feet[i].x, feet[i].y).lerp(_rest(i), minf(1.0, dt / 0.12))
		feet[i] = Vector3(at2.x, at2.y, scene.surface_at(at2.x, at2.y) + up)


## Where its hips are (the scene's place): HIP_UP over the ground under its middle, down a little as it bobs.
func hips() -> Vector3:
	return Vector3(x, y, _ground() + HIP_UP + bob * 0.6)


## Its knee, leg i (the scene's place): where its two bones meet between its hip and its foot, bent ahead.
func knee(i: int) -> Vector3:
	var side := -HIP if i == 0 else HIP
	var hip := hips() + Vector3(cos(hdg) * side, -sin(hdg) * side, 0.0)
	var to := feet[i] - hip
	var d := clampf(to.length(), 0.05, THIGH + SHIN - 0.001)
	var dir := to.normalized() if to.length() > 1e-4 else Vector3(0.0, 0.0, -1.0)
	var a := (THIGH * THIGH - SHIN * SHIN + d * d) / (2.0 * d)
	var h := sqrt(maxf(THIGH * THIGH - a * a, 0.0))
	var ahead := Vector3(sin(hdg), cos(hdg), 0.0)
	var bend := (ahead - dir * ahead.dot(dir))
	bend = bend.normalized() if bend.length() > 1e-4 else ahead
	return hip + dir * a + bend * h


func hip(i: int) -> Vector3:
	var side := -HIP if i == 0 else HIP
	return hips() + Vector3(cos(hdg) * side, -sin(hdg) * side, 0.0)


## The way it looks (the scene's: east, north, up).
func looking() -> Vector3:
	return Vector3(sin(hdg) * cos(look), cos(hdg) * cos(look), sin(look))


## Its muzzle (the scene's place), as it holds its weapon.
func muzzle() -> Vector3:
	var g := _ground()
	return Vector3(x + cos(hdg) * MUZZLE.x + sin(hdg) * MUZZLE.y * cos(look),
			y - sin(hdg) * MUZZLE.x + cos(hdg) * MUZZLE.y * cos(look), g + MUZZLE.z + bob + MUZZLE.y * sin(look))


## The trigger held: a shot each 1/RATE s, from its eye's line (where it looks, a little spread), to what it meets.
func _fire(dt: float) -> void:
	_tend_range(dt)
	for sh in shots:
		sh.t += dt
	while not shots.is_empty() and shots[0].t > 6.0:
		shots.pop_front()
	_cool = maxf(0.0, _cool - dt)
	if not trigger or state == CRASHED or _cool > 0.0:
		return
	_cool = 1.0 / RATE
	var eye := Vector3(x, y, z + 1.0)
	var way3 := looking()
	var side := Vector3(cos(hdg), -sin(hdg), 0.0)
	var up3 := side.cross(way3)
	way3 = (way3 + side * randf_range(-SPREAD, SPREAD) + up3 * randf_range(-SPREAD, SPREAD)).normalized()
	var hit := shoot(eye, way3)
	shots.append({from = muzzle(), to = hit[0], hit = hit[1], t = 0.0})
	if hit[1] == "target":
		var tg: Dictionary = targets[hit[2]]
		tg.t = 0.0
		tg.hits += 1
		hits += 1
	fired += 1
	recoil += KICK


## A shot's way from a place (from, the way: the scene's): what it meets first, [where, "ground" | "tree" | "target"
## | "", which target (or -1)].
func shoot(from: Vector3, dir: Vector3) -> Array:
	var tr := scene.trees
	var plate_d := INF                   # (its plates standing: the nearest one it goes through)
	var which := -1
	for i in targets.size():
		if targets[i].fall > 0.3:
			continue
		var pl := plate(i)
		var n: Vector3 = pl[1]
		var den := dir.dot(n)
		if den >= -1e-4:                 # (from behind it, or along it)
			continue
		var d0: float = (pl[0] - from).dot(n) / den
		if d0 <= 0.0 or d0 >= plate_d:
			continue
		var q: Vector3 = from + dir * d0 - pl[0]
		var across := Vector3(n.y, -n.x, 0.0)
		if absf(q.dot(across)) <= PLATE.x * 0.5 and absf(q.z) <= PLATE.y * 0.5:
			plate_d = d0
			which = i
	var step := 0.5
	var d := step
	while d <= RANGE:
		if d >= plate_d:
			return [from + dir * plate_d, "target", which]
		var p := from + dir * d
		var g := scene.surface_at(p.x, p.y)
		if p.z <= g:                     # (the ground: back to where it crossed it)
			var lo := d - step
			var hi := d
			for k in 8:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.z <= scene.surface_at(q.x, q.y):
					hi = mid
				else:
					lo = mid
			if plate_d <= hi:
				return [from + dir * plate_d, "target", which]
			return [from + dir * hi, "ground", -1]
		if tr != null and tr.ready():
			for id in tr.near(p.x, p.y, 0.0):
				var t := tr.tree(id)
				if tr.outside(t, tr.foot(id, t), p).w < 0.0:
					return [p, "tree", -1]
		d += step if d < 60.0 else 1.0   # (finer near)
	if plate_d <= RANGE:
		return [from + dir * plate_d, "target", which]
	return [from + dir * RANGE, "", -1]


func _ground() -> float:
	return scene.surface_at(x, y)


## Out of any tree it walked into: pushed out the way out of it, at its knees and its head (a trunk; a crown come
## down to its height), so it slides along them.
func _out_of_trees() -> void:
	var tr := scene.trees
	if tr == null or not tr.ready():
		return
	var foot := _ground()
	for round_ in 2:
		var pushed := false
		for id in tr.near(x, y, BODY):
			var t := tr.tree(id)
			var f := tr.foot(id, t)
			for up: float in [0.5, EYE_M]:
				var o := tr.outside(t, f, Vector3(x, y, foot + up))
				if o.w < BODY:
					var out := Vector2(o.x, o.y)
					if out.length() < 0.2:      # (straight under or over it: out the way it came from)
						out = Vector2(x - t[0], y - t[1])
					out = out.normalized() if out.length() > 1e-4 else Vector2(1.0, 0.0)
					x += out.x * (BODY - o.w + 0.01)
					y += out.y * (BODY - o.w + 0.01)
					blocked = "a tree"
					pushed = true
		if not pushed:
			break
