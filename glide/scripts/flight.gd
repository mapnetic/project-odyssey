extends RefCounted
## The motor glider's flight: its sink by its speed and its turn (godot/scripts/glider.gd's polar, a 15 m glider), the
## air it flies in, a small electric motor. Steered to a heading; the nose sets the speed.

signal said(text: String, good: bool)
signal landed(strip: int)

const Land := preload("res://scripts/land.gd")
const GRAV := 9.81
const POLAR_A := 1.543e-5          # the sink (m/s): A v^3 + n^2 B / v (best glide 1:38 at 105 km/h)
const POLAR_B := 11.22
const BRAKE_A := 9.0               # the airbrakes out: so many times the form drag
const BRAKE_B := 3.2               # m/s: and so much more
const V_MIN := 19.5                # m/s (70 km/h)
const V_MAX := 55.0
const V_LIFT := 21.0
const BANK := 0.87                 # rad: 50 degrees at most
const CLIMB := 8.0                 # m/s: the motor's push, as a climb
const MOTOR_S := 300.0             # s the battery lasts at full power
const GEAR := 0.8

enum { GROUND, AIR, DOWN }

var land: Land
var lift_at: Callable              # (x, y, z) -> the thermals' rise, m/s
var p := Vector3.ZERO
var v := 0.0
var hdg := 0.0
var bank := 0.0
var path := 0.0
var vz := 0.0
var want_v := 27.0
var motor := false
var power := 0.0
var battery := 1.0
var brake := false
var state := GROUND
var strip := 0                     # the strip it stands on, or left last
var air := 0.0
var since := 0.0                   # s in this state
var brushed := 99.0                # s since it last touched the treetops


func _init(l: Land) -> void:
	land = l


func over() -> float:
	return p.z - land.height(p.x, p.y) - GEAR


func stand_on(i: int) -> void:     # at the strip's end from which the way out is the lowest
	strip = i
	var s: Dictionary = land.strips[i]
	var best := INF
	for turn in [0.0, PI]:
		var a: float = deg_to_rad(s.heading) + turn
		var steep := -INF
		for d in [250.0, 400.0, 600.0, 900.0]:
			var x: float = s.x + sin(a) * d
			var y: float = s.y + cos(a) * d
			steep = maxf(steep, (land.height(x, y) + land.stands(x, y) - s.z) / d)
		if steep < best:
			best = steep
			hdg = a
	var k: float = s.length / 2.0 - 18.0
	p = Vector3(s.x - sin(hdg) * k, s.y - cos(hdg) * k, 0.0)
	p.z = land.height(p.x, p.y) + GEAR
	v = 0.0; vz = 0.0; bank = 0.0; path = 0.0; motor = false; power = 0.0; brake = false
	state = GROUND
	since = 0.0


## In the air over a place, gliding.
func put(x: float, y: float, above: float, heading: float) -> void:
	p = Vector3(x, y, land.height(x, y) + above)
	hdg = heading; v = 28.0; want_v = 28.0; bank = 0.0; path = 0.0; vz = 0.0
	state = AIR
	since = 10.0


## turn: -1 to 1, the bank asked for; nose: -1 slower, 1 faster.
func step(dt: float, turn: float, nose: float) -> void:
	since += dt
	if state == DOWN:
		return
	if motor and battery <= 0.0:
		motor = false
		said.emit("The battery is empty. It charges in the sun, slowly.", false)
	power = move_toward(power, 1.0 if motor else 0.0, dt / 1.2)
	battery = clampf(battery - power * dt / MOTOR_S + dt * (0.02 if state == GROUND else 0.0007), 0.0, 1.0)
	if state == GROUND:
		_roll(dt, turn)
	else:
		_fly(dt, turn, nose)


func _roll(dt: float, turn: float) -> void:
	var g := land.slope(p.x, p.y, 10.0)
	var up := g.x * sin(hdg) + g.y * cos(hdg)
	var a := power * 5.0 - 0.0009 * v * v
	if v > 0.05 or power > 0.1:
		a -= 0.5 + (4.0 if brake or not motor else 0.0) + clampf(GRAV * up, -1.5, 2.0)
	v = maxf(0.0, v + a * dt)
	hdg += turn * 0.35 * clampf(v / 6.0, 0.0, 1.0) * dt * (0.3 if v > 8.0 else 1.0)
	p.x += sin(hdg) * v * dt
	p.y += cos(hdg) * v * dt
	p.z = land.height(p.x, p.y) + GEAR
	bank = move_toward(bank, 0.0, dt)
	path = atan(up)
	vz = 0.0
	if v > V_LIFT and motor:
		state = AIR
		since = 0.0
		want_v = 27.0
		said.emit("Airborne.", true)
	elif v > 3.0 and land.stands(p.x, p.y) > 0.0:
		_down("It rolled into something.")


