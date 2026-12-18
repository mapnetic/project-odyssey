extends "res://scripts/glider.gd"
## The quadcopter (Adrian, 8 Dec 2026: "a type of airplane, and if I want to investigate something I send a
## quadcopter"): carried by the glider (two aboard), launched from it in flight (D), flown close to what is to be
## looked at, taken back aboard near it (D again), its battery charged there. Dropped from it (Adrian: "I want it to
## fall towards the ground and stop in a hover by itself near the ground, or you can start it whenever you want on
## the way"): it falls with its rotors folded, the glider's speed carried and lost to the air, to some 115 km/h at
## most; its rotors start by themselves in time to stop it 30 m over the ground (braking at 1.4 g at most), or
## sooner, Space or ↑; then it hovers where it is. Four rotors: it hovers, turns where it
## stands, goes up to 65 km/h (SPRINT: 144; W held 2.5 s, the speed the square of the throttle: fine when slow; gentle to speed
## up: Adrian, 9 Dec, it was hard to fly in tight places), rises 5 m/s and sinks 4; its camera on a gimbal, held level (the cockpit view is its
## camera while it flies). Its battery lasts about 25 minutes hovering, less flying fast; empty, it comes down where
## it is. It sets down anywhere not too steep (the last 15 m eased) and rises again; it would break on a slope flown
## into (for now unbreakable: set down there, whole). Among the trees it bounces off their crowns and trunks, gently
## (Adrian, 9 Dec: "let it bounce lightly"): their shapes (trees.gd), which their points, joined by white lines in
## the LiDAR as it nears them, lie on.
## It is flown as the glider is (the same fields, the same steps): by the keys (step: W S the rotors' push ahead,
## ← → turn, ↑ ↓ up and down, Space stop) or by the mouse (step_aim: it turns to the aim; the aim up or down, it rises
## or sinks; level, it holds its height).

const Q_V_AHEAD := 18.0             # m/s: full ahead, 65 km/h
const Q_V_SPRINT := 40.0            # m/s: SPRINT's full ahead, 144 km/h (Adrian, 18 Dec 2026: "an exploration mode
                                    # where it moves slowly... and a sport mode where everything goes on speed... at
                                    # speed it cannot scan"): no scan (its LiDAR's view on), the battery as at SURVEY's full ahead
const Q_ACC_SPRINT := 4.0           # m/s2: and to a faster speed, so (40 m/s in 10 s)
const Q_V_SIDE := 8.0               # m/s: sideways at most (A D: Adrian, 18 Dec 2026, "d, a: go left, right")
const Q_ACC := 2.0                  # m/s2: to a faster speed at most (gentle: flown in tight places),
const Q_DEC := 5.0                  # to a slower one (it holds still where nothing pushes),
const Q_STOP := 8.0                 # and Space: to a stop
const Q_TAU := 1.0                  # s: how slowly the speed comes to the one asked (still again in 5 s from full ahead)
const Q_THROTTLE_S := 2.5           # s: W held from none to full ahead (its speed the square of it: fine when slow)
const Q_YAW := deg_to_rad(90.0)     # a second: the quickest turn
const Q_YAW_TAU := 0.25             # s: how slowly the turn comes and goes
const Q_YAW_PER := 4.0              # the turn (rad/s) for each radian the aim is off the heading
const Q_UP := 5.0                   # m/s: the quickest rise,
const Q_UP_SPRINT := 15.0           # m/s: SPRINT's quickest rise (Adrian: "it climbs too slowly"),
const Q_DOWN_SPRINT := 10.0         # and sink
const Q_DOWN := 4.0                 # and sink
const Q_VZ_TAU := 0.6               # s: how slowly the rise comes to the one asked
const Q_AIM_FULL := deg_to_rad(20.0)    # the aim so far up or down: the quickest rise or sink
const Q_CEILING := [4500.0, 5000.0] # m: the rotors' air too thin: the rise fades between these and stops
const Q_EASE := [15.0, 1.0]         # under 15 m over the ground the sink eased to 1 m/s at most
const Q_LAND_V := 2.5               # m/s: set down slower than this across the ground,
const Q_LAND_SINK := 2.0            # and than this down onto it,
const Q_LAND_SLOPE := 25.0          # on ground no steeper than this (degrees)
const Q_MINUTES := 25.0             # minutes of hovering on a full battery (flying fast: a quarter fewer)
const Q_LOW := 25.0                 # % : the battery low, said once
const Q_FALL_VT := 32.0             # m/s: dropped, its rotors folded: its way across the air held back as by this fall
const Q_DIVE_VT := 75.0             # m/s: and it dives nose down, its arms folded to its body, at most so fast (Adrian,
                                    # 18 Dec 2026: from the Mother at 5000 m it took for ever to come down; a reusable
                                    # dive, no pod: 4 km in about a minute, 270 km/h, not 115)
