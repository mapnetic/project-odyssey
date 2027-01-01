extends RefCounted
## The walking machine's two round drones (Adrian, 30 Dec 2026: "the machine is wide and big... it doesn't clear the road itself... it lets out two small
## drones, like balls maybe, and they follow the plan of the roads and do the job"). X lets them fall from under the hull: they roll to the nearest lost
## road and along it, by the map's lines. Without materials both clear it to bare earth; with a container that is not empty (crates.gd) the second one lays the road behind
## the first. I beside a house, a container set down near it: they carry from one to the other until it stands. I beside a house under the woods sends them round it, to clear it. A charge is good for some 300 m; then they come back under the machine, are lifted in, charged, and go out again while there is work in reach.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const R := 1.2                           # m
const CHARGE := 320.0                    # m of work; rolling without work takes half
const WORKS := 5.0                       # m/s
const ROLLS := 9.0
const NEAR := 120.0                      # m: so far from the machine they look for a road
const MAP := 520.0                       # m round the machine: the roads they know
const LOAD := 0.25                       # t it carries at once to a house being built
const STEP := 3.0                        # m between two points of a road
enum {IN, FALL, GO, HOME, LIFT, CUT}

var s: RefCounted                        # spider.gd
var g: Node
var out := false                         # they are to be out
var balls: Array[Dictionary] = []
var at := PackedVector2Array()           # the roads round the machine: points,
var next := []                           # those each leads to,
var is_ := PackedInt32Array()            # what is there: -1 not asked yet, 0 nothing to do, 1 lost, 2 cleared, 3 as it should be
var middle := Vector2.INF
var pictured := {}                       # Vector2i: has this square its lost roads?
var root := Node3D.new()
var line := Label.new()
var clock := 0.0
var job := {}                            # the house they clear: {house, all, done}
var auto := -1.0                         # (--balls <s>: let out by themselves then)
var told := {"cleared": 0, "laid": 0, "hops": 0, "trips": 0, "in": 0.0}      # (for the trial)


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	var cm := Mesh_.new()
	var shell := cm.ball()
	cm = Mesh_.new()
	var belt := cm.belt()
	var flat := ArrayMesh.new()                              # (its shadow)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var ink := Color(0.03, 0.04, 0.05, 0.85)
	arr[Mesh.ARRAY_COLOR] = PackedColorArray([ink, ink, ink, ink])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for n in 2:
		var b := {"n": n, "now": IN, "pos": Vector2.ZERO, "z": 0.0, "vz": 0.0, "yaw": 0.0, "v": 0.0, "roll": 0.0, "left": CHARGE, "way": PackedInt32Array(),
			"node": -1, "load": 0.0, "hop": 0.0, "slow": 0.0, "since": 0.0, "wait": 0.0, "busy": false, "ring": PackedVector2Array(), "on": false, "late": 0.0, "node3": Node3D.new(), "mats": []}
		var mat: ShaderMaterial = _own("car")
		mat.set_shader_parameter("paint", Color(0.50, 0.21, 0.07))
		var dark: ShaderMaterial = _own("mark")
		dark.set_shader_parameter("puff", 1.0)
		var dusty: ShaderMaterial = _own("mark")
		dusty.set_shader_parameter("puff", 1.0)
		b.mats = [mat, dark, dusty]
		b.shell = _put(shell, mat)
		b.belt = _put(belt, mat)
		if s.skin.on:                                        # (as Blender made them)
			var worn: ShaderMaterial = s.skin.dress(_own("machine"), "ball")
			b.mats.append(worn)
			s.plain.append([b.shell, shell, s.skin.mesh.ball, mat, worn])
			s.plain.append([b.belt, belt, s.skin.mesh.belt, mat, worn])
		b.shadow = _put(flat, dark)
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.62, 0.10)
		var lamp := SphereMesh.new()
		lamp.radius = 0.20; lamp.height = 0.40; lamp.radial_segments = 8; lamp.rings = 4
		b.lamp = _put(lamp, lm)
		b.dust = _dust(false, dusty)
		b.chips = _dust(true, dusty)
		balls.append(b)
	g.add_child(root)
	line.position = Vector2(24, 52)
	line.add_theme_font_size_override("font_size", 17)
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	line.add_theme_constant_override("outline_size", 6)
	var over := CanvasLayer.new()
	over.add_child(line)
	root.add_child(over)
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1: if a[i] == "--balls": auto = float(a[i + 1])


