extends RefCounted
## What is under the bonnet: an old four-cylinder, its fuel, its water, its heat, and the four tyres. No percentages for
## the player: the needles, the sound and how it drives say what is wrong (Adrian, 25 Dec 2026: "the car super
## realistic... with fuel, with various parts that break").

const WAY := 25.0                        # each metre driven here counts for so many: the villages stand for a country
const CELLS := 24.0                      # kWh: the electric car's (Adrian, 29 Dec 2026: "go electric")
const USES := 15.0                       # kWh per 100 km, driven gently
const BACK := 0.60                       # of what the wheels give back when it slows, what the battery keeps
const KG := 1500.0
var thirst := 1.0                        # (the walking machine on its legs: more)
const TANK := 45.0                       # l
const WATER := 6.0                       # l
const THIRST := 8.0                      # l per 100 km, driven gently
const RATIO := [13.5, 8.2, 5.4, 3.9]     # engine turns a wheel turn, by gear
const WHEEL := 0.30
const TOO_HOT := 95.0                    # C: the cap stays on over it
const BOILS := 108.0
const SEIZES := 122.0

var running := false
var cranking := 0.0                      # s the key has been held
var rpm := 0.0
var gear := 0
var shifting := 0.0
var load_ := 0.0
var fuel := 4.0
var electric := false                    # no gears, no water, no key; it gives back when it slows
var drains := false                      # false: the battery stays as it is
var charge := 0.72 * CELLS
var charging := false
var power := 0.0                         # kW, as the needle shows it (below 0: into the battery)
var water := WATER
var heat := 60.0
var leak := 0.0                          # l/s from the radiator
var air := [1.0, 1.0, 1.0, 1.0]          # the tyres: front left, front right, back left, back right (1 as it should be)
var holes := [0.0, 0.0, 0.0, 0.0]        # how fast each goes down (a second)
var cough := 0.0
var odo := 0.0                           # km, as the counter shows them
var troubles := true                     # false: nothing wears (the loop's check)
var leaks_at := INF                      # km on the counter at which the radiator goes
var why := ""                            # what stopped it last
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	leaks_at = rng.randf_range(12.0, 26.0)


## the key held (dt s), or let go
func key(held: bool, dt: float) -> void:
	if running:
		return
	if not held:
		cranking = 0.0
		return
	cranking += dt
	var needs := 0.7 if heat < TOO_HOT else 1.9          # (a hot one starts badly)
	if cranking > needs and fuel > 0.0 and heat < SEIZES - 6.0:
		running = true
		cranking = 0.0
		rpm = 1300.0
		why = ""


func stop(reason := "") -> void:
	running = false
	why = reason