const Q_SPIN := 0.6                 # s: its rotors' start (still falling meanwhile)
const Q_BRAKE := 14.0               # m/s2: then its fall stopped at most so hard (1.4 g)
const Q_HOVER_AT := 30.0            # m over the ground: left to itself, it stops so high
const Q_DROP := 6.0                 # m: dropped from under the glider, so far under it
const Q_RADIUS := 0.5               # m: it meets a tree this far from its middle (its rotors' reach, and a little)
const Q_BOUNCE := 0.3               # its way into a tree turned back so much (gently),
const Q_KNOCK_MIN := 0.5            # m/s: and at least this much (a nudge felt: off the tree, not stuck to it)
const Q_STOOP := [deg_to_rad(25.0), deg_to_rad(55.0)]   # diving, its arms folded, its nose down so far: slow, fast
                                    # (Adrian, 18 Dec 2026: "when it falls with its rotors off... simulate the wind,
                                    # as it has no control, wobbly... its nose lower, and when the rotors start it
                                    # goes level... like an eagle"): a stoop, and the air tossing it
const Q_TOSS := [deg_to_rad(14.0), deg_to_rad(9.0), deg_to_rad(25.0)]   # the air's toss: its bank, its pitch (both
                                    # at most), its heading's wander (a second)
const Q_GUST := 3.0                 # m/s: the wind pushing it across, at most, as it dives
const Q_LEVEL_SPIN := 0.25          # s: its rotors on, how slowly it comes level (within Q_SPIN)
const Q_KNOCK_TAU := 0.5            # s: the knock's way, held back by its rotors in about so long
const Q_SENSE_WAYS := 12            # its obstacle sensors: so many ways round it (30 degrees each), and over and under it
const Q_SENSE_STEPS := [1.0, 2.0, 3.0, 4.0, 5.0, 6.5, 8.0, 10.0, 12.0, 15.0, 18.0, 22.0, 27.0, 33.0, 40.0, 48.0, 56.0]
const Q_GROUND_IN_WAY := 0.5        # m: the ground round it in its way where it rises to within so much under it
# its autopilot (Adrian, 18 Dec 2026: "click and the drone moves... the autopilot prudent, by hand you can go in
# more dangerously"): sent by a click on the map, it flies there by itself, well clear of everything, and hovers
# over the place; lower, closer, among the trees, only by hand
const AUTO_GROUND := 40.0           # m: at least so high over the ground, on its way and over the place,
const AUTO_TREES := 15.0            # and so high over the tallest tree near its way
const AUTO_NEAR := 25.0             # m: the trees so near its way counted
const AUTO_LOOK := [0.0, 15.0, 35.0, 60.0, 90.0, 130.0]  # m ahead: where the ground and the trees are looked at
const AUTO_LOOK_SPRINT := [0.0, 15.0, 35.0, 60.0, 90.0, 130.0, 170.0, 215.0, 260.0, 310.0]   # (SPRINT: farther)
const AUTO_EVERY := 0.25            # s: its way ahead looked at again so often
const AUTO_THERE := 6.0             # m: there, within so much across the ground

