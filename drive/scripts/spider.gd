extends RefCounted
## The walking machine (spider_mesh.gd): how it goes, where it puts its feet, what it must not touch. Two sets of four legs step in turn; each foot is set
## where there is room for it, over fences and bushes, never into a house or a trunk, and stays there while the hull goes on. The hull hangs over its feet
## on springs. Houses are gone round (Adrian: "and you must go round the houses, so as not to damage them"): a wall stops the hull, and what is hit is counted.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const HIGH := 4.3                        # m, the hull over the ground
const REACH := 6.3                       # m from the hull's middle to where a foot rests
const TURN := [0.55, 1.22, 1.92, 2.59]   # rad from ahead: where each leg of a side points
const FAST := [6.2, 5.2, 4.0]            # m/s, by the load
const LAYER := 1 << 18
const SHADE := 46.0                      # m: how much ground the shadow's picture covers
const TRUNK := 0.45

var g: Node                              # drive.gd
var place: RefCounted
var homes: PackedFloat32Array            # x, y, half length, half width, angle, height
var trees: PackedFloat32Array            # x, y, height
var tiles := {}                          # Vector2i: [first tree, last, [houses]]
var side := 76.8
var legs := []                           # {rest (the hull's axes), hip, foot, from, to, t (-1: it stands), late, long, up, set}
var turn_of := 0                         # which set steps next
var z := 0.0                             # the hull's height over the sea, its speed
var vz := 0.0
var tip := Vector2.ZERO                  # how the hull leans: along, across; its speed
var tip_v := Vector2.ZERO
var spin := 0.0
var speed := 0.0
var hurt := {}                           # house: how hard it was hit (m/s, all of it)
var since := 9.0
var clock := 0.0
var touched := {}                        # house (-1: a trunk): when last
var node := Node3D.new()
var hull := Node3D.new()
var freight_n := [MeshInstance3D.new(), MeshInstance3D.new()]
var up_m := MultiMesh.new()
var low_m := MultiMesh.new()
var shade := ShaderMaterial.new()
var view := SubViewport.new()
var eye := Camera3D.new()
var tell := Label.new()
var told := {"steps": 0, "slip": 0.0, "far": 0.0, "in_house": 0, "hits": 0, "nowhere": 0}      # (for the trial)


func _init(game: Node) -> void:
	g = game
	place = g.place
	_stand(place.d.dir + "/stand.bin")
	var cm := Mesh_.new()
	shade.shader = preload("res://shaders/walk_shade.gdshader")
	shade.set_shader_parameter("org", g.org)
	var body := cm.body()
	cm = Mesh_.new()
	up_m.mesh = cm.upper()
	low_m.mesh = cm.lower()
	for m: MultiMesh in [up_m, low_m]:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.instance_count = 8
	for k in 2:                                              # itself, and what throws its shadow
		var b := MeshInstance3D.new()
		b.mesh = body
		hull.add_child(b)
		hull.add_child(freight_n[k])
		var all: Array = [b, freight_n[k]]
		for m: MultiMesh in [up_m, low_m]:
			var n := MultiMeshInstance3D.new()
			n.multimesh = m
			node.add_child(n)
			all.append(n)
		for n: GeometryInstance3D in all:
			n.material_override = shade if k else g.car_mat
			n.layers = LAYER if k else 1
			n.extra_cull_margin = 30.0
	node.add_child(hull)
	g.add_child(node)
	view.size = Vector2i(768, 768)
	view.msaa_3d = Viewport.MSAA_4X
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = SHADE
	eye.cull_mask = LAYER
	eye.near = 1.0
	eye.far = 600.0
	eye.rotation = Vector3(deg_to_rad(-35), 0, 0)
	view.add_child(eye)
	g.add_child(view)
	tell.position = Vector2(24, 20)
	tell.add_theme_font_size_override("font_size", 20)
	tell.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tell.add_theme_constant_override("outline_size", 6)
	var over := CanvasLayer.new()
	over.add_child(tell)
	node.add_child(over)
	for i in 8:
		var s := 1.0 if i < 4 else -1.0
		var h: Vector2 = Mesh_.HIPS[i % 4]
		legs.append({"rest": Vector2(cos(TURN[i % 4]), s * sin(TURN[i % 4])) * REACH, "hip": Vector2(h.x, h.y * s), "foot": Vector3.ZERO, "t": -1.0,
			"set": (i % 4 + (0 if i < 4 else 1)) % 2})


