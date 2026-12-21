extends RefCounted
## The motor glider and how it flies, in real metres in a scene (scene_data.gd).
## Two ways to fly it. By the keys (step): the nose sets a speed; the glider goes to it trading height for speed and
## back (its energy is kept). By the mouse (step_aim, as War Thunder's instructor): it banks and climbs or dives
## towards where the aim points, as steeply as its speed allows, never into a stall nor past its never-exceed. In
## still air it sinks by its polar, more in a turn, more with the airbrakes; the engine adds climb while there is
## fuel; the air's own rise and fall (the scene's) is added. It takes off from the strip and lands on any ground flat
## enough.

signal said(text: String, keep: bool)      # something to tell the player (keep: until the next thing is said)

const SceneData := preload("res://scripts/scene_data.gd")

const GRAV := 9.81
const KMH := 3.6
const POLAR_A := 1.543e-5           # the sink (m/s) in still air: A v^3 + n^2 B / v, n the turn's load
const POLAR_B := 11.22              # (best glide 1:38 at 105 km/h, least sink 0.67 m/s at 80 km/h)
const V_STALL := 18.0               # m/s: it stalls under 65 km/h,
const V_NE := 61.0                  # never over 220,
const V_LIFT := 21.5                # leaves the ground at 77
const BRAKE_A := 6.5                # the airbrakes out: this many times the form drag (1:12 at 95 km/h)
const ENG_CLIMB := 15.0             # m/s: the engine at full throttle, as a climb (about 14 net: a powered drone's,
                                    # Adrian, 10 Dec: "make the engine stronger"; a motor glider's was 5)
const FUEL_L := 20.0                # litres in the tank
const FUEL_FULL_MIN := 60.0         # minutes of full throttle they last
const ENG_ACC := 4.5                # m/s2 on the ground: the engine's push,
const ROLL_DRAG := 0.35             # the wheel's drag,
const WHEEL_BRAKE := 2.8            # the brake,
const ROUGH_DRAG := 0.7             # the rough ground off the strip
const BANK_MAX := deg_to_rad(50.0)
const BANK_RATE := deg_to_rad(45.0)
# flown by the mouse (step_aim)
const AIM_BANK_MAX := deg_to_rad(60.0)
const AIM_BANK_PER := 2.0           # degrees of bank for each degree the aim is off the heading
# the roll and the path come and go smoothly (Adrian: "too choppy, the plane moves too abruptly"): each eases
# towards what is asked (so many seconds to close the gap), no faster than a rate, and that rate itself gathers
# and falls away no faster than an acceleration (never a jolt)
const AIM_ROLL_TAU := 0.5           # s
const AIM_ROLL_RATE := deg_to_rad(45.0)   # a second
const AIM_ROLL_ACC := deg_to_rad(120.0)   # a second, a second
const AIM_PATH_TAU := 0.6
const AIM_PATH_RATE := deg_to_rad(20.0)
const AIM_PATH_ACC := deg_to_rad(60.0)
const AIM_PATH_MAX := deg_to_rad(60.0)    # the path at most so steep, up or down
const AIM_SPEED_K := 0.05           # rad of path for each m/s the speed is from the stall's (or the never-exceed's) margin
const AIM_SPARE := 3.0              # m/s: that margin
const GEAR_M := 0.7                 # m: the glider above the ground when it stands on its wheel
# a touchdown holds within these
const LAND_SINK := 3.5              # m/s onto the ground
const LAND_BANK := deg_to_rad(15.0)
const LAND_V := 40.0                # m/s
const LAND_SLOPE := 9.0             # degrees
const ROLL_SLOPE := 14.0            # degrees: steeper than this it cannot roll

enum {GROUND, AIR, CRASHED}
const LIFT_STEP := 500.0            # m: PgUp, PgDn (E, Q), for debugging (Adrian, 10 Dec: "PgUp and PgDn only for
                                    # debug, to set it at the height I want"): it is taken so much higher, lower,