var strafe := 0                     # A D: -1 left, 1 right (main.gd sets it while it is flown by hand)
var rise := 0                       # Space, Ctrl: 1 up, -1 down (flown by the mouse: the mouse only turns it)
var side := 0.0                     # m/s: its way sideways now (right: +)
var _toss := 0.0                    # s into its dive (the air's toss: as it goes)
var _toss_at := 0.0                 # (each dive its own)
var _restart := false               # (I while its rotors are off: on again)
var sprint := false                 # SPRINT: fast, no scan (its LiDAR shows the way); else SURVEY (Q_V_AHEAD, the LiDAR scanning)
var endless := false                # its battery never spent (main.gd: ENDLESS_BATTERY, while Adrian tries the game)
var yaw_rate := 0.0                 # rad/s: how fast it turns now
var falling := false                # dropped from the glider, its rotors not yet on
var spinning := 0.0                 # s: its rotors starting, still falling (0: not)
var braking := false                # its rotors on, its fall being stopped
var _auto := false                  # (by themselves: stopped Q_HOVER_AT over the ground)
var _low_said := false
var knock := Vector3.ZERO           # m/s (east, north, up): its way off a tree it bounced off, fading
var trees_hit := 0                  # (the times it has met a tree, its way into the last and off it, m/s: for the
var hit := Vector2.ZERO             # trials)
var _hit_said := -99.0              # (time_air when one was last said)
var auto_z := 0.0                   # m: the height its autopilot keeps now (the highest needed on its way ahead)
var _auto_clock := 0.0              # s: flown by itself so long
var _auto_next := 0.0               # s: its way ahead looked at again then (_auto_clock)
var _auto_up := false               # (up at its height once: from then on, its least counted)
var auto_least := INF               # m: the least it was over the ground and over the trees flown by itself (the
var auto_least_trees := INF         # trials: over the trees whose crowns come within 5 m of it)


func _init(s: SceneData) -> void:
	super(s)
	fuel = 100.0


func kind() -> String:
	return "quad"


func touches_trees() -> bool:
	return true


func velocity() -> Vector3:         # (v across the ground, as it is flown, sideways too; and its knock off a tree)
	return Vector3(sin(hdg) * v + cos(hdg) * side + knock.x, cos(hdg) * v - sin(hdg) * side + knock.y, vz + knock.z)


## I: its rotors off, by hand (Adrian, 18 Dec 2026: "stop the engine with I whenever you want"): it dives, its arms
## folded, as dropped (its rotors start by themselves to stop it Q_HOVER_AT over the ground); I again: on now.
func cut_rotors() -> void:
	if state != AIR:
		return
	if falling:
		_restart = true
		return
	falling = true
	spinning = 0.0
	braking = false
	side = 0.0
	_toss = 0.0; _toss_at = randf() * 100.0
	said.emit("The quadcopter's rotors off: diving, its arms folded; they start by themselves %d m over the ground. I: on now." % roundi(Q_HOVER_AT), false)


func fuel_share() -> float:         # the battery, 0 to 1
	return fuel / 100.0


func draining() -> float:           # % a minute, flying as it flies now (aboard, on the ground, falling: nothing)
	if state != AIR or (falling and spinning <= 0.0):
		return 0.0
	return 100.0 / Q_MINUTES * (1.0 + 0.33 * pow(minf(v, Q_V_AHEAD) / Q_V_AHEAD, 2.0))   # (SPRINT: no more)


func top_speed() -> float:          # m/s: full ahead, in its mode
	return Q_V_SPRINT if sprint else Q_V_AHEAD


func up_speed() -> float:           # m/s: its quickest rise, and sink, in its mode (Adrian, 18 Dec 2026: "make the
	return Q_UP_SPRINT if sprint else Q_UP  # quad's climb rate bigger in sprint mode... it climbs too slowly")


func down_speed() -> float:
	return Q_DOWN_SPRINT if sprint else Q_DOWN


