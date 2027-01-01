extends RefCounted
## Empty, the walking machine glides down from a hill (Adrian, 1 Jan 2027: "only without cargo... to have wings like the flying squirrels, to let itself
## down from the hill and land?"). F: it crouches, leaps, spreads its legs, and a skin opens between them. W: faster and steeper, S: slower, A D: round.
## Speed comes only of height: it never climbs. Near the ground it slows down by itself, lets its feet down and walks on. F again: it folds and drops.

const CROUCH := 0.55                     # s
const LEAP := 10.5                       # m/s upwards
const CRUISE := 20.0                     # m/s; with W, with S:
const FAST := 29.0
const SLOW := 14.5
const LANDS := 1.0                       # s from letting its feet down to standing on them
const SPREAD := [0.46, 1.14, 2.02, 2.70]      # rad from ahead: where its legs point then
const GRID := 7                          # the skin: so many points along a leg, and from one to the next

var s: RefCounted                        # spider.gd
var g: Node
var now := 0                             # 0 on the ground, 1 crouching, 2 in the air, 3 its feet coming down
var t := 0.0
var v := 0.0                             # m/s, over the ground
var bank := 0.0
var open := 0.0                          # how far the skin is out, 0..1
var dip := 0.0                           # m: crouching
var folded := false                      # (asked to come down)
var turned := false
var goal := Vector3.ZERO                 # where it will stand
var skin_n := []
var mat: ShaderMaterial
var from := Vector2.ZERO
var told := {"flights": 0, "far": 0.0, "fell": 0.0, "secs": 0.0, "top": 0.0}


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	mat = g._mat("sail", g.sun_dir)
	for k in 2:
		var n := MeshInstance3D.new()
		n.mesh = ArrayMesh.new()
		n.material_override = s.shade if k else mat
		n.layers = s.LAYER if k else 1
		n.extra_cull_margin = 60.0
		n.visible = false
		s.node.add_child(n)
		skin_n.append(n)


func on() -> bool: return now >= 2


func reset() -> void:
	now = 0; t = 0.0; open = 0.0; dip = 0.0; bank = 0.0; folded = false


func change() -> void:                                       # (F)
	if now == 2 and t > 1.0:
		folded = not folded
		return
	if now != 0: return
	var w := why()
	if w != "":
		s.rolls.tell(w)
		return
	now = 1
	t = 0.0


func why() -> String:
	if g.tons > (4.0 if s.parts.has("sail") else 0.01): return "Too heavy to glide: set down the %d container%s first (B)" % [s.crates.aboard().size(), "" if s.crates.aboard().size() == 1 else "s"]
	if s.crates.busy(): return "The container first"
	if not s.rolls.up() or s.rolls.ask: return "Up on its legs first (Q)"
	if s.deep > 0.4: return "The trees hold its legs: it cannot leap here"
	if s.wet > 1.0: return "It cannot leap out of the water"
	var fwd := Vector2.from_angle(g.yaw)
	for d: float in [30.0, 60.0, 90.0]:
		if s.place.z_at(g.pos + fwd * d) + s.HIGH > s.z + 6.0 - 0.27 * d: return "No drop ahead: turn it down the hill"
	return ""


## on the ground: crouching, or folding the skin after landing
func live(dt: float) -> void:
	if now >= 2: return
	if now == 1:
		t += dt
		dip = 4.2 * smoothstep(0.0, 1.0, t / CROUCH)
		if t >= CROUCH: _leap()
	else: dip = move_toward(dip, 0.0, dt * 6.0)
	open = move_toward(open, 0.0, dt * 1.3)


func _leap() -> void:
	now = 2
	t = 0.0
	v = maxf(s.speed, 9.0)
	s.vz = LEAP
	bank = 0.0
	folded = false
	dip = 0.0
	from = g.pos
	told.flights += 1
	told.start = s.z
	told.secs = 0.0
	for l: Dictionary in s.legs:
		l.slide = -1.0
		l.probe = false
		l.free = false
		l.t = -1.0
	s.since = 0.0
	g.dust.position = g._w(g.pos, s.place.z_at(g.pos) + 0.3)


func go(dt: float, gas: float, brk: float, turn: float) -> void:
	t += dt
	told.secs += dt
	s.since += dt
	s.clock += dt
	s.sway = s.sway.lerp(Vector2.ZERO, 1.0 - exp(-dt * 4.0))
	s.sway_v = Vector2.ZERO
	s.mired = 0.0
	s.loose = 0.0
	if now == 2: _fly(dt, gas, brk, turn)
	else: _land(dt)
	var fwd := Vector2.from_angle(g.yaw)
	g.vel = fwd * v
	g.pos += g.vel * dt
	s.z += s.vz * dt
	s.speed = v
	told.top = maxf(told.top, v)
	# it leans into its turn, its nose along its way
	var lean := Vector2(atan2(s.vz, maxf(v, 8.0)) * (0.55 if now == 2 else 0.1) + (0.16 if now == 3 else 0.0), -bank)
	s.tip_v += ((lean - s.tip) * 14.0 - s.tip_v * 6.5) * dt
	s.tip += s.tip_v * dt
	if now == 2: _spread(dt)


