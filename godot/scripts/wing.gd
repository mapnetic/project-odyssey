extends "res://scripts/glider.gd"
## WING-1: a small, agile, very fast fixed-wing drone, launched from the Mother (Adrian, 21 Dec 2026: "let's make an
## agile and very fast drone that flies, has fixed wings and reaches high speeds"; his choices: launched from the
## Mother, up to some 300 km/h, its camera and its LiDAR; then: "I want it to be able to do all the aerobatics an
## aerobatic plane can do").
##
## So it flies on all three axes, as an aerobatic plane does, not as the Mother (glider.gd: her bank and her path
## held within limits): its attitude is its own frame (fw, rt, up), turned freely, upside down, round and round.
## Rolled about its nose (240 degrees a second at the most, less when slow); pulled or pushed by its wing (up to 9 g,
## -6 g, never more than its speed gives: 1 g at its stall's 90 km/h, four times that at twice the speed); a little
## rudder. Its wing's lift trimmed, hands off, to carry its weight along its own up (so it flies straight where it
## points, the right way up or upside down: pushed by itself inverted, as a pilot would); what it cannot carry (on
## its side, too slow) bends its way down. Its nose follows its way through the air (no slip, no angle of attack
## drawn), turning no faster than 4 radians a second (a hammerhead: slow at the top, its nose falls through).
## Its engine pushes up to 1.6 g (it climbs straight up, faster), its drag holds it at 306 km/h level on full; the
## airbrakes treble the drag. Loops, rolls, inverted flight, Immelmanns, split-Ss, Cuban eights, hammerheads,
## knife-edge (on the rudder, sinking), spins of a kind (slow, its nose falls).
##
## Its controls (main.gd): the mouse a stick, held where it is put (right, left: roll; forward, back: push, pull),
## going back to the middle by itself in about a second; A D roll, ↑ ↓ push, pull, ← → the rudder; W S its throttle;
## Space its airbrakes. Left to itself it circles where it is, the right way up, its height held.

const W_V_STALL := 25.0             # m/s: 90 km/h, where its wing carries 1 g at the most
const W_V_NE := 85.0                # m/s: 306 km/h, level on its full throttle
const W_THRUST := 16.0              # m/s2 on its full throttle (1.6 g)
const W_DRAG := W_THRUST / (W_V_NE * W_V_NE)   # (so: level at W_V_NE on full)
const W_INDUCED := 0.06             # m/s2 of drag for each g squared its wing pulls
const W_G_MAX := 9.0                # g: pulled at the most
const W_G_MIN := -6.0               # pushed
const W_ROLL := deg_to_rad(240.0)   # a second, at full
const W_RUDDER := 1.2               # g: across, the rudder full (at twice the stall's speed and more)
const W_NOSE := 4.0                 # rad/s: the nose turned to its way at the most
const W_LAUNCH_V := 39.0            # m/s: dropped at least so fast (140 km/h)
const W_DROP := 8.0                 # m: under the Mother
const W_CRUISE := 0.6               # its throttle, dropped
const W_LOITER := 0.4               # left to itself (some 190 km/h, circling 45 degrees banked: some 300 m round)
const STICK_BACK := 1.0             # s: the mouse's stick back to the middle in about so long
const STICK_PER_PX := 0.004         # the stick moved so much for each pixel the mouse moves

var endless := true                 # (its battery never spent, for now)
var fastest := 0.0                  # m/s: the fastest it has flown since dropped
var fw := Vector3(0, 1, 0)          # its frame: ahead, right, up (east, north, up)
var rt := Vector3(1, 0, 0)
var upv := Vector3(0, 0, 1)
var vel := Vector3.ZERO             # its way through the air (m/s)
var stick := Vector2.ZERO           # the mouse's stick: x roll (right +), y pull (back, +)
var keys := Vector3.ZERO            # the keys: roll (D +), pull (↓ +), rudder (→ +)
var g_load := 1.0                   # g: its wing's pull, now (for the HUD)
var _hold_z := 0.0                  # (left to itself: the height it holds, where it was left)
var _flown := true


func _init(s: SceneData) -> void:
	super(s)
	v_stall = W_V_STALL
	v_ne = W_V_NE


func kind() -> String:
	return "wing"


func fuel_share() -> float:
	return 1.0 if endless else fuel / FUEL_L


## The mouse moved (pixels): the stick moved so.
func stick_by(px: Vector2) -> void:
	stick = (stick + Vector2(px.x, -px.y) * STICK_PER_PX).limit_length(1.0)


## Dropped from under the Mother (from: the glider), at her heading, level, her speed or W_LAUNCH_V, its engine on.
func launch(from: Object) -> void:
	x = from.x; y = from.y; hdg = from.hdg
	z = from.z - W_DROP
	brake = false; why = ""; engine_off = false; lift_to = -1.0
	v = maxf(from.v, W_LAUNCH_V); vset = v
	throttle = W_CRUISE; fuel = FUEL_L
	time_air = 0.0; dist = 0.0; fastest = v; flights = 1; top = z; _lifted = 99.0
	stick = Vector2.ZERO; keys = Vector3.ZERO
	fw = Vector3(sin(hdg), cos(hdg), 0.0)
	rt = Vector3(cos(hdg), -sin(hdg), 0.0)
	upv = Vector3(0, 0, 1)
	vel = fw * v
	_hold_z = z
	state = AIR
	_euler()
	air = scene.air_at(x, y, z)
	said.emit("WING-1 dropped at %d km/h. The mouse is its stick (roll, pull); A D roll, ↑ ↓ push, pull, ← → rudder; W S throttle (full: 306 km/h); J: back aboard." %
			roundi(v * KMH), false)


