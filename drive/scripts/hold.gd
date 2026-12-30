extends RefCounted
## How the car holds the road: a front and a back pair of tyres, each with its own weight, ground and grip. The weight goes
## forward under the brakes and back under the engine; a tyre that brakes or pushes has less left for the curve; past its
## best angle it holds less and slides. The engine drives the back wheels, or all four. Everything a kilogram (m/s2).

const GRAV := 9.81
# the old saloon; off_road() makes it the other one
var A := 1.17                            # m from the middle to the front axle
var B := 1.27                            # and to the back one
var BASE := A + B
var TRACK := 0.68                        # half the width between the wheels
var TALL := 0.42                         # m, the middle of the weight over the ground
var TURNS := 1.55                        # m2: how hard it is to turn round itself
#            grass, asphalt, a village street
var GRIP := [5.0, 9.0, 7.0]
var ROLL := [1.5, 0.15, 0.30]            # m/s2 lost to the surface
var TOP := [11.0, 42.0, 30.0]            # m/s past which it drags much more
var BEST := [0.20, 0.115, 0.17]          # rad: the angle at which a tyre holds most (loose ground: later, softer)
var PULL := 4.4                          # the engine at its best, and its power
var POWER := 40.0
var BRAKES := 8.0
var EASE := 0.35                         # what slows it when the pedal is let go (m/s2)
var FRONT := 0.0                         # the front wheels' share of the engine on the grass; on a road a quarter of it (they have the curve to hold)

var vf := 0.0                            # along the car
var vl := 0.0                            # across it, + left
var spin := 0.0
var steer := 0.0
var acc := 0.0                           # along, smoothed: what moves the weight
var side := 0.0                          # across: what leans the body
var slip_f := 0.0                        # how far past its best angle each pair is (1: at it)
var slip_b := 0.0
var under := [1, 1, 1, 1]                # the ground under each wheel (front left, front right, back left, back right)


## the courier's: all four wheels driven, large soft tyres; at home on the grass, slower and softer on the road
func off_road() -> void:
	A = 1.18; B = 1.17; BASE = A + B
	TRACK = 0.72; TALL = 0.62; TURNS = 1.65
	GRIP = [6.6, 8.0, 7.2]
	ROLL = [0.75, 0.22, 0.32]
	TOP = [18.0, 33.0, 27.0]
	BEST = [0.22, 0.14, 0.18]
	PULL = 4.6; POWER = 36.0; BRAKES = 7.4
	FRONT = 0.5


## the truck (truck_mesh.gd): long, tall, heavy; load 0..1: how much of what it can carry is on it
func truck(load_: float) -> void:
	A = 2.10; B = 1.75; BASE = A + B
	TRACK = 0.92; TALL = lerpf(0.95, 1.20, load_); TURNS = lerpf(3.8, 4.4, load_)
	GRIP = [6.2, 7.2, 6.6]
	ROLL = [lerpf(0.70, 0.95, load_), 0.20, 0.32]
	TOP = [15.0, 25.0, 21.0]
	BEST = [0.22, 0.15, 0.18]
	PULL = lerpf(5.2, 4.6, load_); POWER = lerpf(24.0, 14.0, load_); BRAKES = lerpf(6.8, 5.6, load_)
	FRONT = 0.5


static func _curve(x: float) -> float:   # a tyre's hold by its angle: up to 1 at 1, then less
	return 2.0 * x / (1.0 + x * x) if absf(x) < 1.0 else signf(x) * maxf(2.0 * absf(x) / (1.0 + x * x), 0.84)


## one step. gas, brk 0..1, turn -1..1 (+ left), hand: the handbrake; pull: what the engine gives (0..1); back: it is in reverse;
## slope: the ground's, along and to the left; limp: the flat tyres' (motor.gd)
func step(dt: float, gas: float, brk: float, turn: float, hand: bool, pull: float, back: bool, slope: Vector2, limp: Vector3) -> void:
	var g := [0.0, 0.0]                                       # each axle's ground
	var best := [0.0, 0.0]
	var roll := 0.0
	var top := 0.0
	var tug := 0.0
	for i in 4:
		var s: int = under[i]
		g[i / 2] += GRIP[s] * 0.5 * limp.y
		best[i / 2] += BEST[s] * 0.5
		roll += ROLL[s] * 0.25
		top += TOP[s] * 0.25
		tug += ROLL[s] * 0.25 * (TRACK if i % 2 == 0 else -TRACK)
	var v := absf(vf)
	# the hands: as much as the front tyres can use, no more; and the wheel's own wish to point where the car is going
	var most := minf(0.60, atan(BASE * g[0] / maxf(v * v, 1.0)) + best[0] * 0.75)
	var goes := clampf(atan2(vl, maxf(vf, 0.1)), -0.5, 0.5) * smoothstep(4.0, 8.0, vf)
	var aim := clampf(turn * most + goes * 0.8, -0.62, 0.62)
	steer = move_toward(steer, aim, dt * (0.35 + most * (4.2 if absf(turn) > 0.05 else 6.0)))

	var n := 4
	for i in n:
		_sub(dt / n, g, best, roll, top, tug, brk, hand, pull, back, gas, slope, limp)


