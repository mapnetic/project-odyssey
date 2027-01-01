extends RefCounted
## The machine runs like an animal with four legs (Adrian: "on each side, of the 4 legs two and two join, or come very close, and it sprints like a
## four-legged animal"): Shift, held, on open ground. First its feet draw together in pairs while it still walks; then the pairs gallop, each for one leg:
## hind, hind, fore, fore, and a moment in the air. With materials on it, it trots. Among houses, in a wood, on steep or loose ground it goes on eight again.

const FAST := [27.0, 23.0, 18.0]         # m/s, by the load (about 97, 83, 65 km/h)
const FORE := Vector2(9.0, 5.4)          # m from the hull's middle to where a pair stands, half way through its step
const HIND := Vector2(-8.6, 5.9)
const APART := 1.0                       # m between the two feet of a pair
const RISE := 6.5                        # m: how much higher the hull hangs, its legs longer
const GATHER := 0.7                      # s until the pairs are together
const TAKES := 1.45                      # s a whole stride
const STANDS := 0.31                     # of it, how long a foot is down
# when each pair comes down, of a stride: fore left, hind left, fore right, hind right
const GALLOP := [0.44, 0.0, 0.57, 0.12]
const TROT := [0.0, 0.5, 0.5, 0.0]

var s: RefCounted                        # spider.gd
var g: Node
var want := false
var k := 0.0                             # 0 on eight legs .. 1 its feet in pairs
var on := false                          # it gallops
var ph := 0.0
var hard := 0.0                          # how much of its swing is in it, 0..1
var held := false
var told := {"runs": 0, "strides": 0, "top": 0.0, "why": ""}


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g


func reset() -> void:
	want = false; on = false; k = 0.0; hard = 0.0


## what keeps it from running here and just ahead ("" nothing)
func why() -> String:
	if not s.rolls.up() or s.rolls.ask: return "On its legs alone it runs"
	if g.tons > 9.0: return "Too heavy to run"
	if s.mired > 0.35: return "The ground is too soft to run"
	var v: Vector2 = Vector2.from_angle(g.yaw) * maxf(s.speed, 8.0)
	for t: float in [0.0, 0.7, 1.5]:
		var p: Vector2 = g.pos + v * t
		if (s.place.slope_at(p) as Vector2).length() > 0.42: return "Too steep to run"
		if s.ground_.loose_at(p) > 0.15: return "Its feet would not hold: it does not run on rock"
		for h: int in s.round_[0]:
			if (s._wall(h, p)[0] as float) < 13.0: return "No room to run: houses"
		var n := 0
		for i: int in s.round_[1]:
			if s.trees[i * 3 + 2] > 7.0 and absf(s.trees[i * 3] - p.x) < 11.0 and absf(s.trees[i * 3 + 1] - p.y) < 11.0: n += 1
		if s.place.wood: n += s.place.wood.at(p, 9.0).size()
		if n > 3: return "No room to run: trees"
	return ""


## every step, before it goes
func live(dt: float, asked: bool, gas: float) -> void:
	var was := want
	want = false
	if asked and gas > 0.5:
		var w := why()
		want = w == ""
		if not want and (was or not held):
			s.rolls.tell(w)
			told.why = w
	held = asked
	k = move_toward(k, 1.0 if want or on else 0.0, dt / GATHER)
	hard = move_toward(hard, 1.0 if on else 0.0, dt / 0.8)
	if on: told.top = maxf(told.top, s.speed)


## where a leg's foot rests: its own place, or its pair's
func rest(i: int) -> Vector2:
	var own: Vector2 = s.legs[i].rest
	if k <= 0.0: return own
	var p: Vector2 = FORE if i % 4 < 2 else HIND
	p.x += APART * (0.5 if i % 2 == 0 else -0.5)
	if i >= 4: p.y = -p.y
	return own.lerp(p, smoothstep(0.0, 1.0, k))


func _pair(i: int) -> int: return (0 if i % 4 < 2 else 1) + (0 if i < 4 else 2)


func _off(i: int) -> float:                                  # when it comes down (the pair's second foot a breath later)
	return (TROT if g.freight == 2 else GALLOP)[_pair(i)] + (0.0 if i % 2 == 0 else 0.018)


## its feet in pairs, or nearly: does it start to gallop? (from its walk: a foot in the air ends its step first)
func begins() -> bool:
	if on or not want or k < 0.7 or s.speed < 8.5: return false
	on = true
	ph = 0.2                                                 # (here none has to hurry)
	told.runs += 1
	for l: Dictionary in s.legs:
		if l.slide >= 0.0:
			on = false
			return false
		l.own = l.t >= 0.0
		l.early = false
		l.aside = Vector2.ZERO
		l.probe = false
	return true