func _stand(file: String) -> void:
	var b := FileAccess.get_file_as_bytes(file)
	if b.is_empty(): return
	b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	var n := b.slice(0, 12).to_int32_array()
	var o := 12
	homes = b.slice(o, o + n[0] * 24).to_float32_array(); o += n[0] * 24
	trees = b.slice(o, o + n[1] * 12).to_float32_array(); o += n[1] * 12
	var t := b.slice(o, o + n[2] * 16).to_int32_array()
	for i in n[2]: tiles[Vector2i(t[i * 4], t[i * 4 + 1])] = [t[i * 4 + 2], t[i * 4 + 3], []]
	for i in n[0]:
		var c := Vector2(homes[i * 6], homes[i * 6 + 1])
		var r := Vector2(homes[i * 6 + 2], homes[i * 6 + 3]).length()
		var a := Vector2i(((c - Vector2(r, r)) / side).floor())
		var e := Vector2i(((c + Vector2(r, r)) / side).floor())
		for y in range(a.y, e.y + 1):
			for x in range(a.x, e.x + 1):
				if not tiles.has(Vector2i(x, y)): tiles[Vector2i(x, y)] = [0, 0, []]
				tiles[Vector2i(x, y)][2].append(i)


func show_(on: bool) -> void:
	node.visible = on
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		load_()
		put()


func load_() -> void:
	for n: MeshInstance3D in freight_n:
		n.mesh = Mesh_.new().freight(g.freight) if g.freight > 0 else null
		n.position = Vector3(0.10, Mesh_.LIFT, 0)


## all its feet at once, where it stands
func put() -> void:
	speed = 0.0
	spin = 0.0
	tip = Vector2.ZERO
	tip_v = Vector2.ZERO
	vz = 0.0
	for l: Dictionary in legs:
		var p := _room(l, g.pos + (l.rest as Vector2).rotated(g.yaw), g.pos, g.yaw)
		l.foot = Vector3(p.x, p.y, place.z_at(p))
		l.t = -1.0
	z = _over()
	for m: Vector2 in [Vector2.ZERO]: _out()


# --- what stands there

func _near(p: Vector2, r: float) -> Array:                   # the houses and the trees within r: [[house...], [tree...]]
	var hs := {}
	var ts := PackedInt32Array()
	var a := Vector2i(((p - Vector2(r, r)) / side).floor())
	var e := Vector2i(((p + Vector2(r, r)) / side).floor())
	for y in range(a.y, e.y + 1):
		for x in range(a.x, e.x + 1):
			var t: Variant = tiles.get(Vector2i(x, y))
			if t == null: continue
			for h: int in t[2]:
				if Vector2(homes[h * 6], homes[h * 6 + 1]).distance_to(p) < r + homes[h * 6 + 2] + homes[h * 6 + 3]: hs[h] = true
			for i in range(t[0], t[1]):
				if absf(trees[i * 3] - p.x) < r and absf(trees[i * 3 + 1] - p.y) < r: ts.append(i)
	return [hs.keys(), ts]


## how far a point is from a house's walls (inside: less than 0), and which way out
func _wall(h: int, p: Vector2) -> Array:
	var an := homes[h * 6 + 4]
	var q := (p - Vector2(homes[h * 6], homes[h * 6 + 1])).rotated(-an)
	var d := q.abs() - Vector2(homes[h * 6 + 2], homes[h * 6 + 3])
	var s := Vector2(1.0 if q.x >= 0.0 else -1.0, 1.0 if q.y >= 0.0 else -1.0)
	if d.x > 0.0 or d.y > 0.0:
		var o := Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0))
		return [o.length(), (o.normalized() * s).rotated(an)]
	return [maxf(d.x, d.y), (Vector2(s.x, 0) if d.x > d.y else Vector2(0, s.y)).rotated(an)]


var round_ := [[], PackedInt32Array()]                       # what stands round it now, asked anew every 3 m
var round_at := Vector2.INF