## Launched from the glider: in the air dropped under it, falling (its speed and heading the glider's); on the
## ground set down beside it, still, facing as it faces.
func launch(from: Object) -> void:          # (from: the glider)
	x = from.x; y = from.y; hdg = from.hdg
	v = 0.0; vz = 0.0; vset = 0.0; bank = 0.0; pitch = 0.0; path = 0.0; yaw_rate = 0.0; throttle = 0.0
	brake = false; why = ""; time_air = 0.0; dist = 0.0; _low_said = fuel < Q_LOW
	falling = false; spinning = 0.0; braking = false; _auto = false; knock = Vector3.ZERO; _hit_said = -99.0
	side = 0.0; strafe = 0; rise = 0; _restart = false; _toss = 0.0; _toss_at = randf() * 100.0
	if from.state == AIR and from.agl() > 25.0:
		z = from.z - Q_DROP
		v = from.v
		vz = minf(from.vz, 0.0)
		state = AIR
		flights = 1
		falling = true
		said.emit("The quadcopter dropped (battery %d%%): diving, its arms folded, up to %d km/h; they unfold and its rotors start by themselves, to stop it %d m over the ground. Space or I: now." % [roundi(fuel), roundi(Q_DIVE_VT * KMH), roundi(Q_HOVER_AT)], false)
	else:
		x += 6.0 * cos(hdg); y -= 6.0 * sin(hdg)
		z = scene.surface_at(x, y) + GEAR_M
		state = GROUND
		flights = 0
		said.emit("The quadcopter set down beside the glider (battery %d%%). Space: up; Enter beside the glider: back aboard." % roundi(fuel), false)
	top = z
	air = Vector3.ZERO


## What is near it, as its obstacle sensors see it (the cockpit's bars): how far (m, from its rotors' reach: 0 when
## touching) to the nearest tree or ground rising to its height each way round it (Q_SENSE_WAYS of them, the first
## to the north, clockwise), then to the nearest tree over it and under it (the ground under it: its height over
## it); INF where there is nothing within reach. The ground looked at along each way's middle, at Q_SENSE_STEPS.
func obstacles(reach: float) -> PackedFloat32Array:
	var far := PackedFloat32Array()
	far.resize(Q_SENSE_WAYS + 2)
	far.fill(INF)
	var at := Vector3(x, y, z)
	var tr := scene.trees
	for id in tr.near(x, y, reach + Q_RADIUS):
		var t := tr.tree(id)
		var foot := tr.foot(id, t)
		if z > foot + t[2] + reach + Q_RADIUS or z < foot - reach - Q_RADIUS:
			continue
		var o := tr.outside(t, foot, at)
		var gap := maxf(o.w - Q_RADIUS, 0.0)
		if gap > reach:
			continue
		var k := Q_SENSE_WAYS + (0 if o.z < -0.7 else 1)     # (the way out of it down: it is over; up: under)
		if absf(o.z) <= 0.7:
			k = posmod(roundi(atan2(-o.x, -o.y) / TAU * Q_SENSE_WAYS), Q_SENSE_WAYS)
		far[k] = minf(far[k], gap)
	var clear := z - Q_GROUND_IN_WAY - scene.surface_at(x, y)
	if clear > 0.0:                     # (set down, or nearly: not round it)
		for k in Q_SENSE_WAYS:
			var way := Vector2(sin(k * TAU / Q_SENSE_WAYS), cos(k * TAU / Q_SENSE_WAYS))
			var was := 0.0
			var was_clear := clear
			for d: float in Q_SENSE_STEPS:
				if d > reach:
					break
				var now := z - Q_GROUND_IN_WAY - scene.surface_at(x + way.x * d, y + way.y * d)
				if now <= 0.0:          # (between the last step and this, where it rose to its height)
					far[k] = minf(far[k], lerpf(was, d, was_clear / (was_clear - now)))
					break
				was = d
				was_clear = now
	return far