## the legs, in place of the eight that step in turn
func legs(dt: float) -> void:
	if not want and s.speed < 14.0 or s.speed < 7.0:         # (slow enough: on eight again, each from where it is)
		on = false
		for i in 8:
			var l: Dictionary = s.legs[i]
			if l.t < 0.0: continue
			var p: Vector2 = s._room(l, g.pos + g.vel * 0.6 + rest(i).rotated(g.yaw), g.pos + g.vel * 0.6, g.yaw)
			l.from = l.foot
			l.to = Vector3(p.x, p.y, s.place.z_at(p))
			l.merge({"t": 0.0, "late": 0.0, "long": 0.45, "up": 2.0, "tries": 2, "probe": false}, true)
		return
	var was := ph
	ph = fposmod(ph + dt / TAKES, 1.0)
	told.strides += int(ph < was)
	for i in 8:
		var l: Dictionary = s.legs[i]
		var f := fposmod(ph - _off(i), 1.0)
		if l.own:
			l.t += dt
			var e := clampf((l.t - l.late) / l.long, 0.0, 1.0)
			l.foot = (l.from as Vector3).lerp(l.to, smoothstep(0.0, 1.0, e))
			l.foot.z += sin(PI * pow(e, 0.85)) * l.up
			if e >= 1.0:
				l.foot = l.to
				l.t = -1.0
				l.own = false
			continue
		if l.early and f >= STANDS: l.early = false
		var twin: Dictionary = s.legs[i + 1 - 2 * (i % 2)]
		if f < STANDS and l.t < 0.0 and (l.get("len", 0.0) > 25.0 or twin.early and not twin.own): l.early = true      # (left far behind: it does not wait for its turn)
		if f < STANDS and not l.early:
			if l.t >= 0.0:                                   # (down)
				l.t = -1.0
				l.foot = l.to
				s.told.steps += 1
				if i % 2 == 0:
					s.since = 0.0
					g.dust.position = g._w(Vector2(l.to.x, l.to.y), l.to.z + 0.3)
			continue
		if l.t < 0.0:
			if f > 0.75 and twin.t >= 0.0 and not twin.own:  # (its twin is on its way: after it, a step of its own)
				var q := _lands(i, f) + (twin.aside as Vector2)
				l.from = l.foot
				l.to = Vector3(q.x, q.y, s.place.z_at(q))
				l.merge({"own": true, "t": 0.0, "late": 0.0, "long": maxf((1.0 - f) * TAKES, 0.42), "up": 3.0}, true)
				continue
			if f > 0.82: continue                            # (too late to lift it for this stride: as it begins)
			l.t = 0.0
			l.from = l.foot
			l.f0 = f
			l.aside = _clear(i, f) if i % 2 == 0 or (twin.t < 0.0 or twin.own) else twin.aside      # (the two together)
		var u: float = clampf((f - l.f0) / (1.0 - l.f0), 0.0, 1.0)
		var p := _lands(i, f) + (l.aside as Vector2)
		l.to = Vector3(p.x, p.y, s.place.z_at(p))
		l.foot = (l.from as Vector3).lerp(l.to, smoothstep(0.0, 1.0, u))
		l.foot.z += sin(PI * pow(u, 0.9)) * (5.0 if i % 4 < 2 else 4.2)


func _lands(i: int, f: float) -> Vector2:
	var t := (1.0 - f) * TAKES
	return g.pos + g.vel * (t + STANDS * TAKES * 0.5) + rest(i).rotated(g.yaw + s.spin * t)


## a step aside, if a trunk or a wall stands where it would come down
func _clear(i: int, f: float) -> Vector2:
	var p := _lands(i, f)
	var side := Vector2.from_angle(g.yaw + PI / 2.0)
	for a: float in [0.0, 1.4, -1.4, 2.8, -2.8, 4.2, -4.2]:
		var q := p + side * a
		var ok := true
		for h: int in s.round_[0]: ok = ok and (s._wall(h, q)[0] as float) > 1.1
		for t: int in s.round_[1]:
			if absf(s.trees[t * 3] - q.x) < 1.1 and absf(s.trees[t * 3 + 1] - q.y) < 1.1: ok = false; break
		if ok: return side * a
	return Vector2.ZERO


## its back: up when no foot is down, its nose up as the hind ones push and down as the fore ones catch it
func bob() -> float: return hard * (0.45 * cos(TAU * 2.0 * (ph - 0.42)) if g.freight == 2 else 1.25 * cos(TAU * (ph - 0.93)))
func nod() -> float: return hard * (0.02 * sin(TAU * 2.0 * ph) if g.freight == 2 else 0.13 * cos(TAU * (ph - 0.27)))


## which way a knee bends: up on eight legs; running, out to the side and away from the hull's middle
func knee(i: int, b: Basis) -> Vector3:
	if k <= 0.0: return Vector3.UP
	return Vector3.UP.lerp(b * Vector3(0.75 if i % 4 < 2 else -0.95, 0.35, -0.38 if i < 4 else 0.38).normalized(), smoothstep(0.0, 1.0, k))