func _fly(dt: float, turn: float, nose: float) -> void:
	var climbing := since < 7.0 and over() < 45.0          # just off the ground: straight and up first
	if climbing:
		turn = clampf(turn, -0.25, 0.25)
	want_v = clampf(want_v + nose * 8.0 * dt, V_MIN + 1.0, V_MAX)
	var steepest := minf(BANK, acos(clampf(pow(V_MIN / maxf(v, V_MIN + 0.1), 2.0), 0.0, 1.0)) + 0.25)
	bank = move_toward(bank, turn * steepest, (0.35 + 1.6 * absf(turn * steepest - bank)) * dt)
	var n := 1.0 / cos(bank)
	var high := over()
	air = land.ridge(p.x, p.y, high) + (lift_at.call(p.x, p.y, p.z) as float)
	var sink := POLAR_A * v * v * v * (BRAKE_A if brake else 1.0) + n * n * POLAR_B / v + (BRAKE_B if brake else 0.0)
	var energy := power * (CLIMB + (3.0 if climbing else 0.0)) - sink + air
	var aim := maxf(want_v, V_MIN * sqrt(n) * 1.05)
	if high < 25.0 and brake:
		aim = 23.0
	var acc := clampf((aim - v) / 1.8, -3.0, 3.0)
	var want := energy - v * acc / GRAV
	var here := land.slope(p.x, p.y, 14.0)
	var rising := (here.x * sin(hdg) + here.y * cos(hdg)) * v   # how fast the ground comes up under it
	if high < (9.0 if brake else 14.0) and not climbing and not (motor and not brake):
		want = maxf(want, rising - ((1.0 + high * 0.5) if brake else (0.45 + high * 0.25)))      # the flare: it rounds out by itself, along the slope
		v = maxf(V_MIN - 1.0, v - 0.6 * dt)
	vz += (want - vz) * minf(1.0, dt * (4.0 if high < 16.0 else 1.8))
	v = maxf(V_MIN - 2.0, v + acc * dt)
	hdg = wrapf(hdg + GRAV * tan(bank) / v * dt, -PI, PI)
	path = atan2(vz, v)
	var along := v * cos(path)
	p += Vector3(sin(hdg) * along, cos(hdg) * along, vz) * dt
	p.x = clampf(p.x, -2850.0, 2850.0)
	p.y = clampf(p.y, -2650.0, 3600.0)
	var ground := land.height(p.x, p.y)
	var tall := land.stands(p.x, p.y)
	brushed += dt
	if tall > 0.0 and p.z < ground + tall + 1.5:            # over the treetops, brushing them: it only slows down
		if brushed > 4.0:
			said.emit("Too low: brushing the treetops.", false)
		brushed = 0.0
		p.z += minf(ground + tall + 1.5 - p.z, 14.0 * dt)
		vz = maxf(vz, 1.0)
		v = maxf(V_MIN, v - 2.0 * dt)
	elif p.z <= ground + GEAR and since > 2.0:
		var g := land.slope(p.x, p.y, 10.0)
		p.z = ground + GEAR
		if vz - (g.x * sin(hdg) + g.y * cos(hdg)) * v < -6.0:
			_down("Too hard onto the ground.")
		elif g.length() > 0.45 and land.strip_at(p.x, p.y) < 0:
			_down("Too steep to land here.")
		else:
			state = GROUND
			since = 0.0
			motor = false
			strip = land.strip_at(p.x, p.y)
			landed.emit(strip)
	elif p.z < ground + GEAR:
		p.z = ground + GEAR


func _down(why: String) -> void:
	state = DOWN
	since = 0.0
	v = 0.0; vz = 0.0; motor = false; power = 0.0
	said.emit(why + "  R: back to the last meadow.", false)
