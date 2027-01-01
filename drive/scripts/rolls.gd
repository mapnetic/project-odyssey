extends RefCounted
## The walking machine on wheels (Adrian, 30 Dec 2026: "let it have wheels too... the legs let the body down, they lift and fold... and the machine goes on
## wheels"): Q, standing still: the hull comes down on six wheels, its legs lift off one after the other and fold back along it; Q again: they reach out, take
## their places, lift it. On wheels it is fast, and what stands (houses, trees) stops it; hedges and fences pass under it. spider.gd has the legs.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const K := 3.0                           # (spider.gd's)
const R := 2.2                           # m, a wheel
const AXLES := [1.95, 0.0, -1.95]       # x K
const OUT := Vector2(1.18, -0.95)        # where a wheel is, down: to the side, up (x K); drawn in, inside the hull:
const IN := Vector2(0.90, -0.25)
const HIGH := 5.05                       # m, the hull's middle over the ground, on wheels
const HALF := Vector2(9.6, 4.0)          # the room it takes, round at its ends: it slides off what it touches with a corner
const FAST := [25.0, 22.0, 18.0]         # m/s, by the load; on grass half of it, on bare earth three quarters
const TAKES := 4.2                       # s, from legs to wheels
const LOWERS := 1.7                      # s of them the hull comes down; the legs fold after it
# the folded legs of its left side, from the front one back: from the hip to the knee, from the knee to the toe (their ways; x forward, y left, z up)
const FOLDS := {
	"fins": [[Vector3(-1, 0.01, 0.62), Vector3(1, 0.01, -0.68)], [Vector3(-1, 0.01, 0.62), Vector3(1, 0.01, -0.68)], [Vector3(-1, 0.01, 0.62), Vector3(1, 0.01, -0.68)], [Vector3(-1, 0.01, 0.62), Vector3(1, 0.01, -0.68)]],
	"low": [[Vector3(-1, 0.01, 0.36), Vector3(1, 0.01, -0.40)], [Vector3(-1, 0.01, 0.36), Vector3(1, 0.01, -0.40)], [Vector3(-1, 0.01, 0.36), Vector3(1, 0.01, -0.40)], [Vector3(-1, 0.01, 0.36), Vector3(1, 0.01, -0.40)]]}
const STEEPEST := 0.45                   # (it changes on no steeper ground)

var s: RefCounted                        # spider.gd
var g: Node
var ask := false                         # wants to change, still going
var want := false                        # on wheels, or on the way there
var t := 0.0
var steer := 0.0
var turned := 0.0
var said := ""                           # why not
var said_t := 0.0
var wheel_m := MultiMesh.new()
var arm_m := MultiMesh.new()
var folds := "low"
var told := {"hits": 0, "in": 0.0, "off": 0.0}      # (for the trial)


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	wheel_m.mesh = Mesh_.new().wheel()
	arm_m.mesh = Mesh_.new().arm()
	for m: MultiMesh in [wheel_m, arm_m]:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.instance_count = 6
		m.visible_instance_count = 0


func down() -> bool: return want and t >= TAKES              # on its wheels, all of it
func up() -> bool: return not want and t <= 0.0


func change() -> void:                                       # (Q)
	if s.glide.now != 0: return
	if ask:
		ask = false
		return
	if not up() and not down():                              # (half way: back again)
		if want: _reach()
		want = not want
		return
	ask = true


func reset() -> void:                                        # (set down somewhere else)
	ask = false
	steer = 0.0
	if want: t = TAKES
	else: t = 0.0


func tell(why: String) -> void:
	said = why
	said_t = 3.0


## what keeps it from coming down here ("" nothing)
func room() -> String:
	var p := _plane()
	if Vector2(p.y, p.z).length() > STEEPEST: return "Too steep to come down on wheels"
	for e: float in p_off: if absf(e) > 1.3: return "Too uneven to come down on wheels"
	var hit := _touches(0.5)
	if not hit.is_empty(): return "No room for the wheels: a house" if hit[2] >= 0 else "No room for the wheels: trees"
	return ""


func live(dt: float) -> void:                                # (every step, before the legs')
	said_t = maxf(0.0, said_t - dt)
	if not ask or absf(s.speed) > 0.3: return
	if up():
		var why := room()
		if why != "":
			ask = false
			tell(why)
			return
		for l: Dictionary in s.legs: if l.t >= 0.0: return   # (all its feet down first)
		ask = false
		want = true
	else:
		ask = false
		_reach()
		want = false