func _look() -> void:
	if round_at.distance_to(g.pos) > 3.0:
		round_at = g.pos
		round_ = _near(g.pos, 17.0)


## where near `to` this foot can stand: as close to it as there is room, else drawn in under the hull
func _room(l: Dictionary, to: Vector2, mid: Vector2, yaw: float) -> Vector2:
	_look()
	var hip := mid + (l.hip as Vector2).rotated(yaw)
	var best := to
	var cost := INF
	var dir := (to - hip).normalized()
	var far := (to - hip).length()
	var over: float = z + place.z_at(mid) - place.z_at(g.pos) if z != 0.0 else place.z_at(mid) + HIGH
	for r: float in [0.0, -0.8, 0.8, -1.7, -2.6, -3.5, -4.3]:
		for a: float in [0.0, 0.22, -0.22, 0.45, -0.45, 0.8, -0.8]:
			var c: float = absf(r) + absf(a) * 3.0
			if c >= cost: continue
			var p := hip + dir.rotated(a) * maxf(far + r, 1.0)
			if Vector3(p.x - hip.x, p.y - hip.y, place.z_at(p) - over).length() > 9.2 or not _fits(p, hip): continue
			cost = c
			best = p
	if cost == INF:
		told.nowhere += 1
		return g.pos + (l.hip as Vector2).rotated(g.yaw) * 0.6       # (under the hull itself there is always room)
	return best


func _fits(p: Vector2, hip: Vector2) -> bool:
	for h: int in round_[0]:
		if (_wall(h, p)[0] as float) < 0.7: return false
		for t: float in [0.35, 0.6, 0.8]:                      # (nor may the leg go through one to stand beyond it)
			if (_wall(h, hip.lerp(p, t))[0] as float) < 0.35: return false
	for i: int in round_[1]:
		if Vector2(trees[i * 3] - p.x, trees[i * 3 + 1] - p.y).length_squared() < 0.49: return false
	return true


## the hull against the walls and the trunks: two rounds of it, ahead and behind
func _out() -> void:
	_look()
	for x: float in [1.7, -1.9]:
		var r := 1.75
		for k in 2:
			var p: Vector2 = g.pos + Vector2.from_angle(g.yaw) * x
			for h: int in round_[0]:
				var w := _wall(h, p)
				if w[0] < r: _push(w[1], r - w[0], h)
			for i: int in round_[1]:
				var o := p - Vector2(trees[i * 3], trees[i * 3 + 1])
				var d := o.length()
				if d < r + TRUNK and d > 0.01: _push(o / d, r + TRUNK - d, -1)


func _push(n: Vector2, by: float, h: int) -> void:
	g.pos += n * by
	var vn: float = (g.vel as Vector2).dot(n)
	if vn >= 0.0: return
	var fwd := Vector2.from_angle(g.yaw)
	g.vel -= n * vn
	speed = move_toward(speed, 0.0, -vn * 0.10)               # (it slides along, slower, and turns its head from it)
	g.yaw += signf(fwd.cross(n) * speed) * 0.007
	var new_: bool = clock - touched.get(h, -9.0) > 0.6
	touched[h] = clock
	if vn > -0.8 or not new_: return
	speed *= 0.3
	tip_v += Vector2(vn * 0.10 * n.dot(fwd), 0)
	told.hits += 1
	if h >= 0:
		hurt[h] = hurt.get(h, 0.0) - vn
		_rubble(g.pos - n * 1.75, n)
		tell.text = "Houses damaged: %d" % hurt.size()


func _rubble(p: Vector2, n: Vector2) -> void:                # what falls off a wall that was hit, and its dust
	var cm := Mesh_.new()
	cm.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	for i in 16:
		var x := rng.randfn(0.35, 0.45)
		var y := rng.randfn(0.0, 0.9)
		var s := rng.randf_range(0.08, 0.24)
		cm.block([x - s, x + s, s * 0.7, 0.0], [x - s * 0.8, x + s * 0.8, s * 0.6, s * 1.1],
			[Color(0.52, 0.22, 0.13), Color(0.62, 0.58, 0.50), Color(0.40, 0.36, 0.32)][i % 3], y)
	var m := MeshInstance3D.new()
	m.mesh = cm.st.commit()
	m.material_override = g.rubble_mat
	m.position = g._w(p, place.z_at(p))
	m.rotation.y = n.angle()
	g.add_child(m)
	g.dust.position = g._w(p, place.z_at(p) + 1.0)
	since = -0.5