const LIFT_LOW := 200.0             # never to less than this over the ground under it,
const LIFT_TOP := 10000.0           # nor over this (m above the sea); then it flies free again, as an airplane
const LIFT_TAU := 1.0               # s: on its way there, the gap closed no faster than this,
const LIFT_RATE := 150.0            # m/s: up or down at most (a hand from outside the flight: any height in
const LIFT_ACC := 40.0              # m/s2: seconds, not a climb), its way eased in and out
const FLOOR_OVER := 150.0          # m: the mother kept at least so high over the fog's top (floor_at): she never
                                    # goes into it (Adrian, 12 Dec: "it will not go down under the fog, that's right";
                                    # the bible: "locked above the fog as a rule", `SAFETY LOCK · ALTITUDE
                                    # FLOOR`; its MANUAL OVERRIDE, near the end, not yet)
const UNBREAKABLE := true           # (Adrian, 9 Dec: "make the drones indestructible for now"): what would break it
                                    # only stops it on the ground

var engine_off := false             # I: its engine stopped by hand (Adrian, 18 Dec 2026: "stop the engine with I whenever
                                    # you want"): a glider till I again
var scene: SceneData
var x := 0.0
var y := 0.0
var z := 0.0
var hdg := 0.0                      # radians from the north, clockwise
var bank := 0.0                     # radians, to the right
var pitch := 0.0
var path := 0.0                     # radians: its path's angle, up from the level
var v := 0.0                        # m/s along its path
var vz := 0.0                       # m/s up
var vset := 29.0                    # the speed the nose is set to
var throttle := 0.0
var fuel := FUEL_L
var brake := false
var state := GROUND
var why := ""                       # why it crashed
var air := Vector3.ZERO             # the air's rise where it is (scene.air_at)
var goto: Variant = null            # where a click on the map sent it, flown by itself (main.gd): the scene's x, y,
                                    # z; null: flown by hand
var time_air := 0.0                 # s in the air
var top := 0.0                      # the highest it has been
var dist := 0.0                     # m flown
var flights := 0
var air_start := Vector4(0.0, 0.0, 700.0, 225.0)   # where "in the air" starts: x, y (m), above the ground (m),
                                                    # heading (degrees); main.gd sets it
var start_alt := 0.0                # m above the sea: "in the air" starts so high (0: at air_start's height)
var lift_to := -1.0                 # m above the sea: where the debug hand (PgUp, PgDn) is taking it, level (below 0:
                                    # none: it flies free, its height its own, as an airplane's)
var floor_at := Callable()          # (x, y) -> m above the sea: the fog's top there (the game's mother: cockpit.gd's
                                    # fog_top_at); not set (the quadcopter, the trials): no floor but the ground
var _on_floor := false              # held up on it now (said once each time)
var _lift := 0.0                    # m/s: its way up or down there
var _roll_key := 0                  # the arrow held, and whether the bank has stopped level under it
var _roll_stop := false
var _lifted := 0.0                  # s since it left the ground
var _roll_rate := 0.0               # rad/s: the bank's way, flown by the mouse (smooth: AIM_ROLL_*)
var _path_rate := 0.0               # rad/s: the path's
# What it flies by (the Mother's own constants; wing.gd, the fixed-wing drone, sets its own in its _init)
var v_stall := V_STALL
var v_ne := V_NE
var eng_climb := ENG_CLIMB
var bank_max := BANK_MAX            # (by the keys)
var bank_rate := BANK_RATE
var aim_bank_max := AIM_BANK_MAX    # (by the mouse)
var aim_bank_per := AIM_BANK_PER
var roll_k := [AIM_ROLL_TAU, AIM_ROLL_RATE, AIM_ROLL_ACC]
var path_k := [AIM_PATH_TAU, AIM_PATH_RATE, AIM_PATH_ACC, AIM_PATH_MAX]


func _init(s: SceneData) -> void:
	scene = s


static func sink_at(speed: float, load := 1.0, brakes := false) -> float:
	return POLAR_A * speed * speed * speed * (BRAKE_A if brakes else 1.0) + load * load * POLAR_B / speed


func _sink(speed: float, load: float, brakes: bool) -> float:   # its sink in still air (wing.gd: its own polar)
	return sink_at(speed, load, brakes)


func power() -> float:
	return throttle if fuel > 0.0 and not engine_off else 0.0


func kind() -> String:              # what flies: "glider" (quad.gd: "quad")
	return "glider"