func _sub(dt: float, g: Array, best: Array, roll: float, top: float, tug: float, brk: float, hand: bool, pull: float, back: bool, gas: float, slope: Vector2, limp: Vector3) -> void:
	var v := absf(vf)
	var way := signf(vf)
	var hold_f: float = g[0] * clampf((B - TALL * acc / GRAV) / BASE, 0.2, 0.8)     # what each axle can do at all
	var hold_b: float = g[1] * clampf((A + TALL * acc / GRAV) / BASE, 0.2, 0.8)
	# along
	var on_f := 0.0
	var on_b := 0.0
	var front := FRONT * lerpf(0.25, 1.0, under.count(0) / 4.0) * (1.0 - 0.8 * smoothstep(0.7, 1.3, slip_f))      # (and less when they slide)
	if back:
		var p := pull * 2.6 * clampf(1.0 - v / 7.0, 0.0, 1.0)
		on_f -= p * front
		on_b -= p * (1.0 - front)
	else:
		var p := pull * minf(PULL, POWER / maxf(v, 1.0))
		on_f += p * front
		on_b += p * (1.0 - front)
		var b := brk * BRAKES * way * clampf(v * 2.0, 0.0, 1.0)
		on_f -= b * 0.70
		on_b -= b * 0.30
	if gas < 0.05 and not back: on_b -= way * EASE * clampf(v * 3.0, 0.0, 1.0)      # (the engine's own braking)
	on_f = clampf(on_f, -hold_f * 0.94, hold_f * 0.94)
	var foot := lerpf(0.97, 0.12, smoothstep(0.1, 0.65, slip_b) * smoothstep(2.0, 5.0, v))                    # (a key is all or nothing, a foot is not: it eases as the tail goes)
	on_b = clampf(on_b, -hold_b * foot, hold_b * foot)
	# across
	var turned := steer + atan(limp.x * 0.016 * BASE)                               # (a flat tyre drags it to its side)
	var af: float = (atan2(vl + A * spin, maxf(v, 0.5)) - turned * (way if way != 0.0 else 1.0)) / best[0]
	var ab: float = atan2(vl - B * spin, maxf(v, 0.5)) / (best[1] * 0.8)
	slip_f = absf(af)
	slip_b = absf(ab)
	var yf := -hold_f * 0.95 * _curve(af) * sqrt(maxf(0.0, 1.0 - pow(on_f / hold_f, 2.0)))
	var yb := -hold_b * 1.12 * _curve(ab) * sqrt(maxf(0.3, 1.0 - pow(on_b / hold_b, 2.0)))
	if hand:                                                                        # the back wheels stand: they only scrape
		var m := Vector2(vf, vl - B * spin)
		var f := m.normalized() * hold_b * 0.80 * clampf(m.length(), 0.0, 1.0)
		on_b = -f.x
		yb = -f.y
	var kin := 1.0 - smoothstep(1.5, 4.0, v)                                        # (at a walk it simply rolls where its wheels point)
	var a := on_f * cos(turned) + on_b - yf * sin(turned) * way * (1.0 - kin)            # (nor do they scrape then: it sets off uphill, at full lock)
	a -= way * (roll + limp.z + maxf(0.0, v - top) * 0.6 + 0.0011 * v * v) * clampf(v * 3.0, 0.0, 1.0)
	var rest := v < 0.15 and gas < 0.05 and not back
	if not rest: a -= GRAV * slope.x
	var across := yf * cos(turned) + yb
	vf += (a + vl * spin * (1.0 - kin)) * dt
	vl += (across - GRAV * slope.y - vf * spin) * dt * (1.0 - kin)
	spin += (A * yf * cos(turned) - B * yb + tug * way * clampf(v, 0.0, 1.0)) / TURNS * dt * (1.0 - kin)
	if kin > 0.0:
		var to := vf * tan(turned) / BASE
		spin = lerpf(spin, to, (1.0 - exp(-dt * 12.0)) * kin)
		vl = move_toward(vl, B * spin, (hold_f + hold_b) * dt * kin)
	if rest:
		vf = move_toward(vf, 0.0, dt)
	acc = lerpf(acc, a, 1.0 - exp(-dt * 9.0))
	side = lerpf(side, across, 1.0 - exp(-dt * 12.0))
