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
const WALK := 2.5                   # m/s: walking (9 km/h; Adrian, 19 Dec 2026: "a bit faster")
const RUN := 7.0                    # m/s: Shift held (25 km/h)
const SIDE_K := 0.75                # sideways and back: so much of it
const ACC := 9.0                    # m/s2: to its pace, and to a stop
# its jump (Adrian, 19 Dec 2026: "able to jump high into the air and go far ahead"): Space, from the ground
const JUMP_UP := 10.0               # m/s: straight up (some 5 m high, 2 s in the air on level ground)
const JUMP_AHEAD := 12.0            # m/s: ahead at least, the way the keys ask (ahead with none): ~24 m a jump
const GRAVITY := 9.81
const AIR_STEER := 0.15             # in the air: so much of its grip on the ground to turn its way (not slowed)
const SQUAT := 0.3                  # m: its hips down so much as it lands, eased back up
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
var jump := false                   # Space held (a jump as it is pressed)
var aloft := false                    # in the air, jumped
var fz := 0.0                       # m: its feet's height (the sea's), in the air
var up_v := 0.0                     # m/s: up, in the air
var jumps := 0                      # (counted)
var _jump_was := false
var _squat := 0.0                   # m: its hips down now, landed
var way := Vector2.ZERO             # m/s: its way over the ground now (east, north)
var phase := 0.0                    # its steps: a whole one each 2 PI (two steps: left, right)
var bob := 0.0                      # m: its head's bob now
var blocked := ""                   # why it could not go where it was asked (the last time)
var steps := 0                      # (counted, for the trials)
var look := 0.0                     # rad: where it looks, up from the level (the aim's pitch)
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # its feet, left and right (the scene's places)
var swinging: Array[bool] = [false, false]
var _lifted_at: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]   # where a swung foot left the ground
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
	return EYE_M + off_ground()


## m: its feet over the ground (in the air; 0 on it).
func off_ground() -> float:
	return maxf(fz - _ground(), 0.0) if aloft else 0.0


## Set down on the ground under a place (the Mother), facing as she faces, still.
func set_down(at: Vector2, facing: float) -> void:
	x = at.x; y = at.y; hdg = facing
	v = 0.0; vz = 0.0; vset = 0.0; bank = 0.0; pitch = 0.0; path = 0.0; throttle = 0.0
	way = Vector2.ZERO; walk = Vector2.ZERO; phase = 0.0; bob = 0.0; blocked = ""
	aloft = false; up_v = 0.0; _squat = 0.0; jump = false; _jump_was = false
	state = GROUND; why = ""; time_air = 0.0; dist = 0.0; goto = null
	_out_of_trees()
	z = _ground() + EYE_M - 1.0
	top = z
	for i in 2:
		var at2 := _rest(i)
		feet[i] = Vector3(at2.x, at2.y, scene.surface_at(at2.x, at2.y))
		swinging[i] = false
	shots.clear(); trigger = false; recoil = 0.0; _cool = 0.0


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
	if jump and not _jump_was and not aloft:       # (Space pressed, on the ground: up, and on the way asked)
		var dir := want.normalized() if want.length() > 0.1 else ahead
		var along := way.dot(dir)
		way = dir * maxf(along, JUMP_AHEAD)
		aloft = true
		fz = _ground()
		up_v = JUMP_UP
		jumps += 1
	_jump_was = jump
	want *= pace
	if not aloft:
		way = way.move_toward(want, ACC * dt)
	elif want.length() > 0.1:            # (in the air: the keys turn its way a little, its speed kept)
		way = way.move_toward(want.normalized() * way.length(), ACC * dt * AIR_STEER)
	blocked = ""
	if aloft:
		x += way.x * dt; y += way.y * dt
		up_v -= GRAVITY * dt
		fz += up_v * dt
		_out_of_trees()
		if fz <= _ground():                      # (landed: its way eased, its hips down and back up)
			aloft = false
			_squat = SQUAT * clampf(-up_v / JUMP_UP, 0.3, 1.0)
			way *= 0.5
			up_v = 0.0
	elif way.length() > 0.01:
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
	_squat = move_toward(_squat, 0.0, dt * 1.2)
	var moved := Vector2(x, y)
	var speed := way.length()
	v = speed
	vset = speed
	var was := phase
	if not aloft:
		phase += speed / STRIDE * PI * dt / (1.0 + 0.6 * clampf((speed - WALK) / (RUN - WALK), 0.0, 1.0))
	if floori(phase / PI) != floori(was / PI):   # (a step each STRIDE m, longer running: half a turn)
		steps += 1
	var k := clampf(speed / WALK, 0.0, 1.0) * (2.0 if speed > WALK * 1.5 else 1.0)
	bob = 0.0 if aloft else BOB * k * absf(sin(phase))     # (up as a foot is planted, twice a whole phase)
	var last := z
	z = _ground() + off_ground() + EYE_M - 1.0 + bob - _squat
	vz = (z - last) / maxf(dt, 1e-3)
	dist += speed * dt
	time_air += dt
	pitch = 0.0; bank = 0.0; path = 0.0
	x = moved.x; y = moved.y
	if aloft:
		_tuck(dt)
	else:
		_step_feet(dt, speed)


## Its feet in the air: drawn up under its hips, one a little ahead.
func _tuck(dt: float) -> void:
	var ahead := Vector2(sin(hdg), cos(hdg))
	var h := hips()
	for i in 2:
		var at2 := _rest(i) + ahead * (0.25 if i == 0 else -0.1)
		var want := Vector3(at2.x, at2.y, h.z - 0.7)
		feet[i] = feet[i].lerp(want, minf(1.0, dt / 0.08))
		swinging[i] = false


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
	return Vector3(x, y, _ground() + off_ground() + HIP_UP + bob * 0.6 - _squat)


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
	fired += 1
	recoil += KICK


## A shot's way from a place (from, the way: the scene's): what it meets first, [where, "ground" | "tree" | ""].
func shoot(from: Vector3, dir: Vector3) -> Array:
	var tr := scene.trees
	var step := 0.5
	var d := step
	while d <= RANGE:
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
			return [from + dir * hi, "ground"]
		if tr != null and tr.ready():
			for id in tr.near(p.x, p.y, 0.0):
				var t := tr.tree(id)
				if tr.outside(t, tr.foot(id, t), p).w < 0.0:
					return [p, "tree"]
		d += step if d < 60.0 else 1.0   # (finer near)
	return [from + dir * RANGE, ""]


func _ground() -> float:
	return scene.surface_at(x, y)


## Out of any tree it walked into: pushed out the way out of it, at its knees and its head (a trunk; a crown come
## down to its height), so it slides along them.
func _out_of_trees() -> void:
	var tr := scene.trees
	if tr == null or not tr.ready():
		return
	var foot := _ground() + off_ground()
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