## near the edge of what is drawn, going out: which way it turns back (1 left, -1 right), 0 elsewhere
func _inward() -> float:
	var p: Object = s.place
	var vh: float = p.d.far[3] if p.d.has("far") else p.size * 0.573576436
	var mid := Vector2(p.u0 + p.size / 2.0, (p.v0 + vh / 2.0 - p.z_at(g.pos) * 0.819152044) / 0.573576436)
	var half := Vector2(p.size / 2.0, vh / 2.0 / 0.573576436) - Vector2(170, 170)
	var o: Vector2 = g.pos - mid
	var out := Vector2(signf(o.x) if absf(o.x) > half.x else 0.0, signf(o.y) if absf(o.y) > half.y else 0.0)
	var fwd := Vector2.from_angle(g.yaw)
	if out == Vector2.ZERO or fwd.dot(out.normalized()) < -0.25: return 0.0
	return 1.0 if fwd.cross(-out) >= 0.0 else -1.0


func height() -> float: return s.z - s.place.z_at(g.pos) - s.HIGH


func _fly(dt: float, gas: float, brk: float, turn: float) -> void:
	open = move_toward(open, 0.0 if folded else 1.0, dt / 0.75) if t > 0.25 else 0.0
	var want := CRUISE + (FAST - CRUISE) * gas - (CRUISE - SLOW) * brk
	var h := height()
	want = lerpf(SLOW, want, smoothstep(6.0, 30.0, h))       # (near the ground it slows down)
	var dv := clampf((want - v) * 0.7, -4.5, 5.0) * open
	if dv > 0.0: dv *= 0.12 + 0.88 * smoothstep(8.0, 40.0, h)  # (no dive for speed just after the leap)
	if t < 0.6: v = move_toward(v, maxf(v, 16.0), dt * 14.0)   # (its legs push it forwards too)
	v += dv * dt
	var sink := 2.9 + 0.036 * pow(v - 17.0, 2)               # (what it pays in height for its speed, and for gaining more)
	sink *= 1.0 + 1.2 * bank * bank
	if s.parts.has("sail"): sink *= 0.66 * (1.0 + 0.5 * clampf(g.tons / 3.5, 0.0, 1.0))
	var to := clampf(-sink - v * dv / 9.81, -13.0, 1.5)
	s.vz -= 9.81 * (1.0 - open) * dt
	s.vz = maxf(lerpf(s.vz, to, 1.0 - exp(-dt * 1.9 * open)), -17.0)
	var home := _inward()
	if home != 0.0:
		turn = home
		if not turned: s.rolls.tell("The edge of the map: it turns back")
	turned = home != 0.0
	bank = lerpf(bank, turn * 0.58 * open, 1.0 - exp(-dt * 2.2))
	s.spin = 9.81 * tan(bank) / maxf(v, 11.0)
	g.yaw = wrapf(g.yaw + s.spin * dt, -PI, PI)
	if t < 0.5: return
	var q: Vector2 = g.pos + Vector2.from_angle(g.yaw) * v * LANDS * 0.9
	if s.z + s.vz * LANDS * 0.8 <= _floor(q) or s.z - s.place.z_at(g.pos) < 9.5: _down(q)


## how high it will stand at q: over the ground, its houses, its trees
func _floor(q: Vector2) -> float:
	var was: Vector2 = g.pos
	var vel: Vector2 = g.vel
	g.pos = q
	g.vel = Vector2.ZERO
	s.round_at = Vector2.INF
	s.need_at = -1.0
	s._look()
	var z: float = maxf(s.place.z_at(q) + s.HIGH, s._need())
	g.pos = was
	g.vel = vel
	s.round_at = Vector2.INF
	s.need_at = -1.0
	return z


func _down(q: Vector2) -> void:                              # its feet: each to its own place, chosen now
	now = 3
	t = 0.0
	told.down = [height(), _floor(q) - s.place.z_at(q) - s.HIGH, s.place.z_at(q) - s.place.z_at(g.pos), s.vz]
	goal = Vector3(q.x, q.y, _floor(q))
	var was: Vector2 = g.pos
	var z: float = s.z
	g.pos = q
	s.z = goal.z
	s.round_at = Vector2.INF
	for i in 8:
		var l: Dictionary = s.legs[i]
		var p: Vector2 = s._room(l, q + (l.rest as Vector2 + Vector2(2.5, 0)).rotated(g.yaw), q, g.yaw)
		l.from = l.foot
		l.to = Vector3(p.x, p.y, s.place.z_at(p))
		l.t = 0.0
		l.late = 0.05 * (i % 4)
		l.long = LANDS - 0.22
	g.pos = was
	s.z = z
	s.round_at = Vector2.INF