## By the keys (the mouse not flying it): the same, the stick in the middle.
func step(dt: float, c_throttle: int, _c_turn: int, _c_nose: int, c_brake: bool) -> void:
	_flown = true
	_fly3(dt, c_throttle, c_brake, false)


## By the mouse: its stick, and the keys besides (the aim not used: it flies where it is pointed).
func step_aim(dt: float, c_throttle: int, _aim_hdg: float, _aim_path: float, c_brake: bool) -> void:
	_flown = true
	_fly3(dt, c_throttle, c_brake, true)


## Left to itself (another drone flown): it circles where it is, the right way up, banked 45 degrees, its height held.
func loiter(dt: float) -> void:
	if state != AIR:
		return
	if _flown:
		_hold_z = z
		_flown = false
	throttle = W_LOITER
	stick = Vector2.ZERO
	var level := Vector3(0, 0, 1).dot(upv)
	var b := bank if level > 0.0 else PI * signf(bank)    # (upside down: rolled the right way up first)
	keys = Vector3(clampf((deg_to_rad(45.0) - b) * 2.0, -1.0, 1.0),
			clampf((_hold_z - z) * 0.004 - vel.z * 0.03, -0.3, 0.5) if level > 0.5 else 0.0, 0.0)
	_fly3(dt, 0, false, false)
	keys = Vector3.ZERO


func _fly3(dt: float, c_throttle: int, c_brake: bool, mouse: bool) -> void:
	if state == CRASHED:
		return
	_controls(dt, c_throttle, c_brake)
	fastest = maxf(fastest, v)
	if endless:
		fuel = FUEL_L
	if state != AIR:                    # (down on the ground, whole: J takes it back aboard)
		return
	if not mouse:
		stick = Vector2.ZERO
	var roll := clampf(stick.x + keys.x, -1.0, 1.0)
	var pull := clampf(stick.y + keys.y, -1.0, 1.0)
	var rud := keys.z
	stick *= exp(-dt / STICK_BACK)
	var speed := maxf(vel.length(), 0.1)
	var bite := clampf(speed / (2.0 * W_V_STALL), 0.25, 1.0)   # (the controls weaker when slow)
	# rolled about its nose
	var a := roll * W_ROLL * bite * dt
	var rt2 := rt * cos(a) - upv * sin(a)
	upv = upv * cos(a) + rt * sin(a)
	rt = rt2
	# its wing: trimmed to carry its weight along its up, then pulled or pushed; never more than its speed gives
	var most := pow(speed / W_V_STALL, 2.0)            # g its wing can give, at this speed
	var trim := upv.z                                  # (the share of its weight along its up)
	var want := trim + (pull * (W_G_MAX - 1.0) if pull > 0.0 else pull * (-W_G_MIN + 1.0))
	g_load = clampf(want, maxf(W_G_MIN, -most), minf(W_G_MAX, most))
	var side := clampf(rud * W_RUDDER, -most, most)
	var pw := power()
	var drag := W_DRAG * speed * speed * (BRAKE_A * 0.5 if brake else 1.0) + W_INDUCED * g_load * g_load
	var acc := Vector3(0, 0, -GRAV) + upv * (g_load * GRAV) + rt * (side * GRAV) + fw * (pw * W_THRUST) \
			- vel / speed * drag
	vel += acc * dt
	# its nose to its way, turning no faster than W_NOSE (its roll kept)
	var way := vel.normalized() if vel.length() > 0.5 else fw
	var turn := fw.cross(way)
	var ang := atan2(turn.length(), fw.dot(way))
	if ang > 1e-6:
		var axis := turn.normalized()
		var by := minf(ang, W_NOSE * dt)
		var q := Basis(axis, by)
		fw = (q * fw).normalized()
		upv = (q * upv).normalized()
	rt = fw.cross(upv).normalized()                    # (kept square: right = ahead x up)
	upv = rt.cross(fw).normalized()
	# moved
	x += vel.x * dt
	y += vel.y * dt
	z += vel.z * dt
	v = vel.length()
	vset = v
	vz = vel.z
	path = asin(clampf(vz / maxf(v, 0.1), -1.0, 1.0))
	time_air += dt
	_lifted += dt
	dist += v * dt
	top = maxf(top, z)
	_euler()
	var g := scene.surface_at(x, y)
	if z <= g + GEAR_M:
		z = g + GEAR_M
		vel = Vector3.ZERO
		_crash("it met the ground at %d km/h" % roundi(v * KMH))


## Its heading, pitch and bank from its frame (for all that reads them: the camera, the map, the HUD; glider.gd's
## axes() makes the same frame of them again).
func _euler() -> void:
	pitch = asin(clampf(fw.z, -1.0, 1.0))
	var flat := Vector2(fw.x, fw.y)
	if flat.length() < 1e-4:            # (straight up or down: its heading as its up, or its down, points)
		flat = Vector2(-upv.x, -upv.y) * signf(fw.z)
	hdg = fposmod(atan2(flat.x, flat.y), TAU)
	var r0 := Vector3(cos(hdg), -sin(hdg), 0.0)
	var u0 := r0.cross(Vector3(sin(hdg) * cos(pitch), cos(hdg) * cos(pitch), sin(pitch)))
	bank = atan2(-rt.dot(u0), rt.dot(r0))


func velocity() -> Vector3:
	return vel