func touches_trees() -> bool:       # the trees in its way (trees.gd): the quadcopter's, not the glider's (it flies
	return false                    # over them)


## Its velocity (m/s: east, north, up).
func velocity() -> Vector3:
	var level := sqrt(maxf(v * v - vz * vz, 0.0))   # (v along its path)
	return Vector3(level * sin(hdg), level * cos(hdg), vz)


func fuel_share() -> float:         # the tank (the mother: its battery) as a share of full
	return fuel / FUEL_L


func agl() -> float:
	return maxf(0.0, z - scene.surface_at(x, y) - GEAR_M)


## Back to the strip's end, the tank full; or (in_air, or no strip) in the air at air_start, the engine off.
func reset(in_air := false) -> void:
	bank = 0.0; pitch = 0.0; path = 0.0; vz = 0.0; throttle = 0.0; fuel = FUEL_L; brake = false; why = ""
	time_air = 0.0; dist = 0.0; flights = 0; _roll_key = 0; _roll_stop = false; _lifted = 99.0
	_roll_rate = 0.0; _path_rate = 0.0; lift_to = -1.0; _lift = 0.0
	if not scene.strip.is_empty() and not in_air:
		var h := deg_to_rad(scene.strip.heading)
		var k: float = scene.strip.length / 2.0 - 60.0
		x = scene.strip.x + k * sin(h)
		y = scene.strip.y + k * cos(h)
		hdg = fposmod(h + PI, TAU)
		v = 0.0
		state = GROUND
		z = scene.surface_at(x, y) + GEAR_M
		said.emit("On the strip. Hold W: the throttle up; it lifts off by itself at 77 km/h. V: fly with the mouse.", false)
	else:
		x = air_start.x; y = air_start.y; z = scene.surface_at(x, y) + air_start.z
		hdg = deg_to_rad(air_start.w)
		v = 29.0; vset = 29.0
		state = AIR
		flights = 1
		if start_alt > 0.0:
			z = maxf(start_alt, scene.surface_at(x, y) + LIFT_LOW)
			said.emit("In the air at %d m, the engine off, gliding: its height yours. W: the engine; V: fly with the mouse." % roundi(z), false)
		else:
			said.emit("In the air before the wall, the engine off. V: fly with the mouse; or ← → bank it, ↑ ↓ the speed.", false)
	top = z
	air = scene.air_at(x, y, z)


## For debugging (PgUp, PgDn): taken to a height (m above the sea; kept within LIFT_LOW over the ground under it and
## LIFT_TOP), level, in seconds, by a hand from outside the flight; there, it flies free again, its speed kept.
func lift(alt: float) -> void:
	lift_to = clampf(alt, maxf(scene.surface_at(x, y) + LIFT_LOW, floor_z()), LIFT_TOP)


## The lowest it may fly here (m above the sea): FLOOR_OVER over the fog's top; no floor: -INF.
func floor_z() -> float:
	return floor_at.call(x, y) + FLOOR_OVER if floor_at.is_valid() else -INF


func lifting() -> bool:
	return lift_to >= 0.0 and state == AIR


func _lift_step(dt: float) -> float:   # its way up or down there (never so fast it overshoots); there: let go
	var gap := maxf(lift_to, scene.surface_at(x, y) + LIFT_LOW) - z
	var most := minf(LIFT_RATE, sqrt(1.6 * LIFT_ACC * absf(gap)))
	_lift = move_toward(_lift, clampf(gap / LIFT_TAU, -most, most), LIFT_ACC * dt)
	if absf(gap) < 0.5 and absf(_lift) < 0.5:
		lift_to = -1.0
		_lift = 0.0
		_path_rate = 0.0
		return 0.0
	return _lift


func _crash(reason: String) -> void:
	if UNBREAKABLE:                     # stopped where it is, on the ground, whole
		state = GROUND
		v = 0.0; vz = 0.0; throttle = 0.0; bank = 0.0; path = 0.0
		z = scene.surface_at(x, y) + GEAR_M
		said.emit("Hit the ground: %s. Unbroken (the drones cannot break, for now). Shift+R: back in the air; R: to the start." % reason, true)
		return
	state = CRASHED
	why = reason
	v = 0.0; vz = 0.0; throttle = 0.0
	said.emit("Crashed: %s. R: back to the start." % reason, true)


