extends RefCounted
## Birds that fly up from the trees when the machine comes among them (Adrian: "rarely, a bird flies up if you pass through trees... but we must mind the
## FPS"): a few pigeons or crows burst out of a crown, one after the other, and come down in other trees farther off. Two draw calls, nothing while none flies.

const MOST := 32
const NEAR := 15.0                       # m from the hull to a tree, for its birds to go
const REST := [14.0, 34.0]               # s between two flights
const QUIET := 150.0                     # s: a tree's surroundings stay empty so long
const CELL := 40.0

var s: RefCounted                        # spider.gd
var place: RefCounted
var g: Node
var all := []                            # {p, v (the place's metres), wait, t, to, beat, amp, kind, size, bank}
var wait := 4.0
var clock := 0.0
var empty := {}                          # Vector2i: until when no bird is there
var rng := RandomNumberGenerator.new()
var body := MultiMeshInstance3D.new()
var dark := MultiMeshInstance3D.new()    # their shadows
var told := {"flights": 0, "birds": 0, "settled": 0, "most": 0, "at": []}


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	place = s.place
	rng.seed = 11
	for n: MultiMeshInstance3D in [body, dark]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/bird.gdshader")
		m.set_shader_parameter("to_sun", Vector3(g.sun_dir.x, g.sun_dir.z, -g.sun_dir.y))      # (the scene's axes)
		m.set_shader_parameter("shade", 1.0 if n == dark else 0.0)
		m.render_priority = 0 if n == dark else 2
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _bird()
		mm.instance_count = MOST
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
		n.multimesh = mm
		n.material_override = m
		n.visible = false
		g.add_child(n)


## x ahead, z across, both wings 1 long; UV.x 1: of a wing
func _bird() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, wing: float) -> void:
		var n := (b - a).cross(c - a).normalized()
		if n.y < 0.0: n = -n
		for p: Vector3 in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2(wing, 0))
			st.add_vertex(p)
	# its body: from the beak to the tail, four-sided; the tail a fan
	var rings := [[0.46, 0.0], [0.36, 0.06], [0.12, 0.115], [-0.22, 0.075], [-0.38, 0.04]]
	for i in rings.size() - 1:
		for k in 4:
			var a: float = k * PI / 2.0
			var b: float = a + PI / 2.0
			var f := func(r: Array, w: float) -> Vector3: return Vector3(r[0], sin(w) * r[1], cos(w) * r[1])
			tri.call(f.call(rings[i], a), f.call(rings[i], b), f.call(rings[i + 1], a), 0.0)
			tri.call(f.call(rings[i], b), f.call(rings[i + 1], b), f.call(rings[i + 1], a), 0.0)
	tri.call(Vector3(-0.30, 0.0, 0.05), Vector3(-0.30, 0.0, -0.05), Vector3(-0.64, 0.0, 0.14), 0.0)
	tri.call(Vector3(-0.30, 0.0, -0.05), Vector3(-0.64, 0.0, -0.14), Vector3(-0.64, 0.0, 0.14), 0.0)
	for k: float in [1.0, -1.0]:                             # each wing: [across, its front, its back]
		var w := [[0.05, 0.22, -0.16], [0.42, 0.30, -0.14], [0.72, 0.20, -0.12], [1.0, -0.06, -0.12]]
		for i in 3:
			var a := Vector3(w[i][1], 0.03, k * w[i][0]); var b := Vector3(w[i][2], 0.03, k * w[i][0])
			var c := Vector3(w[i + 1][1], 0.03, k * w[i + 1][0]); var e := Vector3(w[i + 1][2], 0.03, k * w[i + 1][0])
			tri.call(a, b, c, 1.0)
			tri.call(b, e, c, 1.0)
	return st.commit()


func step(dt: float) -> void:
	clock += dt
	wait -= dt
	if wait <= 0.0 and all.is_empty() and s.rolls.up() and absf(s.speed) > 1.5: _look()
	for b: Dictionary in all.duplicate(): _fly(b, dt)