## By the keys: throttle (-1, 0, 1: S, W), turn (-1, 0, 1: ← →), nose (-1: ↑, up; 1: ↓, down), brake (Space: stop).
func step(dt: float, c_throttle: int, c_turn: int, c_nose: int, c_brake: bool) -> void:
	if state == CRASHED:
		return
	if falling:
		_fall(dt, c_brake or c_nose < 0)
		return
	_controls(dt, c_throttle, c_brake)
	_move(dt, c_turn * Q_YAW, up_speed() if c_nose < 0 else -down_speed() if c_nose > 0 else 0.0)


## By the mouse: turned towards the aim (aim_hdg radians from the north), rising or sinking by how far the aim is
## up or down (aim_path), holding its height when it is level.
func step_aim(dt: float, c_throttle: int, aim_hdg: float, aim_path: float, c_brake: bool) -> void:
	if state == CRASHED:
		return
	if falling:
		_fall(dt, c_brake)
		return
	_controls(dt, c_throttle, c_brake)
	var up := float(rise)               # (the mouse turns it, where you look; Space, Ctrl: up, down. Adrian, 18 Dec 2026:
										# "if you turn the mouse, the quad turns the way you look with the mouse")
	_move(dt, clampf(wrapf(aim_hdg - hdg, -PI, PI) * Q_YAW_PER, -Q_YAW, Q_YAW), up * (up_speed() if up > 0.0 else down_speed()))


func auto_begin() -> void:          # sent somewhere new: its way ahead looked at afresh
	auto_z = 0.0; _auto_clock = 0.0; _auto_next = 0.0; _auto_up = false


## By itself, to where it was sent (goto: Adrian, 18 Dec 2026): turned to it, full ahead and slowing as it comes,
## always at least AUTO_GROUND over the ground and AUTO_TREES over the trees on its way ahead (the highest of them,
## climbing first where they rise: slower ahead while it is under that); there, hovering over the place at that
## height. Dropped, its rotors start by themselves; set down, it rises. True when it is there, still.
func step_auto(dt: float) -> bool:
	if state == CRASHED or goto == null:
		return false
	strafe = 0
	var to := Vector2(goto.x - x, goto.y - y)
	var far := to.length()
	var way := to / far if far > 0.1 else Vector2(sin(hdg), cos(hdg))
	_auto_clock += dt
	if _auto_next <= _auto_clock or auto_z == 0.0:
		_auto_next = _auto_clock + AUTO_EVERY
		auto_z = _safe_height(way, far)
	if falling:                         # (dropped: its rotors on in time to stop it at its safe height, not lower)
		_fall(dt, spinning <= 0.0 and z - auto_z <= vz * vz / (2.0 * 0.8 * Q_BRAKE) + maxf(-vz, 0.0) * Q_SPIN)
		return false
	var off := wrapf(atan2(way.x, way.y) - hdg, -PI, PI) if far > AUTO_THERE else 0.0
	var v_want := minf(top_speed(), sqrt(2.0 * Q_DEC * 0.5 * maxf(far - AUTO_THERE * 0.5, 0.0)))
	v_want *= clampf(cos(off), 0.0, 1.0) * clampf(1.0 - (auto_z - 1.0 - z) / 5.0, 0.0, 1.0)   # (under: up first)
	throttle = sqrt(v_want / top_speed())
	_controls(dt, 0, false)
	var up := clampf(auto_z - z, -down_speed(), up_speed())
	if state == GROUND:
		up = up_speed()
	_move(dt, clampf(off * Q_YAW_PER, -Q_YAW, Q_YAW), up)
	_auto_up = _auto_up or (z >= auto_z - 3.0 and not braking)
	if state == AIR and _auto_up:
		auto_least = minf(auto_least, agl())
	return far <= AUTO_THERE and v < 0.5 and absf(z - auto_z) < 3.0