## where its feet will stand once it is up
func _reach() -> void:
	var z: float = s.z
	s.z = s.place.z_at(g.pos) + s.HIGH
	for l: Dictionary in s.legs:
		var p: Vector2 = s._room(l, g.pos + (l.rest as Vector2).rotated(g.yaw), g.pos, g.yaw)
		l.foot = Vector3(p.x, p.y, s.place.z_at(p))
		l.t = -1.0
	s.z = z


func go(dt: float, gas: float, brk: float, turn: float, stay: bool) -> void:
	var was := t
	t = move_toward(t, TAKES if want else 0.0, dt)
	if down(): _drive(dt, gas, brk, turn, stay)
	else:
		s.speed = move_toward(s.speed, 0.0, dt * 12.0)
		steer = move_toward(steer, 0.0, dt)
		s.spin = 0.0
		g.vel = Vector2.from_angle(g.yaw) * s.speed
		g.pos += g.vel * dt
	var low := smoothstep(0.0, LOWERS, t)
	if was < LOWERS and t >= LOWERS:                         # (it is down: the dust, the springs)
		s.since = -0.4
		g.dust.position = g._w(g.pos, s.place.z_at(g.pos) + 0.3)
		s.vz -= 1.6
	var p := _plane()
	var to: float = lerpf(s._over(), p.x + HIGH, low)
	var stiff := lerpf(20.0, 55.0, low)
	s.vz += ((to - s.z) * stiff - s.vz * lerpf(8.0, 9.0, low)) * dt
	s.z += s.vz * dt
	var lean: Vector2 = (s._lean() as Vector2).lerp(Vector2(atan(p.y), atan(p.z)) + Vector2(gone * 0.006, side * 0.008), low)
	s.tip_v += ((lean - s.tip) * lerpf(15.0, 45.0, low) - s.tip_v * lerpf(5.2, 8.0, low)) * dt
	s.tip += s.tip_v * dt
	s.since += dt
	s.clock += dt


var gone := 0.0                                              # how hard it gathers way, how hard it turns (m/s2)
var side := 0.0
var p_off := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]                  # each wheel's ground against their plane


## the ground under its six wheels: how high, its slope along it and across, to the left
func _plane() -> Vector3:
	var fwd := Vector2.from_angle(g.yaw)
	var left := Vector2(-fwd.y, fwd.x)
	var h := []
	var mid := 0.0
	var a := 0.0
	var b := 0.0
	for i in 6:
		var x: float = AXLES[i >> 1] * K
		var y: float = OUT.x * K * (1.0 if i % 2 == 0 else -1.0)
		h.append(s.place.z_at(g.pos + fwd * x + left * y))
		mid += h[i] / 6.0
		a += h[i] * x
		b += h[i] * y
	var xm: float = (AXLES[0] + AXLES[1] + AXLES[2]) / 3.0 * K
	var sq := 0.0
	for x: float in AXLES: sq += 2.0 * pow(x * K - xm, 2)
	a = (a - 6.0 * xm * mid) / sq
	mid -= a * xm                                            # (under its middle)
	b /= 6.0 * pow(OUT.x * K, 2)
	for i in 6: p_off[i] = h[i] - mid - a * AXLES[i >> 1] * K - b * OUT.x * K * (1.0 if i % 2 == 0 else -1.0)
	return Vector3(mid, a, b)