## a tree close ahead of it, whose birds have not gone yet
func _look() -> void:
	wait = 0.4
	var ahead: Vector2 = g.pos + (g.vel as Vector2).normalized() * 9.0
	var best := -1
	var near := NEAR
	for i: int in s.round_[1]:
		if s.trees[i * 3 + 2] < 5.0: continue
		var p := Vector2(s.trees[i * 3], s.trees[i * 3 + 1])
		var d := p.distance_to(ahead)
		if d < near and clock > float(empty.get(Vector2i((p / CELL).floor()), 0.0)): near = d; best = i
	if best >= 0: scare(Vector2(s.trees[best * 3], s.trees[best * 3 + 1]), s.trees[best * 3 + 2])


## those in the tree at p, so many metres high, fly up
func scare(p: Vector2, high: float) -> void:
	var c := Vector2i((p / CELL).floor())
	for y in range(-1, 2):
		for x in range(-1, 2): empty[c + Vector2i(x, y)] = clock + QUIET
	wait = rng.randf_range(REST[0], REST[1])
	var kind := int(rng.randf() < 0.4)
	var n := rng.randi_range(7, 14)
	var fwd: Vector2 = g.vel.normalized() if g.vel.length() > 0.5 else Vector2.from_angle(g.yaw)
	var side := signf(fwd.cross(p - (g.pos as Vector2)))      # (ahead and to the side the tree is on: out from under it)
	var off := fwd.rotated((side if side != 0.0 else 1.0) * rng.randf_range(0.6, 1.2))
	var to: Variant = _goal(p, off)
	told.flights += 1
	told.at.append(p.round())
	for i in n:
		if all.size() >= MOST: break
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * 4.0
		var up: float = place.z_at(p) + high * rng.randf_range(0.65, 0.95)
		var end := Vector3.ZERO
		if to != null: end = to + Vector3(rng.randfn(0, 1.5), rng.randfn(0, 1.5), rng.randf_range(-1.0, 0.0))
		else: end = Vector3(p.x + off.x * 400.0, p.y + off.y * 400.0, up + 40.0)
		var v := off.rotated(rng.randfn(0.0, 0.45)) * rng.randf_range(2.0, 4.5)
		# (size: half its span, m; twice the real one, else they are not seen from so high)
		all.append({"p": Vector3(q.x, q.y, up), "v": Vector3(v.x, v.y, rng.randf_range(3.0, 5.0)), "wait": 0.0 if i == 0 else rng.randf() * 0.9, "t": 0.0, "to": end,
			"beat": rng.randf() * TAU, "amp": 1.0, "kind": kind, "size": rng.randf_range(0.92, 1.08) * (0.95 if kind else 0.88), "bank": 0.0, "own": rng.randf() * TAU})
		told.birds += 1
	told.most = maxi(told.most, all.size())


## other trees, 60 to 130 m on, that way: the top of one of them (null: none)
func _goal(p: Vector2, off: Vector2) -> Variant:
	for k in 10:
		var q := p + off.rotated(rng.randfn(0.0, 0.15 + 0.06 * k)) * rng.randf_range(60.0, 130.0)
		var ts: PackedInt32Array = s._near(q, 14.0)[1]
		for i in ts:
			if s.trees[i * 3 + 2] < 6.0: continue
			var t := Vector2(s.trees[i * 3], s.trees[i * 3 + 1])
			return Vector3(t.x, t.y, place.z_at(t) + s.trees[i * 3 + 2] * 0.85)
	return null