## one step: the speed along (m/s), the pedal 0..1, the metres driven; -> what is left of the engine's pull (0..1)
func step(dt: float, v: float, gas: float, metres: float) -> float:
	var s := absf(v)
	odo += metres * WAY / 1000.0
	if electric: return _hum(dt, s, gas, metres)
	shifting = maxf(0.0, shifting - dt)
	var turns := s / (TAU * WHEEL) * 60.0
	if shifting <= 0.0:
		var top: float = lerpf(2500.0, 4300.0, gas)
		if gear < 3 and turns * RATIO[gear] > top:
			gear += 1
			shifting = 0.28
		elif gear > 0 and turns * RATIO[gear] < lerpf(1150.0, 1900.0, gas):
			gear -= 1
			shifting = 0.18
	var pull := 0.0
	if running:
		var pushed := gas if shifting <= 0.0 else 0.1
		var at := maxf(850.0 + 60.0 * sin(odo * 40.0), turns * RATIO[gear])
		if s < 5.0:                                           # (the clutch slips as it sets off)
			at = maxf(at, 850.0 + 1500.0 * gas)
		rpm = lerpf(rpm, at, 1.0 - exp(-dt * 9.0))
		load_ = lerpf(load_, pushed, 1.0 - exp(-dt * 12.0))
		pull = pushed
		if troubles:
			fuel = maxf(0.0, fuel - metres * WAY / 100000.0 * THIRST * (0.75 + 0.7 * gas) - 0.00025 * dt)
			if fuel < 0.7:                                    # the last of it: it coughs
				cough -= dt
				if cough < -rng.randf_range(0.25, 1.6):
					cough = rng.randf_range(0.08, 0.4)
				if cough > 0.0:
					pull *= 0.05
					rpm = lerpf(rpm, 600.0, 1.0 - exp(-dt * 6.0))
			if fuel <= 0.0:
				stop("no fuel")
		if heat > 100.0:                                      # hot: it pulls less and less
			pull *= clampf(1.0 - (heat - 100.0) / 26.0, 0.25, 1.0)
	else:
		rpm = 260.0 if cranking > 0.0 else lerpf(rpm, turns * RATIO[gear] * 0.0, 1.0 - exp(-dt * 5.0))
		load_ = 0.0

	# the water, the heat
	if troubles:
		if odo > leaks_at and leak == 0.0:
			leak = 0.045
		if leak > 0.0 and heat > 70.0:
			water = maxf(0.0, water - leak * dt)
		if heat > BOILS:
			water = maxf(0.0, water - 0.03 * dt)
	var full := water / WATER
	var made := (0.55 + 1.9 * rpm / 4500.0 * (0.35 + 0.65 * load_)) if running else 0.0
	var cools := clampf((heat - 82.0) / 8.0, 0.0, 1.0) if running else 0.35   # (the thermostat)
	var lost := (heat - 28.0) * ((0.0035 if running else 0.0065) + 0.036 * cools * smoothstep(0.05, 0.75, full) * (0.75 + s / 25.0))
	heat += (made * 1.05 - lost) * dt
	if heat > SEIZES and running:
		stop("overheated")

	for i in 4:
		if holes[i] > 0.0:
			air[i] = maxf(0.0, air[i] - holes[i] * dt)
	return pull


var slows := 0.0                         # how fast it slows (m/s2), told by who drives it


## the same, electric
func _hum(dt: float, s: float, gas: float, metres: float) -> float:
	var pull := gas
	var left := charge / CELLS
	if left < 0.05: pull *= clampf(1.0 - (s - 3.5) / 1.5, 0.0, 1.0)      # (the last of it: 18 km/h, but it always gets there)
	load_ = lerpf(load_, pull, 1.0 - exp(-dt * 14.0))
	var want := pull * (6.0 + 5.0 * s) + 0.4
	if gas < 0.05 and s > 1.0: want = -minf(60.0, KG * maxf(slows, 0.0) * s / 1000.0 * BACK)
	power = lerpf(power, want, 1.0 - exp(-dt * 6.0))
	if drains:
		var used := metres * WAY / 100000.0 * USES * thirst * (0.75 + 0.7 * gas) + 0.0008 * dt      # (and the LiDAR, the radio)
		if want < 0.0: used -= metres * WAY / 100000.0 * USES * clampf(slows / 2.0, 0.0, 1.0) * BACK * 1.6
		charge = clampf(charge - used, 0.0, CELLS)
	rpm = s / (TAU * WHEEL) * 60.0 * 9.0
	return pull


func hole(i: int) -> void:
	if troubles and holes[i] == 0.0:
		holes[i] = rng.randf_range(0.05, 0.16)


func flat() -> int:                       # the worst tyre, -1: none is down
	var w := -1
	for i in 4:
		if air[i] < 0.75 and (w < 0 or air[i] < air[w]):
			w = i
	return w


## the flat tyres' pull to a side (+ left), what they hold, what they cost (m/s2)
func limp() -> Vector3:
	var side := 0.0
	var hold := 0.0
	var drag := 0.0
	for i in 4:
		var f: float = pow(1.0 - air[i], 1.5)
		side += f * (1.0 if i % 2 == 0 else -1.0) * (1.0 if i < 2 else 0.35)
		hold += f * 0.17
		drag += f * 1.1
	return Vector3(side, 1.0 - minf(hold, 0.55), drag)