## The height its autopilot keeps: AUTO_GROUND over the highest ground, AUTO_TREES over the tallest tree, along its
## way ahead (AUTO_LOOK, as far as the place) and under it.
func _safe_height(way: Vector2, far: float) -> float:
	var need := 0.0
	var tr := scene.trees
	var trees_ok: bool = tr != null and tr.ready()
	var tallest := -INF
	for d: float in (AUTO_LOOK_SPRINT if sprint else AUTO_LOOK):
		var a := minf(d, far)
		var px := x + way.x * a
		var py := y + way.y * a
		need = maxf(need, scene.surface_at(px, py) + AUTO_GROUND)
		if trees_ok:
			for id in tr.near(px, py, AUTO_NEAR):
				var t := tr.tree(id)
				var top: float = tr.foot(id, t) + t[2]
				need = maxf(need, top + AUTO_TREES)
				if d == 0.0 and Vector2(t[0] - x, t[1] - y).length() < t[3] + 5.0:   # (its crown within 5 m)
					tallest = maxf(tallest, top)
		if d >= far:
			break
	if tallest > -INF and _auto_up:
		auto_least_trees = minf(auto_least_trees, z - tallest)
	return need


## Diving, its arms folded: the air's drag against its way (its way across lost as falling at Q_FALL_VT would; down,
## nose first, Q_DIVE_VT at most); its rotors
## started when asked (start), or by themselves when the ground comes so near that, started now, they would stop it
## Q_HOVER_AT over it (braking at 0.8 of Q_BRAKE, to be safe; the ground the higher of here and where it goes in
## the next 3 s); once started, Q_SPIN later its fall stopped (_move: braking). Meeting the ground first, broken.
func _fall(dt: float, start: bool) -> void:
	if spinning <= 0.0:
		var g := maxf(scene.surface_at(x, y), scene.surface_at(x + sin(hdg) * v * 3.0, y + cos(hdg) * v * 3.0))
		var need := Q_HOVER_AT + vz * vz / (2.0 * 0.8 * Q_BRAKE) + maxf(-vz, 0.0) * Q_SPIN
		if _restart:
			start = true
			_restart = false
		if start or z - g - GEAR_M <= need:
			spinning = Q_SPIN
			_auto = not start
			said.emit("The quadcopter's arms unfolded, its rotors on%s: its dive stopped." % ("" if start else " by themselves"), false)
	else:
		spinning -= dt
		if spinning <= 0.0:
			spinning = 0.0
			falling = false
			braking = true
	var k := GRAV / (Q_FALL_VT * Q_FALL_VT)    # (the drag's deceleration, per (m/s)2: across, its side to the air;
	var k_down := GRAV / (Q_DIVE_VT * Q_DIVE_VT)   # down, nose first; its arms unfolded once its rotors start)
	if spinning > 0.0:
		k_down = k
	v = maxf(0.0, v - k * v * v * dt)
	vz += (-GRAV + (k_down if vz < 0.0 else -k) * vz * vz) * dt
	vset = v
	yaw_rate = 0.0
	path = 0.0
	_toss += dt
	var t := _toss + _toss_at
	var free := 1.0 if spinning <= 0.0 else 0.0           # (its rotors starting: no more tossed, coming level)
	var fast := clampf(-vz / Q_DIVE_VT, 0.0, 1.0)
	var calm := smoothstep(0.0, 1.2, _toss)               # (the toss coming on as it drops away)
	var want_bank: float = free * calm * Q_TOSS[0] * (0.6 * sin(2.1 * t) + 0.4 * sin(5.3 * t + 1.7))
	var want_pitch: float = free * (-lerpf(Q_STOOP[0], Q_STOOP[1], fast) * smoothstep(0.0, 0.8, _toss)
			+ calm * Q_TOSS[1] * (0.6 * sin(1.7 * t + 0.4) + 0.4 * sin(4.4 * t + 2.9)))
	var ease := minf(1.0, dt / (0.15 if spinning <= 0.0 else Q_LEVEL_SPIN))
	bank += (want_bank - bank) * ease
	pitch += (want_pitch - pitch) * ease
	hdg = fposmod(hdg + free * calm * Q_TOSS[2] * sin(0.9 * t + 0.6) * dt, TAU)   # (turned a little by the air)
	var gust := free * calm * Q_GUST * Vector2(sin(0.7 * t + 2.0), sin(0.53 * t + 4.1))
	x += gust.x * dt; y += gust.y * dt                    # (the wind pushing it across)
	_advance_quad(dt)