## A step of dt seconds. The controls: throttle (-1, 0, 1: down, up), turn (-1, 0, 1: the left, the right arrow),
## nose (-1: up, slower; 1: down, faster), brake (the airbrakes; on the ground the wheel brake).
func step(dt: float, c_throttle: int, c_turn: int, c_nose: int, c_brake: bool) -> void:
	if state == CRASHED:
		return
	var pw := _controls(dt, c_throttle, c_brake)
	_roll_rate = 0.0; _path_rate = 0.0  # (by the keys: taken by the mouse again, it starts from still)
	if state == GROUND:
		_roll(dt, pw, c_turn)
	else:
		_fly(dt, pw, c_turn, c_nose)


## A step flown by the mouse: towards the aim (aim_hdg radians from the north, aim_path up from the level); on the
## ground the rudder steers to it. The throttle and the brake as in step().
func step_aim(dt: float, c_throttle: int, aim_hdg: float, aim_path: float, c_brake: bool) -> void:
	if state == CRASHED:
		return
	var pw := _controls(dt, c_throttle, c_brake)
	if state == GROUND:
		_roll(dt, pw, clampf(wrapf(aim_hdg - hdg, -PI, PI) / 0.15, -1.0, 1.0))
	else:
		_fly_aim(dt, pw, aim_hdg, aim_path)


func _controls(dt: float, c_throttle: int, c_brake: bool) -> float:   # the throttle, the fuel, the brake: the power
	throttle = clampf(throttle + c_throttle * dt / 1.2, 0.0, 1.0)
	var had := fuel > 0.0
	var pw := power()
	fuel = maxf(0.0, fuel - pw * FUEL_L / (FUEL_FULL_MIN * 60.0) * dt)
	if had and fuel <= 0.0:
		said.emit("The tank is empty: from here on it is a glider.", false)
	brake = c_brake
	return pw


# rolling: the engine's push against the wheel's drag, the brake, the slope under it; steered with the rudder
func _roll(dt: float, pw: float, c_turn: float) -> void:
	var sl := scene.slope_at(x, y)
	var up := sl.x * sin(hdg) + sl.y * cos(hdg)
	var strip := scene.on_strip(x, y, 5.0)
	var a := pw * ENG_ACC - GRAV * up - 0.0009 * v * v
	if v > 0.05 or a > ROLL_DRAG:
		a -= ROLL_DRAG + (WHEEL_BRAKE if brake else 0.0) + (0.0 if strip else ROUGH_DRAG)
	else:
		a = 0.0
	var was := v
	v = maxf(0.0, v + a * dt)
	hdg = fposmod(hdg + c_turn * deg_to_rad(16.0) * clampf(v / 6.0, 0.0, 1.0) * dt, TAU)
	x += sin(hdg) * v * dt
	y += cos(hdg) * v * dt
	z = scene.surface_at(x, y) + GEAR_M
	vz = 0.0; bank = 0.0; pitch = atan(up); path = 0.0
	air = scene.air_at(x, y, z)
	if sl.z > ROLL_SLOPE and UNBREAKABLE:   # (too steep to roll on: it stays where it is)
		v = 0.0
		return
	if sl.z > ROLL_SLOPE and v > 8.0:
		_crash("the ground is too steep to roll on")
		return
	if was > 0.5 and v <= 0.5 and pw < 0.05 and flights > 0:
		var where := "Landed on the strip"
		if scene.strip.is_empty():
			where = "Landed"
		elif not strip:
			var d := 0.0 if scene.strip.is_empty() else Vector2(x - scene.strip.x, y - scene.strip.y).length()
			where = "Landed out, %.1f km from the strip" % (d / 1000.0)
		said.emit("%s: %s in the air, the highest %d m, %.1f km flown, %.1f L of fuel used." % [
				where, fmt_time(time_air), roundi(top), dist / 1000.0, FUEL_L - fuel], true)
	if v >= V_LIFT and pw > 0.3:        # it flies (and holds the speed it left the ground at: its best climb)
		state = AIR
		vset = v
		flights += 1
		_lifted = 0.0
		_path_rate = AIM_PATH_RATE      # (flown by the mouse: the nose pulled up as it leaves, off the ground at once)
		said.emit("Airborne. ← → bank it: it stays banked and circles; the other arrow levels it. X cuts the engine.", false)


