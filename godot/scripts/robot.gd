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

var walk := Vector2.ZERO            # keys: x right (D +), y ahead (W +)
var running := false
var way := Vector2.ZERO             # m/s: its way over the ground now (east, north)
var phase := 0.0                    # its steps: a whole one each 2 PI (two steps: left, right)
var bob := 0.0                      # m: its head's bob now
var blocked := ""                   # why it could not go where it was asked (the last time)
var steps := 0                      # (counted, for the trials)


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


## Walked by the mouse: turned to the aim (aim_hdg), going as the keys ask (walk, running).
func step_aim(dt: float, _c_throttle: int, aim_hdg: float, _aim_path: float, _c_brake: bool) -> void:
	hdg = fposmod(hdg + wrapf(aim_hdg - hdg, -PI, PI) * minf(1.0, dt / TURN_TAU), TAU)
	_walk(dt)


## By the keys alone (the mouse let go): ← → turn it.
func step(dt: float, _c_throttle: int, c_turn: int, _c_nose: int, _c_brake: bool) -> void:
	hdg = fposmod(hdg + c_turn * deg_to_rad(90.0) * dt, TAU)
	_walk(dt)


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