func _controls(dt: float, c_throttle: int, c_brake: bool) -> float:   # the push ahead, the battery
	throttle = clampf(throttle + c_throttle * dt / Q_THROTTLE_S, 0.0, 1.0)
	if not endless:
		fuel = maxf(0.0, fuel - draining() / 60.0 * dt)
	if fuel < Q_LOW and not _low_said and state == AIR:
		_low_said = true
		said.emit("The quadcopter's battery at %d%%: time to bring it back to the glider." % roundi(Q_LOW), false)
	brake = c_brake
	return power()


func _move(dt: float, turn_want: float, vz_want: float) -> void:
	if fuel <= 0.0:                     # empty: nothing ahead, down where it is (eased over the ground)
		turn_want = 0.0
		vz_want = -Q_DOWN
		throttle = 0.0
	if state == GROUND:
		v = 0.0; vz = 0.0; yaw_rate = 0.0; bank = 0.0; pitch = 0.0; path = 0.0
		z = scene.surface_at(x, y) + GEAR_M
		if vz_want > 0.3 and fuel > 0.0:
			state = AIR
			flights += 1
		return
	var want := 0.0 if brake else power() * power() * top_speed()   # (a quarter ahead: 1 m/s; a half: 4.5)
	var acc := -Q_STOP if brake else clampf((want - v) / Q_TAU, -Q_DEC, Q_ACC_SPRINT if sprint else Q_ACC)
	if absf(want - v) < 0.02 and not brake:
		acc = (want - v) / maxf(dt, 1e-3)
	v = maxf(0.0, v + acc * dt)
	vset = v
	side += (strafe * Q_V_SIDE - side) * minf(1.0, dt / Q_TAU)   # (sideways: as ahead, gently)
	if absf(side) < 0.01 and strafe == 0:
		side = 0.0
	yaw_rate += (turn_want - yaw_rate) * minf(1.0, dt / Q_YAW_TAU)
	hdg = fposmod(hdg + yaw_rate * dt, TAU)
	var room := clampf((Q_CEILING[1] - z) / (Q_CEILING[1] - Q_CEILING[0]), 0.0, 1.0)
	vz_want = minf(vz_want, up_speed() * room)
	var over := z - scene.surface_at(x, y) - GEAR_M
	if over < Q_EASE[0]:
		vz_want = maxf(vz_want, -lerpf(Q_EASE[1], down_speed(), clampf(over / Q_EASE[0], 0.0, 1.0)))
	if braking:                         # (its fall being stopped: at most Q_BRAKE; by themselves, so as to stop
		var most := Q_BRAKE             # Q_HOVER_AT over the ground; then flown as ever)
		if _auto and vz_want == 0.0 and vz < 0.0 and over > Q_HOVER_AT:
			most = minf(Q_BRAKE, vz * vz / (2.0 * (over - Q_HOVER_AT)))
		vz += clampf(vz_want - vz, -most * dt, most * dt)
		if absf(vz_want - vz) < 0.3:
			braking = false
			if vz_want == 0.0:
				said.emit("The quadcopter hovering, %d m over the ground." % roundi(over), false)
	else:
		vz += (vz_want - vz) * minf(1.0, dt / Q_VZ_TAU)
	var lv := minf(1.0, dt / Q_LEVEL_SPIN)   # (its camera's gimbal holds the view level; after a dive, coming level)
	bank -= bank * lv; pitch -= pitch * lv; path = 0.0
	if absf(bank) + absf(pitch) < 1e-4:
		bank = 0.0; pitch = 0.0
	_advance_quad(dt)