func _own(name: String) -> ShaderMaterial:                   # (its square's pictures, not those round the machine: _paint)
	var m: ShaderMaterial = g._mat(name, g.sun_dir)
	g.mats.erase(m)
	return m


func _put(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.visible = false
	root.add_child(n)
	return n


func _dust(few: bool, mat: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = g.dust.mesh
	p.material_override = mat
	p.amount = 60 if few else 36
	p.lifetime = 0.7 if few else 1.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.1, 1.2)
	p.direction = Vector3(-0.8, 1.0, 0)
	p.spread = 50.0
	p.initial_velocity_min = 2.5 if few else 0.6
	p.initial_velocity_max = 5.5 if few else 1.8
	p.gravity = Vector3(0, -9.0, 0) if few else Vector3(-0.5, 0.2, 0)
	p.scale_amount_min = 0.25 if few else 1.4
	p.scale_amount_max = 0.55 if few else 2.8
	if not few: p.scale_amount_curve = g.dust.scale_amount_curve
	var gr := Gradient.new()
	gr.set_color(0, Color(0.17, 0.15, 0.06, 1.0) if few else Color(0.50, 0.41, 0.29, 0.55))
	gr.set_color(1, Color(0.24, 0.19, 0.10, 0.9) if few else Color(0.55, 0.47, 0.36, 0.0))
	p.color_ramp = gr
	p.emitting = false
	root.add_child(p)
	return p


# --- the roads they know

func _map() -> void:
	middle = g.pos
	at.clear()
	next.clear()
	var of := {}                                             # (two roads that share a point meet there)
	var ends := PackedInt32Array()
	for r: Array in s.place.d.roads:
		var was := -1
		for i in r.size():
			var p := Vector2(r[i][0], r[i][1])
			var q := Vector2(r[i - 1][0], r[i - 1][1]) if i > 0 else p
			if absf(p.x - middle.x) > MAP or absf(p.y - middle.y) > MAP:
				was = -1
				continue
			var parts := maxi(1, ceili(q.distance_to(p) / STEP)) if was >= 0 else 1
			for k in range(1, parts + 1):
				var c := q.lerp(p, float(k) / parts)
				var key := Vector2i((c * 10.0).round())
				var n: int = of.get(key, -1)
				if n < 0:
					n = at.size()
					of[key] = n
					at.append(c)
					next.append(PackedInt32Array())
				if was >= 0 and was != n:
					if not next[was].has(n): next[was].append(n)
					if not next[n].has(was): next[n].append(was)
				was = n
	for n in at.size(): if next[n].size() == 1: ends.append(n)
	for n: int in ends:                                      # (an end that stops short of another road)
		var best := -1
		for m in at.size():
			if m != n and at[m].distance_to(at[n]) < (5.0 if best < 0 else at[best].distance_to(at[n])) and not next[n].has(m) and not next[next[n][0]].has(m): best = m
		if best >= 0:
			next[n].append(best)
			next[best].append(n)
	is_.resize(at.size())
	is_.fill(-1)


func _what(n: int) -> int:
	if is_[n] < 0:
		var p := at[n]
		var k := Vector2i((Vector2(p.x, p.y * s.place.SP + s.place.z_at(p) * s.place.CP) / s.place.side).floor())
		if not pictured.has(k): pictured[k] = FileAccess.file_exists("%s/s/%d_%d_lost.webp" % [s.place.d.dir, k.x, k.y])
		is_[n] = s.place.state_at(p) if pictured[k] else 0
	return is_[n]


func _lays(b: Dictionary) -> bool: return b.n == 1 and not s.crates.for_roads().is_empty()


func _wants(b: Dictionary, n: int) -> bool:
	var o := balls[1 - b.n]
	if o.now == GO and not o.way.is_empty() and o.way[-1] == n: return false                # (the other one goes there)
	return _what(n) == (2 if _lays(b) else 1)


## the way along the roads from a point to the nearest one that `good` says yes to; empty: there is none
func _path(from: int, good: Callable, most := 4000) -> PackedInt32Array:
	var back := {from: -1}
	var todo := PackedInt32Array([from])
	var i := 0
	while i < todo.size() and i < most:
		var n := todo[i]
		i += 1
		if n != from and good.call(n):
			var got := PackedInt32Array()
			while n != from:
				got.append(n)
				n = back[n]
			got.reverse()
			return got
		for m: int in next[n]:
			if not back.has(m):
				back[m] = n
				todo.append(m)
	return PackedInt32Array()


## the nearest point of the roads that b has work on; -1: none near
func _first(b: Dictionary) -> int:
	var near := []
	for n in at.size():
		var d := at[n].distance_to(b.pos)
		if d < NEAR: near.append([d + (0.0 if s.place.wood.at(at[n], 6.0).size() > 2 else 1000.0), n])      # (the forest's first)
	near.sort()
	for a: Array in near: if _wants(b, a[1]): return a[1]
	return -1


# --- what they do

func change() -> void:                                       # (X)
	if out:
		out = false
		for b in balls: if b.now == GO: _home(b)
		return
	if not s.place.lost:
		s.rolls.tell("The roads are all there")
		return
	if balls.all(func(b: Dictionary) -> bool: return b.now == IN) or middle == Vector2.INF: _map()
	for b in balls: b.pos = g.pos if b.now == IN else b.pos
	if _first(balls[0]) < 0 and not (_lays(balls[1]) and _first(balls[1]) >= 0):
		s.rolls.tell("No old road within %d m" % NEAR)
		return
	out = true
	balls[0].wait = 0.0
	balls[1].wait = 0.7


## the woods over a house: both round it, half of the way each; what to tell of it
func cut(i: int) -> String:
	if not job.is_empty(): return "The drones are still at a house"
	var h: Dictionary = s.place.houses.all[i]
	var ring := PackedVector2Array()
	for n in 16:
		var way := Vector2.from_angle(TAU * n / 16.0)
		var p: Vector2 = h.at
		for k in 80:
			var least := INF
			for w: Variant in h.homes: least = minf(least, s._wall(int(w), p)[0])
			if least > 4.0: break
			p += way * 0.5
		ring.append(p)
	var from := 0
	for n in 16: if ring[n].distance_to(g.pos) < ring[from].distance_to(g.pos): from = n
	for b in balls:
		b.ring = PackedVector2Array()
		for n in 9: b.ring.append(ring[(from + 8 * b.n + n) % 16])
		b.on = false
		b.late = 0.0
		if b.now in [GO, HOME, LIFT]:
			b.now = CUT
			b.way = PackedInt32Array()
			b.node = -1
		b.wait = 0.5 * b.n
	job = {"house": i, "all": 18, "done": 0, "from": [(ring[from] - h.at as Vector2).angle(), (ring[(from + 8) % 16] - h.at as Vector2).angle()]}
	return "The drones clear the woods from this house"


## a house built out of a container near it: the two carry from one to the other until it stands, or the container is empty
func build(i: int, box: Dictionary) -> void:
	var h: Dictionary = s.place.houses.all[i]
	job = {"build": i, "box": box, "at": h.at, "homes": h.homes}
	for b in balls:
		b.load = 0.0
		b.ring = PackedVector2Array([s.crates.beside(box, h.at)])
		b.on = false
		b.late = 0.0
		if b.now in [GO, HOME, LIFT]:
			b.now = CUT
			b.way = PackedInt32Array()
			b.node = -1
		b.wait = 1.2 * b.n


## where it unloads: by the house, each on its own side of the way from the container
func _site(b: Dictionary) -> Vector2:
	var from: Vector2 = job.box.pos
	var way: Vector2 = (from - job.at as Vector2).normalized().rotated((0.5 if b.n else -0.5) + randf_range(-0.25, 0.25))
	var p: Vector2 = job.at
	for k in 80:
		var least := INF
		for w: Variant in job.homes: least = minf(least, s._wall(int(w), p)[0])
		if least > 2.2: break
		p += way * 0.5
	return p


func _carry(b: Dictionary) -> void:
	if b.pos.distance_to(b.ring[0]) > 1.2 and b.late < 14.0: return
	b.late = 0.0
	var hs: RefCounted = s.place.houses
	if b.load > 0.0:
		hs.give(job.build, b.load)
		s.crates.told.built += b.load
		b.load = 0.0
	if hs.all[job.build].stage < hs.DONE and b.pos.distance_to(job.box.pos) < 8.0: b.load = s.crates.take(job.box, minf(LOAD, hs.needs(job.build) - balls[1 - b.n].load))
	if b.load > 0.0:
		b.ring = PackedVector2Array([_site(b)])
		return
	if hs.all[job.build].stage < hs.DONE and job.box.has > 0.0 and hs.needs(job.build) - balls[1 - b.n].load > 0.001:
		b.ring = PackedVector2Array([s.crates.beside(job.box, job.at)])
		return
	b.ring = PackedVector2Array()                            # (nothing more for it to carry)
	if balls[1 - b.n].load <= 0.0:
		if hs.all[job.build].stage < hs.DONE: s.rolls.tell("The container is used up. This house: %s; it needs another one" % hs.STAGES[hs.all[job.build].stage])
		job = {}
		for o in balls: o.ring = PackedVector2Array()
	_home(b)


## a parcel of the clearing plan: the two go over it in strips, half of them each
func parcel(k: Vector2i) -> void:
	var size: float = s.place.wood.PARCEL
	var strips := 6
	for b in balls:
		b.ring = PackedVector2Array()
		for n in 3:
			var x: float = (k.x + (n + 3 * b.n + 0.5) / strips) * size
			for m in 5: b.ring.append(Vector2(x, (k.y + 0.08 + 0.21 * (m if n % 2 == 0 else 4 - m)) * size))
		if b.ring[0].distance_to(g.pos) > b.ring[-1].distance_to(g.pos): b.ring.reverse()
		b.on = false
		b.late = 0.0
		b.wait = 0.5 * b.n
	job = {"parcel": k, "all": balls[0].ring.size() + balls[1].ring.size(), "done": 0}


func leave() -> void:                                        # (the house is not to be cleared any more)
	job = {}
	for b in balls:
		b.load = 0.0
		b.ring = PackedVector2Array()
		b.on = false
		if b.now == CUT: _home(b)


func reset() -> void:                                        # (the machine set down somewhere else)
	out = false
	job = {}
	for b in balls:
		b.now = IN
		b.load = 0.0
		b.left = CHARGE
		b.busy = false
		b.ring = PackedVector2Array()


func _home(b: Dictionary) -> void:
	b.now = HOME
	b.busy = false
	b.way = PackedInt32Array()
	if b.node >= 0 and b.pos.distance_to(g.pos) > 45.0:      # (by road, if there is one that way)
		var last := -1
		for n in at.size(): if last < 0 or at[n].distance_squared_to(g.pos) < at[last].distance_squared_to(g.pos): last = n
		if last != b.node: b.way = _path(b.node, func(n: int) -> bool: return n == last)


## where to now, on the roads; false: nothing more to do
func _on(b: Dictionary) -> bool:
	var best := -1
	var least := INF
	for n: int in next[b.node]:                              # (straight on, sooner than round a corner)
		if not _wants(b, n): continue
		var turn := absf(wrapf((at[n] - at[b.node]).angle() - b.yaw, -PI, PI))
		if turn < least:
			least = turn
			best = n
	if best >= 0:
		b.way = PackedInt32Array([best])
		return true
	b.way = _path(b.node, func(n: int) -> bool: return _wants(b, n), 500)
	return not b.way.is_empty()


func step(dt: float) -> void:
	clock += dt
	if auto >= 0.0 and clock > auto:
		auto = -1.0
		change()
	for b in balls: _step(b, dt)
	if out and balls.all(func(b: Dictionary) -> bool: return b.now == IN and b.wait <= 0.0): out = false


func _step(b: Dictionary, dt: float) -> void:
	b.wait = maxf(0.0, b.wait - dt)
	match b.now:
		IN:
			b.pos = g.pos
			if not b.ring.is_empty():
				if b.wait > 0.0: return
				b.now = FALL
				b.z = s.z - 1.5
				b.vz = 0.0
				b.v = 0.0
				b.node = -1
				b.yaw = (b.ring[0] - b.pos).angle()
				return
			if not out or b.wait > 0.0: return
			if at.is_empty() or middle.distance_to(g.pos) > MAP * 0.5 and balls[1 - b.n].now == IN: _map()
			b.node = _first(b)
			if b.node < 0:
				if _lays(b) and balls[0].now != IN: b.wait = 1.0          # (nothing cleared yet)
				return
			b.way = PackedInt32Array([b.node])
			b.now = FALL
			b.z = s.z - 1.5
			b.vz = 0.0
			b.yaw = (at[b.node] - b.pos).angle()
			b.v = 0.0
			told.trips += 1
			return
		LIFT:
			b.pos = b.pos.lerp(g.pos, 1.0 - exp(-dt * 6.0))
			b.z = move_toward(b.z, s.z - 1.0, dt * 9.0)
			if b.z >= s.z - 1.05:
				b.now = IN
				b.left = CHARGE
				b.wait = 3.0
			return
	var ground: float = s.place.z_at(b.pos) + R
	if b.now == FALL:
		b.vz -= 9.81 * dt
		for h: int in s._near(b.pos, 12.0)[0]:               # (the machine stands over a house: beside it, not through its roof)
			var w: Array = s._wall(h, b.pos)
			if w[0] < R + 0.8: b.pos += w[1] * minf(14.0 * dt, R + 0.8 - w[0])
		b.z += b.vz * dt
		if b.z <= ground:
			b.z = ground
			b.vz *= -0.35
			if b.vz < 1.0: b.now = GO if b.ring.is_empty() else CUT
		return
	# where it rolls to
	var to: Vector2 = g.pos
	var by_road := false
	b.busy = false
	if b.now == CUT and b.ring.is_empty(): _home(b)          # (the other one ended the work)
	if b.now == CUT:
		to = b.ring[0]
		b.busy = b.on
	elif not b.way.is_empty():
		to = at[b.way[0]]
		by_road = b.node >= 0 and b.node != b.way[0]
		if by_road:                                          # (on the right side of the road)
			to += (at[b.way[0]] - at[b.node]).normalized().orthogonal() * -0.5
			b.busy = b.now == GO and b.pos.distance_to(at[b.way[-1]]) < 10.0
		elif b.now == HOME: by_road = true
	if b.now == GO:
		if b.wait > 0.0:                                     # (it waits for the first one)
			b.v = move_toward(b.v, 0.0, dt * 6.0)
			b.pos += Vector2.from_angle(b.yaw) * b.v * dt
			return
		if b.left < b.pos.distance_to(g.pos) * 0.75 + 12.0:
			_home(b)
			return
	var most := WORKS if b.busy else ROLLS
	if b.now == CUT and job.has("build"): most = clampf(b.pos.distance_to(to) * 1.6, 2.0, ROLLS * (0.75 if b.load > 0.0 else 1.0))      # (it brakes, loads, sets off again)
	if b.busy and b.now == GO and _lays(b) and b.pos.distance_to(balls[0].pos) < 6.0 and balls[0].now == GO: most = 1.5
	if b.now == HOME and b.way.is_empty(): most = minf(ROLLS + 4.0, maxf(1.5, b.pos.distance_to(to) * 1.2 + absf(s.speed)))
	var o: Vector2 = to - b.pos
	b.v = move_toward(b.v, most, dt * 7.0)
	var go: float = minf(b.v * dt, o.length())
	b.yaw = lerp_angle(b.yaw, o.angle(), 1.0 - exp(-dt * 7.0)) if o.length() > 0.2 else b.yaw
	var was: Vector2 = b.pos
	b.pos += o.normalized() * go
	b.hop = maxf(0.0, b.hop - dt)
	if not by_road and b.hop <= 0.0:
		_round(b)
		b.slow = b.slow + dt if was.distance_to(b.pos) < go * 0.35 else 0.0
		if b.slow > 0.5:                                     # (caught before something: over it)
			b.slow = 0.0
			b.hop = 1.3
			told.hops += 1
	b.z = ground + (sin(PI * b.hop / 1.3) * 8.0 if b.hop > 0.0 else 0.0)
	b.roll += was.distance_to(b.pos) / R
	b.left -= was.distance_to(b.pos) * (1.0 if b.busy else 0.5)
	if b.now == CUT:
		_cut(b, dt)
		return
	if b.busy:
		b.since += dt
		if b.since > 0.12:
			b.since = 0.0
			s.place.mark(b.pos, 5.0, 0 if _lays(b) else 1)
			s.place.wood.open(b.pos)
	if b.way.is_empty():
		if b.pos.distance_to(g.pos) < 1.5 and absf(s.speed) < 3.0: b.now = LIFT
	elif b.pos.distance_to(to) < 0.4:
		b.node = b.way[0]
		b.way.remove_at(0)
		if b.busy or b.now == GO and b.way.is_empty() and _wants(b, b.node):
			s.place.mark(at[b.node], 5.0, 0 if _lays(b) else 1)
			is_[b.node] = 3 if _lays(b) else 2
			told["laid" if _lays(b) else "cleared"] += 1
			if _lays(b): s.crates.road()
		if b.now == GO and b.way.is_empty() and not _on(b):
			if _lays(b) and balls[0].now == GO: b.wait = 1.0
			else: _home(b)
	elif b.now == GO and b.way.is_empty(): _home(b)


func _cut(b: Dictionary, dt: float) -> void:
	if b.ring.is_empty():
		_home(b)
		return
	b.late += dt
	if job.has("build"):
		_carry(b)
		return
	var fell: RefCounted = s.place.fell
	if b.on and job.has("parcel"):
		b.since += dt
		if b.since > 0.25:
			b.since = 0.0
			s.place.wood.open(b.pos)
			if randf() < 0.1: s.birds.scare(b.pos, 7.0)
	elif b.on and not job.is_empty():
		if fell.now.is_empty() and s.place.houses.all[job.house].stage == 0:
			fell.begin(job.house, job.from)
			s.birds.scare(b.pos, 7.0)
		fell.at(b.n, b.pos)
		s.place.wood.sweep(s.place.houses.all[job.house].at, b.pos)
	if b.pos.distance_to(b.ring[0]) > 1.2 and b.late < ((30.0 if job.has("parcel") else 12.0) if not b.on else 4.0): return      # (what it cannot reach it leaves)
	b.ring.remove_at(0)
	b.on = true
	b.late = 0.0
	if not job.is_empty():
		job.done += 1
		if job.done >= job.all:
			if job.has("parcel"): s.place.wood.clear_(job.parcel)
			else: s.place.houses.cleared(job.house)
			job = {}
	if b.ring.is_empty():
		b.on = false
		_home(b)


## off the roads: round the houses and the trunks
func _round(b: Dictionary) -> void:
	for k in 2:
		var by: Array = s._near(b.pos, 6.0)
		for h: int in by[0]:
			var w: Array = s._wall(h, b.pos)
			if w[0] < R + 0.3: b.pos += w[1] * (R + 0.3 - w[0])
		for i: int in by[1]:
			var q: Vector2 = b.pos - Vector2(s.trees[i * 3], s.trees[i * 3 + 1])
			if q.length() < R + 0.5: b.pos += (q.normalized() if q != Vector2.ZERO else Vector2.RIGHT) * (R + 0.5 - q.length())
	if b.hop <= 0.0:
		for h: int in s._near(b.pos, 4.0)[0]: told["in"] = maxf(told["in"], R - s._wall(h, b.pos)[0])


# --- how they are drawn

func draw() -> void:
	var say := PackedStringArray()
	for b in balls:
		var there: bool = b.now != IN
		for n: Node3D in [b.shell, b.belt, b.shadow]: n.visible = there
		b.lamp.visible = there and fmod(clock + b.n * 0.4, 0.9) < 0.45
		b.dust.emitting = there and b.busy and b.v > 0.5
		b.chips.emitting = b.dust.emitting and (b.now == CUT or not _lays(b))
		if there: say.append("%d: %s, %d m left" % [b.n + 1, ("clearing the woods" if b.now == CUT else "laying the road" if _lays(b) else "clearing") if b.busy else ("building" if job.has("build") else "clearing the woods") if b.now == CUT else "back to the machine" if b.now in [HOME, LIFT] else "waiting" if b.wait > 0.0 else "on its way", maxf(b.left, 0.0)])
		elif out: say.append("%d: charging" % (b.n + 1))
		if not there: continue
		_paint(b)
		var ground: float = s.place.z_at(b.pos)
		var turn := Basis(Vector3.UP, b.yaw)
		var p: Vector3 = g._w(b.pos, b.z)
		b.shell.transform = Transform3D(turn, p)
		b.belt.transform = Transform3D(turn * Basis(Vector3(0, 0, 1), -b.roll), p)
		b.lamp.position = p + Vector3(0, R + 0.22, 0)
		for d: CPUParticles3D in [b.dust, b.chips]:
			d.position = g._w(b.pos, ground + 0.2)
			d.rotation.y = b.yaw
		# its shadow: a soft patch on the ground, drawn out away from the sun
		var sun: Vector3 = g.sun_dir
		var flat := Vector2(sun.x, sun.y)
		var high: float = b.z - ground
		var c: Vector2 = b.pos - flat / sun.z * high
		var a := flat.normalized()
		var long := a * R * 1.25 / sun.z
		var wide := a.orthogonal() * R * 1.25
		var o: Vector3 = g._w(c, s.place.z_at(c) + 0.06)
		var x: Vector3 = g._w(c + long, s.place.z_at(c + long) + 0.06) - o
		var y: Vector3 = g._w(c + wide, s.place.z_at(c + wide) + 0.06) - o
		b.shadow.transform = Transform3D(Basis(x, y, x.cross(y).normalized()), o)
	line.text = "   ·   ".join(say)


func _paint(b: Dictionary) -> void:                          # (what hides it: its own square's pictures)
	var v := Vector2(b.pos.x, b.pos.y * s.place.SP + s.place.z_at(b.pos) * s.place.CP)
	var k := Vector2i((v / s.place.side).floor())
	var sq: Variant = s.place.laid.get(k)
	var fine: bool = sq != null and sq.fine
	for m: ShaderMaterial in b.mats:
		m.set_shader_parameter("win", Vector4(k.x, k.y, 1, 1) * s.place.side if fine else s.place.win)
		for t: Array in [["hide_t", "hide"], ["ground_y_t", "ground_y"], ["light_t", "light"]]:
			m.set_shader_parameter(t[0], sq.mat.get_shader_parameter(t[0]) if fine else s.place.tex[t[1]])
		m.set_shader_parameter("who", Vector4(b.pos.x, b.pos.y, b.z, 0))
		m.set_shader_parameter("xray", 0.55)                 # (under the trees it still shows through)
		m.set_shader_parameter("stand", s.place.z_at(b.pos) if m == b.mats[0] or m == b.mats[-1] and b.mats.size() > 3 else -1e6)