# --- how it goes

func step(dt: float, gas: float, brk: float, turn: float, stay: bool) -> void:
	_look()
	var fwd := Vector2.from_angle(g.yaw)
	var up: float = (place.slope_at(g.pos) as Vector2).dot(fwd) * (1.0 if gas >= brk else -1.0)
	var most: float = FAST[g.freight] * clampf(1.0 - maxf(up, 0.0) * 0.8 - maxf(-up, 0.0) * 0.4, 0.2, 1.0)
	var want := 0.0 if stay else gas * most - brk * most * 0.55
	var long := 0.0                                          # (a leg stretched to its end holds it back)
	for l: Dictionary in legs:
		var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
		l.len = Vector3(l.foot.x - hip.x, l.foot.y - hip.y, l.foot.z - z).length()
		if l.t < 0.0: long = maxf(long, l.len)
	want *= 1.0 - 0.9 * smoothstep(9.6, 10.6, long)
	speed = move_toward(speed, want, dt * (2.6 if absf(want) > absf(speed) else 4.5 + 8.0 * smoothstep(9.8, 10.6, long)))
	spin = move_toward(spin, turn * lerpf(0.75, 0.45, absf(speed) / 6.2), dt * 1.6)
	g.yaw = wrapf(g.yaw + spin * dt, -PI, PI)
	fwd = Vector2.from_angle(g.yaw)
	g.vel = fwd * speed
	g.pos += g.vel * dt
	_out()
	_legs(dt)
	# the hull over its feet, on springs
	var to := _over()
	vz += ((to - z) * 60.0 - vz * 11.0) * dt
	z += vz * dt
	var lean := _lean()
	tip_v += ((lean - tip) * 45.0 - tip_v * 9.0) * dt
	tip += tip_v * dt
	since += dt
	clock += dt


func _legs(dt: float) -> void:
	var busy := false
	for l: Dictionary in legs:
		if l.t < 0.0: continue
		l.t += dt
		var k := clampf((l.t - l.late) / l.long, 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, k)
		var p := (l.from as Vector3).lerp(l.to, e)
		p.z += sin(PI * pow(k, 0.85)) * l.up
		l.foot = p
		if k >= 1.0:
			l.foot = l.to
			l.t = -1.0
			told.steps += 1
			if since > 0.12 and absf(speed) > 1.5 and place.surface_at(Vector2(l.to.x, l.to.y)) != 1:
				since = 0.0
				g.dust.position = g._w(Vector2(l.to.x, l.to.y), l.to.z + 0.2)
		else: busy = true
	if busy: return
	var v := absf(speed)
	var long := lerpf(0.62, 0.36, clampf(v / 6.2, 0.0, 1.0))
	var ahead: float = long + 0.10 + (long + 0.10) * 0.5       # (it stands as long as the others step: its rest passes over it half way)
	var worst := [0.0, 0.0]
	for l: Dictionary in legs:
		var rest: Vector2 = g.pos + (l.rest as Vector2).rotated(g.yaw)
		l.off = rest.distance_to(Vector2(l.foot.x, l.foot.y))
		if l.get("len", 0.0) > 9.8: l.off = maxf(l.off, 6.0)
		worst[l.set] = maxf(worst[l.set], l.off)
	if worst[turn_of] < 0.5 and worst[1 - turn_of] < 0.5: return
	if worst[turn_of] < 0.5 or worst[1 - turn_of] > worst[turn_of] + 2.5: turn_of = 1 - turn_of
	if v < 0.3 and absf(spin) < 0.05 and maxf(worst[0], worst[1]) < 0.9: return
	var yaw: float = g.yaw + spin * ahead
	var mid: Vector2 = g.pos + g.vel * ahead
	for h: int in round_[0]:
		if (_wall(h, mid)[0] as float) < 1.7: mid = g.pos
	for i in 8:
		var l: Dictionary = legs[i]
		if l.set != turn_of: continue
		var p := _room(l, mid + (l.rest as Vector2).rotated(yaw), mid, yaw)
		l.from = l.foot
		l.to = Vector3(p.x, p.y, place.z_at(p))
		l.late = 0.035 * (i % 4)
		l.long = long
		l.up = clampf(1.1 + 0.15 * (l.to as Vector3).distance_to(l.from), 1.1, 2.2)
		if place.free_at(Vector2(l.from.x, l.from.y).lerp(p, 0.5)) < 1.2: l.up = maxf(l.up, 2.3)      # (over a fence)
		l.t = 0.0
	turn_of = 1 - turn_of