# moved (off a tree, as it bounces: its knock); where it meets a tree, bounced off; where it meets the ground, set
# down or broken on it
func _advance_quad(dt: float) -> void:
	x += (sin(hdg) * v + cos(hdg) * side + knock.x) * dt
	y += (cos(hdg) * v - sin(hdg) * side + knock.y) * dt
	z += (vz + knock.z) * dt
	knock *= exp(-dt / Q_KNOCK_TAU)
	time_air += dt
	dist += v * dt
	top = maxf(top, z)
	_touch_trees()
	var g := scene.surface_at(x, y)
	if z > g + GEAR_M:
		return
	var sl := scene.slope_at(x, y)
	var into := maxf(0.0, (sl.x * sin(hdg) + sl.y * cos(hdg)) * v)    # its speed into a slope rising ahead
	z = g + GEAR_M
	if falling:
		_crash("the quadcopter fell to the ground at %d km/h, its rotors %s" % [roundi(sqrt(v * v + vz * vz) * KMH),
				"starting" if spinning > 0.0 else "folded"])
	elif v > Q_LAND_V and into > 0.5:
		_crash("the quadcopter flew into the slope at %d km/h" % roundi(v * KMH))
	elif -vz > Q_LAND_SINK + 0.3:
		_crash("the quadcopter came down at %.1f m/s" % -vz)
	elif v > Q_LAND_V:
		_crash("the quadcopter met the ground at %d km/h" % roundi(v * KMH))
	elif sl.z > Q_LAND_SLOPE:
		_crash("the slope is too steep for the quadcopter (%d degrees)" % roundi(sl.z))
	else:
		state = GROUND
		vz = 0.0; v = 0.0; side = 0.0; yaw_rate = 0.0; knock = Vector3.ZERO
		if fuel > 0.0:
			said.emit("The quadcopter set down (battery %d%%). Space: up again." % roundi(fuel), false)


func _crash(reason: String) -> void:
	if UNBREAKABLE:                     # set down where it hit, whole; ↑ takes it up again
		state = GROUND
		v = 0.0; vz = 0.0; yaw_rate = 0.0; throttle = 0.0; knock = Vector3.ZERO
		falling = false; spinning = 0.0; braking = false; _auto = false
		said.emit("The quadcopter hit the ground: %s. Unbroken (the drones cannot break, for now). Space: up again." % reason.trim_prefix("the quadcopter "), false)
		return
	state = CRASHED
	why = reason
	v = 0.0; vz = 0.0; throttle = 0.0
	falling = false; spinning = 0.0; braking = false


## Among the trees: pushed out of any it has flown into; its way into it turned back, gently (Q_BOUNCE of it, at
## least Q_KNOCK_MIN), its way along it kept (it slides off a crown met aslant); the speed it is flown at taken down
## to what is left of it ahead, its rise or sink into the tree stopped (its rotors push on from there: still flown
## into the tree, it meets it again, slower, and bounces off again).
func _touch_trees() -> void:
	for met in scene.trees.touching(Vector3(x, y, z), Q_RADIUS):
		var n := Vector3(met.x, met.y, met.z)
		x += n.x * met.w
		y += n.y * met.w
		z += n.z * met.w
		var ahead := Vector3(sin(hdg), cos(hdg), 0.0)
		var way := ahead * v + Vector3(0.0, 0.0, vz) + knock
		var into := way.dot(n)
		if into >= 0.0:
			continue                    # (already on its way out)
		hit = Vector2(-into, maxf(Q_BOUNCE * -into, Q_KNOCK_MIN))
		way += n * (hit.y - into)
		v = clampf(way.dot(ahead), 0.0, v)
		vset = v
		if vz * n.z < 0.0:
			vz *= 1.0 - n.z * n.z
		knock = way - ahead * v - Vector3(0.0, 0.0, vz)
		trees_hit += 1
		if -into > 2.0 and time_air - _hit_said > 3.0:
			_hit_said = time_air
			said.emit("The quadcopter bounced off a tree at %d km/h. Unbroken (the drones cannot break, for now)." % roundi(-into * KMH), false)