func _drive(dt: float, gas: float, brk: float, turn: float, stay: bool) -> void:
	var v: float = s.speed
	var p := _plane()
	var road: int = s.place.state_at(g.pos)
	var soft := road < 3                                     # (the grass, what is left of a road under it, bare earth)
	var most: float = s.by_load(FAST) * ([0.5, 0.5, 0.75, 1.0][road] as float) * (1.0 - 0.35 * s.mired)
	var heavy: float = 1.0 + 0.9 * s.heavy
	var acc := 0.0
	if ask or stay: acc = -signf(v) * 8.0
	elif brk > 0.05 and v > 0.4: acc = -9.0 * brk
	elif brk > 0.05: acc = -3.0 * brk if v > -5.0 else 0.0
	elif gas > 0.05 and v < -0.4: acc = 9.0 * gas
	elif gas > 0.05: acc = 5.2 / heavy * gas * clampf((most - v) / (4.0 if v < most + 1.0 else 1.5), -1.0, 1.0)
	else: acc = -signf(v) * minf(1.2, absf(v) * 2.0)
	var idle := gas < 0.05 and brk < 0.05 or stay or ask
	if not (idle and absf(v) < 0.6): acc -= 9.81 * 0.75 * p.y / sqrt(1.0 + p.y * p.y)
	var next := v + acc * dt
	if idle and (absf(v) < 0.6 or signf(next) != signf(v)): next = move_toward(v, 0.0, dt * 4.0)
	gone = lerpf(gone, (next - v) / dt, 1.0 - exp(-dt * 8.0))
	s.speed = next
	v = next
	# the first axle steers, the last one against it: it turns in 13 m; no harder than its load bears
	var most_k := minf(tan(0.42) / (AXLES[0] * K), (3.6 if soft else 4.6) / maxf(v * v, 1.0))
	var ask_k := turn * most_k
	steer = move_toward(steer, atan(ask_k * AXLES[0] * K), dt * lerpf(0.9, 0.25, clampf(absf(v) / 20.0, 0.0, 1.0)))
	var bend := tan(steer) / (AXLES[0] * K)
	s.spin = v * bend
	side = lerpf(side, v * v * bend, 1.0 - exp(-dt * 6.0))
	g.yaw = wrapf(g.yaw + s.spin * dt, -PI, PI)
	g.vel = Vector2.from_angle(g.yaw) * v
	g.pos += g.vel * dt
	turned += v / R * dt
	for e: float in p_off: told.off = maxf(told.off, absf(e))
	_bump(dt)
	if soft and absf(v) > 5.0 and s.since > 0.12:
		s.since = 0.0
		g.dust.position = g._w(g.pos - Vector2.from_angle(g.yaw) * AXLES[0] * K, s.place.z_at(g.pos) + 0.3)


## a house or a trunk within its room, the deepest in: [the way out, how far, the house or -1]
func _touches(more := 0.0) -> Array:
	s._look()
	var got := []
	var wide := HALF.y + more
	var long := HALF.x - HALF.y
	for i: int in s.round_[1]:
		var q: Vector2 = (Vector2(s.trees[i * 3], s.trees[i * 3 + 1]) - g.pos).rotated(-g.yaw)
		if absf(q.y) > wide + 0.3 or absf(q.x) > long + wide + 0.3: continue
		q.x -= clampf(q.x, -long, long)
		var d := wide + 0.3 - q.length()
		if d > 0.0 and (got.is_empty() or d > got[1]): got = [(-q.normalized()).rotated(g.yaw) if q != Vector2.ZERO else Vector2.RIGHT, d, -1]
	for i: int in (s.place.wood.at(g.pos, long + wide + 1.0) if s.place.wood else PackedInt32Array()):
		var q := (Vector2(s.place.wood.t[i * 7 + 1], s.place.wood.t[i * 7 + 2]) - (g.pos as Vector2)).rotated(-g.yaw)
		q.x -= clampf(q.x, -long, long)
		var d := wide + 0.2 - q.length()
		if d > 0.0 and (got.is_empty() or d > got[1]): got = [(-q.normalized()).rotated(g.yaw) if q != Vector2.ZERO else Vector2.RIGHT, d, -1]
	for b: Dictionary in s.crates.standing():                # (a container: as a thick trunk)
		var q: Vector2 = (b.pos - g.pos).rotated(-g.yaw)
		q.x -= clampf(q.x, -long, long)
		var d := wide + 2.6 - q.length()
		if d > 0.0 and (got.is_empty() or d > got[1]): got = [(-q.normalized()).rotated(g.yaw) if q != Vector2.ZERO else Vector2.RIGHT, d, -2]
	for h: int in s.round_[0]:
		if Vector2(s.homes[h * 6], s.homes[h * 6 + 1]).distance_to(g.pos) > 11.5 + s.homes[h * 6 + 2] + s.homes[h * 6 + 3]: continue
		for k in 9:
			var w: Array = s._wall(h, g.pos + Vector2(long * (k - 4.0) / 4.0, 0).rotated(g.yaw))
			if w[0] < wide and (got.is_empty() or wide - w[0] > got[1]): got = [w[1], wide - w[0], h]
	return got