func _fly(b: Dictionary, dt: float) -> void:
	if b.wait > 0.0:
		b.wait -= dt
		return
	b.t += dt
	var p: Vector3 = b.p
	var v: Vector3 = b.v
	var way: Vector3 = b.to - p
	var flat := Vector2(way.x, way.y)
	var left := flat.length()
	if left < 1.2 and absf(way.z) < 2.5 or b.t > 26.0:
		all.erase(b)
		told.settled += int(b.t <= 26.0)
		return
	# first up and away, then level over the crowns, at last down into one of them
	var over: float = maxf(place.z_at(Vector2(p.x, p.y)) + 24.0, b.to.z + 7.0)
	var high: float = lerpf(b.to.z, over, smoothstep(5.0, 48.0, left)) + sin(b.t * 1.1 + b.own) * 0.9
	var fast: float = minf(lerpf(6.0, 12.5 if b.kind == 0 else 10.0, smoothstep(0.0, 1.8, b.t)), 3.0 + left * 0.45)
	var dir := flat.normalized().rotated(sin(b.t * 0.7 + b.own) * 0.30 * smoothstep(8.0, 40.0, left))
	var want := Vector3(dir.x * fast, dir.y * fast, clampf((high - p.z) * 0.9, -5.0, 6.0))
	var was := Vector2(v.x, v.y)
	v = v.lerp(want, 1.0 - exp(-dt * 2.4))
	b.v = v
	b.p = p + v * dt
	b.bank = lerpf(b.bank, clampf(was.angle_to(Vector2(v.x, v.y)) / maxf(dt, 0.001) * 0.5, -0.8, 0.8), 1.0 - exp(-dt * 6.0))
	# they beat hard going up, less when level, and glide a little before they come down
	var glide: float = maxf(smoothstep(0.55, 0.9, sin(b.t * 0.9 + b.own)) * smoothstep(3.0, 4.0, b.t), 1.0 - smoothstep(6.0, 16.0, left)) * float(v.z < 1.0)
	b.amp = lerpf(b.amp, 0.12 if glide > 0.5 else 1.0 if v.z > 1.5 else 0.72, 1.0 - exp(-dt * 7.0))
	b.beat += dt * TAU * (5.2 if b.kind == 0 else 3.8) * lerpf(0.75, 1.0, clampf(v.z / 3.0, 0.0, 1.0))


func draw() -> void:
	var n := 0
	var seen: float = lerpf(1.0, 1.8, smoothstep(90.0, 384.0, g.width))      # (from the game's own height they would be specks)
	for b: Dictionary in all:
		if b.wait > 0.0: continue
		var v: Vector3 = b.v
		var x := Vector3(v.x, v.z * 0.6, -v.y).normalized()  # (the scene's axes)
		var z := x.cross(Vector3.UP).normalized()
		var bas := Basis(x, z.cross(x), z) * Basis(Vector3(1, 0, 0), b.bank)
		var on: float = smoothstep(0.0, 0.25, b.t) * smoothstep(0.0, 2.5, (b.to as Vector3).distance_to(b.p))      # (out of the leaves, into the leaves)
		var k: float = b.size * seen * maxf(on, 0.02)
		var c := Color(sin(b.beat) * 0.95 * b.amp + 0.14, sin(b.beat - 0.75) * 1.15 * b.amp + 0.05, b.kind, on)
		var p: Vector3 = b.p
		body.multimesh.set_instance_transform(n, Transform3D(bas.scaled_local(Vector3(k, k, k)), g._w(Vector2(p.x, p.y), p.z)))
		body.multimesh.set_instance_custom_data(n, c)
		# its shadow lies where the sun throws it, the farther the paler
		var sun: Vector3 = g.sun_dir
		var up: float = p.z - place.z_at(Vector2(p.x, p.y))
		var q := Vector2(p.x, p.y) + Vector2(sun.x, sun.y) / maxf(sun.z, 0.2) * -up
		var lie := Vector3(x.x, 0, x.z).normalized()
		dark.multimesh.set_instance_transform(n, Transform3D(Basis(lie, Vector3.UP * 0.02, lie.cross(Vector3.UP)).scaled_local(Vector3(k, 1, k)), g._w(q, place.z_at(q) + 0.15)))
		c.a = on * lerpf(1.0, 0.45, clampf(up / 30.0, 0.0, 1.0))
		dark.multimesh.set_instance_custom_data(n, c)
		n += 1
	for m: MultiMeshInstance3D in [body, dark]:
		m.multimesh.visible_instance_count = n
		m.visible = n > 0