func _over() -> float:                                       # where the hull hangs: over its feet, and never close to the ground
	var s := 0.0
	for l: Dictionary in legs: s += place.z_at(Vector2(l.foot.x, l.foot.y))
	return maxf(lerpf(s / 8.0, place.z_at(g.pos), 0.35) + HIGH, place.z_at(g.pos + Vector2.from_angle(g.yaw) * 2.5) + 2.8) - 0.25 * (g.freight / 2.0)


func _lean() -> Vector2:
	var fwd := Vector2.from_angle(g.yaw)
	var left := Vector2(-fwd.y, fwd.x)
	var a := Vector2.ZERO
	var n := Vector2.ZERO
	for l: Dictionary in legs:
		var o: Vector2 = Vector2(l.foot.x, l.foot.y) - g.pos
		var h: float = place.z_at(Vector2(l.foot.x, l.foot.y)) - z
		a += Vector2(o.dot(fwd), o.dot(left)) * h
		n += Vector2(o.dot(fwd) * o.dot(fwd), o.dot(left) * o.dot(left))
		if l.t >= 0.0: a -= Vector2(o.dot(fwd), o.dot(left)) * 0.10      # (it sinks a little to where no leg stands)
	return (a / n * 0.85).clampf(-0.55, 0.55)


# --- how it is drawn

func draw() -> void:
	var ground: float = place.z_at(g.pos)
	var at: Vector3 = g._w(g.pos, z)
	var b := Basis(Vector3.UP, g.yaw) * Basis(Vector3(0, 0, 1), tip.x) * Basis(Vector3(1, 0, 0), tip.y)
	hull.transform = Transform3D(b, at)
	told.far = 0.0
	for i in 8:
		var l: Dictionary = legs[i]
		var hip := at + b * Vector3(l.hip.x, 0.0, -l.hip.y)
		var foot: Vector3 = g._w(Vector2(l.foot.x, l.foot.y), l.foot.z)
		var w := foot - hip
		told.far = maxf(told.far, w.length())
		var d := clampf(w.length(), Mesh_.LOW - Mesh_.A + 0.1, Mesh_.LOW + Mesh_.A - 0.02)
		var u := w.normalized()
		var n := (Vector3.UP - u * u.y).normalized()
		var x := (Mesh_.A * Mesh_.A - Mesh_.LOW * Mesh_.LOW + d * d) / (2.0 * d)
		var knee := hip + u * x + n * sqrt(maxf(Mesh_.A * Mesh_.A - x * x, 0.0))
		up_m.set_instance_transform(i, _along(hip, knee))
		low_m.set_instance_transform(i, _along(knee, hip + u * d))
	g.car_mat.set_shader_parameter("stand", ground)
	var sl: Vector2 = place.slope_at(g.pos)
	shade.set_shader_parameter("to_sun", g.sun_dir)
	shade.set_shader_parameter("on", Vector3(g.pos.x, g.pos.y, ground))
	shade.set_shader_parameter("slope", sl)
	var ahead := Vector3(0, -0.573576436, -0.819152044)
	eye.position = g._w(g.pos, ground) - ahead * 300.0
	for m: ShaderMaterial in g.square_mats():
		m.set_shader_parameter("walk", Vector3(g.pos.x, g.pos.y * 0.573576436 + ground * 0.819152044, SHADE))
		m.set_shader_parameter("walk_t", view.get_texture())
	g.dust.emitting = since < 0.12


func _along(a: Vector3, b: Vector3) -> Transform3D:
	var x := (b - a).normalized()
	var s := x.cross(Vector3.UP).normalized()                  # (the leg's own right)
	return Transform3D(Basis(x, s.cross(x), s), a)