func _fly(dt: float, pw: float, c_turn: int, c_nose: int) -> void:
	# the bank stays where it is left (a circle is flown hands off); an arrow rolls it, and on the way across it
	# stops level: let the arrow go and press again to roll on
	if c_turn != 0:
		if c_turn != _roll_key:
			_roll_key = c_turn
			_roll_stop = false
		if not _roll_stop:
			var was := bank
			bank = clampf(bank + c_turn * bank_rate * dt, -bank_max, bank_max)
			if was * c_turn < 0.0 and bank * c_turn >= 0.0:
				bank = 0.0
				_roll_stop = true
	else:
		_roll_key = 0
		_roll_stop = false
		if absf(bank) < deg_to_rad(4.0):
			bank = 0.0
	var n := 1.0 / cos(bank)
	var vmin := v_stall * sqrt(n) * 1.04
	# the nose sets a speed; the glider goes to it, trading height for speed and back
	vset = clampf(vset + c_nose * 9.0 * dt, v_stall * 1.06, v_ne)
	var acc := clampf((maxf(vset, vmin) - v) / 1.8, -3.5, 3.5)
	air = scene.air_at(x, y, z)
	var energy := -_sink(v, n, brake) + pw * eng_climb + air.x + air.y + air.z   # m/s of height, were the speed held
	vz = energy - v * acc / GRAV
	v += acc * dt
	hdg = fposmod(hdg + GRAV * tan(bank) / v * dt, TAU)
	var vh := sqrt(maxf(v * v - vz * vz, 0.25 * v * v))
	path = atan2(vz, vh)
	if lift_to >= 0.0:                  # (the debug hand taking it up or down: level, its speed as set)
		vz = _lift_step(dt)
		vh = v
		path = 0.0
	pitch += (path + 0.09 * clampf((30.0 - v) / 12.0, -0.5, 1.0) - pitch) * minf(1.0, 4.0 * dt)
	_advance(dt, vh)


# flown by the mouse: banked towards the aim, as steeply as the speed allows without a stall (level when the aim is
# ahead); the path towards the aim's angle, but never so steep up that the speed falls to the stall's (with
# AIM_SPARE to spare), nor so steep down that it passes the never-exceed's: about the angle that holds the speed,
# more or less by how far the speed is from either
func _fly_aim(dt: float, pw: float, aim_hdg: float, aim_path: float) -> void:
	air = scene.air_at(x, y, z)
	var n_most := maxf(1.0, pow(v / (1.04 * 1.06 * v_stall), 2.0))
	var steepest := minf(aim_bank_max, acos(1.0 / n_most))
	var off := wrapf(aim_hdg - hdg, -PI, PI)
	bank = _ease(bank, clampf(off * aim_bank_per, -steepest, steepest), "_roll_rate", roll_k[0], roll_k[1],
			roll_k[2], dt)
	bank = clampf(bank, -aim_bank_max, aim_bank_max)
	var n := 1.0 / cos(bank)
	var vmin := v_stall * sqrt(n) * 1.04
	var brakes := brake
	if aim_path < 0.0:                  # (aimed down: near its never-exceed the engine eases off and the airbrakes
		pw *= clampf((v_ne - AIM_SPARE - v) / 12.0, 0.0, 1.0)   # come out by themselves, so it goes down however
		brakes = brakes or v > v_ne - 2.0 * AIM_SPARE           # strong its engine: Adrian, "it won't let me down")
	var energy := -_sink(v, n, brakes) + pw * eng_climb + air.x + air.y + air.z   # m/s of height, were the speed held
	var hold := asin(clampf(energy / v, -1.0, 1.0))
	var most := minf(path_k[3], hold + AIM_SPEED_K * (v - (vmin + AIM_SPARE)))
	var least := maxf(-path_k[3], hold + AIM_SPEED_K * (v - (v_ne - AIM_SPARE)))
	var want := clampf(aim_path, least, maxf(most, least))
	if _lifted < 3.0 or (_lifted < 20.0 and agl() < 30.0):
		want = maxf(want, deg_to_rad(6.0))          # (just off the ground: up to 30 m over it, not back onto it)
	if lift_to >= 0.0:
		want = 0.0                      # (the debug hand taking it up or down: level, the aim only turns it)
	path = _ease(path, want, "_path_rate", path_k[0], path_k[1], path_k[2], dt)
	vz = v * sin(path)
	if lift_to >= 0.0:                  # (up or down there, its speed kept)
		vz = _lift_step(dt)
	else:
		v = clampf(v + GRAV * (energy - vz) / v * dt, v_stall, v_ne)
	vset = v
	hdg = fposmod(hdg + GRAV * tan(bank) / v * dt, TAU)
	var vh := v * cos(path)
	pitch += (path + 0.09 * clampf((30.0 - v) / 12.0, -0.5, 1.0) - pitch) * minf(1.0, 4.0 * dt)
	_advance(dt, vh)