func _bump(_dt: float) -> void:
	var fwd := Vector2.from_angle(g.yaw)
	for k in 3:
		var hit := _touches()
		if hit.is_empty(): return
		var n: Vector2 = hit[0]
		told["in"] = maxf(told["in"], hit[1])
		g.pos += n * minf(hit[1] + 0.01, 0.6)
		var into := -n.dot(fwd) * float(s.speed)             # how fast it went at it
		if into > 0.0:
			var new_: bool = s.clock - s.touched.get(hit[2], -9.0) > 0.6
			s.touched[hit[2]] = s.clock
			s.speed *= 1.0 - pow(n.dot(fwd), 2)              # (what is left slides along)
			g.yaw += signf(fwd.cross(n) * s.speed) * 0.004
			if new_ and into > 1.2:
				told.hits += 1
				s.tip_v.x -= signf(s.speed) * minf(into, 12.0) * 0.03
				if hit[2] >= 0:
					s.hurt[hit[2]] = s.hurt.get(hit[2], 0.0) + into
					s._rubble(g.pos - n * HALF.x * 0.9, n)
					s.tell.text = "Houses damaged: %d" % s.hurt.size()
	g.vel = Vector2.from_angle(g.yaw) * float(s.speed)


# --- how it is drawn

## how far leg i is folded, 0 to 1: from the front back, one side and the other in turn
func fold(i: int) -> float:
	var nth := (i % 4) * 2 + (i >> 2)
	return smoothstep(0.0, 1.0, clampf((t - LOWERS + 0.1 - nth * 0.2) / 1.2, 0.0, 1.0))


## a leg's two pieces, folded so far: the way of its upper one, of its lower one
func pose(i: int, k: float, b: Basis, d0: Vector3, l0: Vector3) -> Array:
	var y := 1.0 if i < 4 else -1.0
	var d := (FOLDS[folds][i % 4][0] as Vector3).normalized()
	var l := (FOLDS[folds][i % 4][1] as Vector3).normalized()
	var d1 := b * Vector3(d.x, d.z, -y * d.y)
	var l1 := b * Vector3(l.x, l.z, -y * l.y)
	var over := Vector3.UP * sin(PI * k) * 0.55              # (they go up and over, not through what stands beside)
	return [(d0.slerp(d1, k) + over).normalized(), (l0.slerp(l1, k) + over * 0.6).normalized()]


func draw(b: Basis, at: Vector3) -> void:
	var n := 6 if t > 0.0 else 0
	if wheel_m.visible_instance_count != n:
		wheel_m.visible_instance_count = n
		arm_m.visible_instance_count = n
	if n == 0: return
	var e := smoothstep(0.25, LOWERS - 0.2, t)
	for i in 6:
		var y := 1.0 if i % 2 == 0 else -1.0
		var x: float = AXLES[i >> 1]
		var o := IN.lerp(OUT, e)
		var hub := at + b * (Vector3(x, o.y, -y * o.x) * K)
		if e > 0.0:                                          # (each on its own ground)
			var on := Vector2(hub.x, -hub.z) + Vector2(g.org.x, g.org.y)
			var d: float = g._w(on, s.place.z_at(on)).y + R - hub.y
			hub.y += clampf(d, -1.0, 1.3) * smoothstep(LOWERS - 0.7, LOWERS, t)
		var turn_ := steer * (1.0 if i < 2 else 0.0 if i < 4 else -1.0)
		var f := R / Mesh_.T_R
		wheel_m.set_instance_transform(i, Transform3D((b * Basis(Vector3.UP, turn_) * Basis(Vector3(0, 0, 1), -turned)).scaled_local(Vector3(f, f, 0.65 / Mesh_.T_WIDE)), hub))
		var from := at + b * (Vector3(x, -0.35, -y * 0.55) * K)
		var w := hub - from
		var ax := w.normalized()
		var sd := (b * Vector3(1, 0, 0)).cross(ax).normalized()
		arm_m.set_instance_transform(i, Transform3D(Basis(ax * w.length(), sd * K, ax.cross(sd) * K), from))
