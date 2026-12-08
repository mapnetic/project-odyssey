extends "res://scripts/glider.gd"
## The mother probe (Adrian, 8 Dec 2026: a balloon and propellers, slow and lasting; fast drones launched from it
## later): a small airship of today's techniques. A helium envelope holds it up for nothing; an air bag inside it
## (a ballonet, as Phoenix and JPL's Venus aerobot have) is pumped full to make it heavier and sink, emptied to rise,
## and held trimmed to float level. Two propellers on swivels push it ahead (up to 60 km/h), back a little, turn it
## round where it stands and hold it still against nothing (the air is still: no wind yet). Solar cells on the
## envelope charge its battery; the propellers spend it, the more the faster. It sets down anywhere flat enough,
## gently (its own autopilot eases the last metres); it does not live through flying into a slope.
## It is flown as the glider is (the same fields, the same steps): by the keys (step: W S the propellers, ← → turn,
## ↑ ↓ up and down, Space stop) or by the mouse (step_aim: it turns to the aim; the aim up or down, it rises or
## sinks, level, it holds its height; W S the propellers).

const M_V_AHEAD := 16.7             # m/s: full ahead, 60 km/h
const M_ACC := 1.0                  # m/s2: the propellers' push at most, ahead,
const M_DEC := 1.5                  # back to a slower speed (they reverse: it holds still where they are off),
const M_STOP := 3.0                 # and Space: reversed hard, to a stop
const M_TAU := 2.5                  # s: how slowly the speed comes to the propellers' (its mass, the air's)
const M_YAW := deg_to_rad(25.0)     # a second: the quickest turn (the propellers swivelled against each other)
const M_YAW_TAU := 0.6              # s: how slowly the turn comes and goes
const M_YAW_PER := 2.5              # the turn (rad/s) for each radian the aim is off the heading
const M_VZ := 3.0                   # m/s: the quickest rise or sink on the ballonet
const M_VZ_TAU := 2.5               # s: how slowly the rise comes to the one wanted (pumping air in or out)
const M_AIM_FULL := deg_to_rad(20.0)    # the aim so far up or down: the quickest rise or sink
const M_CEILING := [3000.0, 3600.0] # m: the envelope full of helium, the rise fades between these and stops
const M_EASE := [40.0, 1.2]         # under 40 m over the ground the sink eased to 1.2 m/s at most (its autopilot)
const M_LAND_V := 4.0               # m/s: set down slower than this across the ground,
const M_LAND_SINK := 2.0            # and than this down onto it,
const M_LAND_SLOPE := 20.0          # on ground no steeper than this (degrees)
const M_BANK := deg_to_rad(10.0)    # its lean in a turn at most
const M_BATTERY_H := 2.0            # hours of full ahead, the battery full, without the sun
const M_SUN := 0.3                  # the sun's charge, a share of full ahead's draw

var yaw_rate := 0.0                 # rad/s: how fast it turns now
var _vz_want := 0.0


func _init(s: SceneData) -> void:
	super(s)
	fuel = 100.0


func kind() -> String:
	return "mother"


func fuel_share() -> float:         # the battery, 0 to 1
	return fuel / 100.0


func charging() -> float:           # % a minute: the battery's way (over 0: filling)
	var full := 100.0 / (M_BATTERY_H * 60.0)
	return full * (M_SUN - pow(power(), 3.0))


## On the strip, the battery full; or (in_air, or no strip) floating in the air at air_start.
func reset(in_air := false) -> void:
	bank = 0.0; pitch = 0.0; path = 0.0; vz = 0.0; v = 0.0; vset = 0.0; throttle = 0.0; fuel = 100.0
	brake = false; why = ""; time_air = 0.0; dist = 0.0; flights = 0; yaw_rate = 0.0; _vz_want = 0.0
	if not scene.strip.is_empty() and not in_air:
		var h := deg_to_rad(scene.strip.heading)
		var k: float = scene.strip.length / 2.0 - 60.0
		x = scene.strip.x + k * sin(h)
		y = scene.strip.y + k * cos(h)
		hdg = fposmod(h + PI, TAU)
		state = GROUND
		z = scene.ground_at(x, y) + GEAR_M
		said.emit("The mother probe on the strip. ↑ (or V and the mouse up): it rises; W: the propellers ahead.", false)
	else:
		x = air_start.x; y = air_start.y; z = scene.ground_at(x, y) + air_start.z
		hdg = deg_to_rad(air_start.w)
		state = AIR
		flights = 1
		said.emit("The mother probe floating before the wall. W: ahead; ← →: turn; ↑ ↓: up and down; V: the mouse.", false)
	top = z
	air = Vector3.ZERO


## By the keys: throttle (-1, 0, 1: S, W), turn (-1, 0, 1: ← →), nose (-1: ↑, up; 1: ↓, down), brake (Space: stop).
func step(dt: float, c_throttle: int, c_turn: int, c_nose: int, c_brake: bool) -> void:
	if state == CRASHED:
		return
	_controls(dt, c_throttle, c_brake)
	_move(dt, c_turn * M_YAW, -c_nose * M_VZ)