func _land(dt: float) -> void:
	var left := maxf(LANDS - t, 0.16)
	var fwd := Vector2.from_angle(g.yaw)
	var far: float = (Vector2(goal.x, goal.y) - g.pos).dot(fwd)
	v = lerpf(v, clampf(far / left, 7.0, 24.0), 1.0 - exp(-dt * 5.0))
	s.vz = lerpf(s.vz, clampf((goal.z - s.z) / left, -15.0, 9.0), 1.0 - exp(-dt * 7.0))
	bank = lerpf(bank, 0.0, 1.0 - exp(-dt * 5.0))
	s.spin = move_toward(s.spin, 0.0, dt)
	open = move_toward(open, 0.55, dt * 0.6)                 # (it holds the air as long as it can)
	var busy := false
	for l: Dictionary in s.legs:
		if l.t < 0.0: continue
		l.t += dt
		var k := clampf((l.t - l.late) / l.long, 0.0, 1.0)
		if k <= 0.0: l.foot += Vector3(g.vel.x, g.vel.y, s.vz) * dt; l.from = l.foot
		else: l.foot = (l.from as Vector3).lerp(l.to, k * k * (2.0 - k))
		if k >= 1.0:
			l.foot = l.to
			l.t = -1.0
			l.tries = 0
			if s.since > 0.1:
				s.since = 0.0
				g.dust.position = g._w(Vector2(l.to.x, l.to.y), l.to.z + 0.3)
		else: busy = true
	if busy: return
	now = 0
	v = minf(v, 12.0)
	s.speed = v
	s.vz = clampf(s.vz, -7.0, 0.0)
	s.round_at = Vector2.INF
	s.need_at = -1.0
	told.far = from.distance_to(g.pos)
	told.fell = told.start - s.z
	s.rolls.tell("Landed: %d m, %d m lower" % [roundi(told.far), roundi(told.fell)])


## its legs out to the sides, still pushing the ground as it leaps
func _spread(dt: float) -> void:
	var tilt := Vector2(tan(clampf(s.tip.x, -0.7, 0.7)), tan(clampf(s.tip.y, -0.7, 0.7)))
	for i in 8:
		var l: Dictionary = s.legs[i]
		var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
		var at := Vector3(hip.x, hip.y, s.z)
		if not l.free:
			if (l.foot as Vector3).distance_to(at) < 29.5 and t < 0.6: continue
			l.free = true
		l.t = 0.0                                            # (none stands)
		l.foot += Vector3(g.vel.x, g.vel.y, s.vz) * dt
		var a: float = SPREAD[i % 4] * (1.0 if i < 4 else -1.0)
		var r := lerpf(20.0, 30.6, open)
		var o: Vector2 = l.hip + Vector2.from_angle(a) * r
		var wave := 0.35 * sin(s.clock * 3.1 + i * 1.3) * open
		var w := o.rotated(g.yaw)
		var to := Vector3(g.pos.x + w.x, g.pos.y + w.y, s.z - lerpf(9.0, 3.0, open) + o.x * tilt.x + o.y * tilt.y + wave)
		l.foot += ((to - l.foot) as Vector3).limit_length(8.0) * (1.0 - exp(-dt * 4.5))      # (no quicker than a leg swings)
		var far: Vector3 = l.foot - at
		if far.length() > 32.0: l.foot = at + far.normalized() * 32.0


# --- the skin between its legs

func draw() -> void:
	for n: MeshInstance3D in skin_n: n.visible = open > 0.03
	if open <= 0.03: return
	var v_ := PackedVector3Array()
	var n_ := PackedVector3Array()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	var up: Vector3 = s.hull.transform.basis.y.normalized()
	for pair: Vector2i in [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 7), Vector2i(7, 6), Vector2i(6, 5), Vector2i(5, 4)]:
		var first := v_.size()
		for a in GRID:
			for b in GRID:
				var w := float(b) / (GRID - 1)
				var u := float(a) / (GRID - 1) * 0.97 * open * (1.0 - 0.20 * sin(PI * w))
				var p := _along(pair.x, u).lerp(_along(pair.y, u), w)
				p += up * (sin(PI * w) * sin(PI * minf(u * 1.1, 1.0)) * (1.9 + 0.25 * sin(s.clock * 9.0 + a + b * 0.7)) * open - 0.45)
				v_.append(p)
				uv.append(Vector2(w, u))
		for a in GRID:
			for b in GRID:
				var i := func(x: int, y: int) -> Vector3: return v_[first + clampi(x, 0, GRID - 1) * GRID + clampi(y, 0, GRID - 1)]
				var n: Vector3 = (i.call(a + 1, b) - i.call(a - 1, b)).cross(i.call(a, b + 1) - i.call(a, b - 1)).normalized()
				n_.append(n if n.dot(up) > 0.0 else -n)
		for a in GRID - 1:
			for b in GRID - 1:
				var q := first + a * GRID + b
				ids.append_array([q, q + 1, q + GRID, q + 1, q + GRID + 1, q + GRID])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v_
	arr[Mesh.ARRAY_NORMAL] = n_
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ids
	var m: ArrayMesh = skin_n[0].mesh
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	skin_n[1].mesh = m


func _along(i: int, u: float) -> Vector3:                    # from a leg's hip to its tip
	var d: Array = s.drawn[i]
	return (d[0] as Vector3).lerp(d[1], u / 0.42) if u < 0.42 else (d[1] as Vector3).lerp(d[2], (u - 0.42) / 0.58)