# a value eased towards what is asked: its rate (kept in the field named) as the gap asks (closed in tau seconds),
# no faster than most, gathering or falling away no faster than acc
func _ease(now: float, want: float, rate_field: String, tau: float, most: float, acc: float, dt: float) -> float:
	var rate: float = get(rate_field)
	rate = move_toward(rate, clampf((want - now) / tau, -most, most), acc * dt)
	set(rate_field, rate)
	return now + rate * dt


# moved along its path; where it meets the ground, a landing or a crash
func _advance(dt: float, vh: float) -> void:
	x += sin(hdg) * vh * dt
	y += cos(hdg) * vh * dt
	z += vz * dt
	time_air += dt
	_lifted += dt
	dist += vh * dt
	top = maxf(top, z)
	var f := floor_z() if state == AIR else -INF
	if z < f:                           # the fog under it: held over it, level (it may climb, not sink)
		z = f
		vz = maxf(vz, 0.0)
		path = maxf(path, 0.0)
		pitch = maxf(pitch, 0.0)
		_path_rate = maxf(_path_rate, 0.0)
		if not _on_floor:
			said.emit("SAFETY LOCK · ALTITUDE FLOOR: the mother stays over the sea of clouds, %d m over its top. Only the quadcopters go in." % roundi(FLOOR_OVER), false)
		_on_floor = true
	elif z > f + 30.0:
		_on_floor = false
	var g := scene.surface_at(x, y)
	if z > g + GEAR_M:
		return
	# it meets the ground: a landing when gentle, level, slow and on ground flat enough
	var sl := scene.slope_at(x, y)
	var onto := -(vz - (sl.x * sin(hdg) + sl.y * cos(hdg)) * vh)
	z = g + GEAR_M
	if _lifted < 2.0 and onto < 1.0 and absf(bank) < LAND_BANK:
		return                          # (just off the ground, its wheel brushing it: not a landing)
	if onto > LAND_SINK:
		_crash("it met the ground at %d m/s" % roundi(onto))
	elif absf(bank) > LAND_BANK:
		_crash("a wing touched the ground first")
	elif v > LAND_V:
		_crash("too fast to land (%d km/h)" % roundi(v * KMH))
	elif sl.z > LAND_SLOPE:
		_crash("the slope is too steep to land on (%d degrees)" % roundi(sl.z))
	else:
		state = GROUND
		vz = 0.0; bank = 0.0; v = vh
		said.emit("Touchdown at %d km/h%s. Space: the wheel brake." % [
				roundi(v * KMH), ", on the strip" if scene.on_strip(x, y, 5.0) else ""], false)


## The glider's forward, right and up in the world (east, north, up).
func axes() -> Array[Vector3]:
	var fw := Vector3(sin(hdg) * cos(pitch), cos(hdg) * cos(pitch), sin(pitch))
	var r0 := Vector3(cos(hdg), -sin(hdg), 0.0)
	var u0 := r0.cross(fw)
	return [fw, r0 * cos(bank) - u0 * sin(bank), u0 * cos(bank) + r0 * sin(bank)]


static func fmt_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := int(fmod(t, 60.0))
	return ("%d min %02d s" % [m, s]) if m > 0 else ("%d s" % s)