## By the mouse: turned towards the aim (aim_hdg radians from the north), rising or sinking by how far the aim is
## up or down (aim_path), holding its height when it is level.
func step_aim(dt: float, c_throttle: int, aim_hdg: float, aim_path: float, c_brake: bool) -> void:
	if state == CRASHED:
		return
	_controls(dt, c_throttle, c_brake)
	var off := wrapf(aim_hdg - hdg, -PI, PI)
	_move(dt, clampf(off * M_YAW_PER, -M_YAW, M_YAW), clampf(aim_path / M_AIM_FULL, -1.0, 1.0) * M_VZ)


func _controls(dt: float, c_throttle: int, c_brake: bool) -> float:   # the propellers' setting, the battery
	throttle = clampf(throttle + c_throttle * dt / 1.5, 0.0, 1.0)
	var had := fuel > 0.0
	fuel = clampf(fuel + charging() / 60.0 * dt, 0.0, 100.0)
	if had and fuel <= 0.0:
		said.emit("The battery is empty: the propellers stop until the sun charges it.", false)
	brake = c_brake
	return power()


func _move(dt: float, turn_want: float, vz_want: float) -> void:
	if state == GROUND:
		v = 0.0; vz = 0.0; yaw_rate = 0.0; bank = 0.0; path = 0.0
		var sl := scene.slope_at(x, y)
		pitch = atan(sl.x * sin(hdg) + sl.y * cos(hdg))
		z = scene.ground_at(x, y) + GEAR_M
		if vz_want > 0.3:               # the ballonet emptied: it lifts off where it stands
			state = AIR
			flights += 1
			_vz_want = 0.0
			said.emit("Off the ground. W: ahead; it holds its height when nothing asks it up or down.", false)
		return
	# the speed: to the propellers' (Space: reversed, to a stop)
	var want := 0.0 if brake else power() * M_V_AHEAD
	var acc := -M_STOP if brake else clampf((want - v) / M_TAU, -M_DEC, M_ACC)
	if absf(want - v) < 0.02 and not brake:
		acc = (want - v) / maxf(dt, 1e-3)
	v = maxf(0.0, v + acc * dt)
	vset = v
	# the turn
	yaw_rate += (turn_want - yaw_rate) * minf(1.0, dt / M_YAW_TAU)
	hdg = fposmod(hdg + yaw_rate * dt, TAU)
	bank += (clampf(atan(v * yaw_rate / GRAV), -M_BANK, M_BANK) - bank) * minf(1.0, dt / M_YAW_TAU)
	# up and down: the ballonet, the envelope's ceiling, the autopilot's ease over the ground
	var room := clampf((M_CEILING[1] - z) / (M_CEILING[1] - M_CEILING[0]), 0.0, 1.0)
	vz_want = minf(vz_want, M_VZ * room)
	var over := z - scene.ground_at(x, y) - GEAR_M
	if over < M_EASE[0]:
		vz_want = maxf(vz_want, -lerpf(M_EASE[1], M_VZ, clampf(over / M_EASE[0], 0.0, 1.0)))
	_vz_want = vz_want
	vz += (vz_want - vz) * minf(1.0, dt / M_VZ_TAU)
	path = 0.0                          # (it holds its way level; up and down is the ballonet's)
	pitch += (clampf(atan2(vz, maxf(v, 6.0)) * 0.5, -0.2, 0.2) - pitch) * minf(1.0, dt)
	_advance_mother(dt)


# moved; where it meets the ground, set down or broken on it
func _advance_mother(dt: float) -> void:
	x += sin(hdg) * v * dt
	y += cos(hdg) * v * dt
	z += vz * dt
	time_air += dt
	dist += v * dt
	top = maxf(top, z)
	var g := scene.ground_at(x, y)
	if z > g + GEAR_M:
		return
	var sl := scene.slope_at(x, y)
	var into := maxf(0.0, (sl.x * sin(hdg) + sl.y * cos(hdg)) * v)    # its speed into a slope rising ahead
	z = g + GEAR_M
	if v > M_LAND_V and into > 0.5:
		_crash("it flew into the slope at %d km/h" % roundi(v * KMH))
	elif -vz > M_LAND_SINK + 0.3:
		_crash("it came down at %.1f m/s" % -vz)
	elif v > M_LAND_V:
		_crash("it met the ground at %d km/h" % roundi(v * KMH))
	elif sl.z > M_LAND_SLOPE:
		_crash("the slope is too steep to set down on (%d degrees)" % roundi(sl.z))
	else:
		state = GROUND
		vz = 0.0; v = 0.0; bank = 0.0; yaw_rate = 0.0
		var where := "on the strip" if scene.on_strip(x, y, 5.0) else (
				"%.1f km from the strip" % (Vector2(x - scene.strip.x, y - scene.strip.y).length() / 1000.0)
				if not scene.strip.is_empty() else "")
		said.emit("Set down %s: %s in the air, %.1f km flown, the battery at %d%%. ↑: up again." % [
				where, fmt_time(time_air), dist / 1000.0, roundi(fuel)], true)
