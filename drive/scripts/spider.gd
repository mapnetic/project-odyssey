extends RefCounted
## The walking machine (spider_mesh.gd): how it goes, where it puts its feet, what it must not touch. Two sets of four legs step in turn; each foot is set
## where there is room for it, never into a house or a trunk, and stays there while the hull goes on: it walks over houses and woods, and lifts itself over
## the tall ones. The hull hangs over its feet on springs. A roof it meets with its belly stops it, and is counted as damaged.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const Rolls := preload("res://scripts/rolls.gd")
const Balls := preload("res://scripts/balls.gd")
const Sprint := preload("res://scripts/sprint.gd")
const Wood_ := preload("res://scripts/wood.gd")
const Birds := preload("res://scripts/birds.gd")
const Look := preload("res://scripts/skin.gd")
const Soil := preload("res://scripts/soil.gd")
const Crates := preload("res://scripts/crates.gd")
const Glide := preload("res://scripts/glide.gd")
const Parts := preload("res://scripts/parts.gd")
const K := 3.0                           # how much larger than it was first built (Adrian: "I want it larger... to pass over the houses")
const HIGH := 13.3                       # m, the hull over the ground; over a taller house or a wood it lifts itself, so much at most:
const HIGHEST := 23.0
const UNDER := 2.4                       # m from the hull's middle down to its belly
const REACH := 18.9                      # m from the hull's middle to where a foot rests
const LONG := 27.8                       # m: a foot is not set farther than this from its hip (the leg is 33 m)
const TURN := [0.55, 1.22, 1.92, 2.59]   # rad from ahead: where each leg of a side points
const FAST := [15.0, 13.0, 10.0]          # m/s, by the load
const LAYER := 1 << 18
const SHADE := 140.0                      # m: how much ground the shadow's picture covers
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
var leg_m := []                          # its legs' pieces: [a MultiMesh of 8, 0 the upper or 1 the lower, how far it slides in]
var skin: Look                           # it as Blender made it
var plain := []                          # its nodes: [node, the mesh built in code, the skin's, its material built in code, the skin's]
var rolls: Rolls                         # its wheels
var glide: Glide                         # down from a hill, its legs spread, a skin between them
var crates: Crates                       # the containers it carries
var parts: Parts                         # what it was given to wear at the bunker
var bunker := -1                         # (that one among the houses)
var sag := 0.0                           # m: it crouches, to be worked on
var pull := 0.3                          # its load, as its motors feel it
var balls: Balls                         # its two round drones, that clear and mend the old roads
var run: Sprint                          # on four, each of two legs
var bank := Vector2(-15, 985)         # by the stream
var wet := 0.0                           # m of water it stands in
var wet_told := false
var came_from := Vector2.INF             # where it was before it was set by the stream
var deep := 0.0                          # how deep in the forest it stands, 0..1
var warned := false
var birds: Birds                         # those that fly up from the trees
var ground_: Soil                        # how soft the ground is
var tip_mat: ShaderMaterial              # the legs' lower pieces: cut where they go into the ground
var drawn := [0, 0, 0, 0, 0, 0, 0, 0]    # each leg as last drawn: its hip, knee, toe
var shade := ShaderMaterial.new()
var view := SubViewport.new()
var shade_was := []                      # how it stood when its shadow was last drawn
var shade_wait := 0
var no_shade := false                    # (F5 measures without it)
var eye := Camera3D.new()
var tell := Label.new()
var stones := CPUParticles3D.new()       # what a foot that slips sends down the slope
var rng := RandomNumberGenerator.new()
var heavy := 0.3                         # its load, 0 empty .. 1 all it can bear (14 t)
var mired := 0.0                         # how deep its feet stand in the ground, 0 on a road .. 1 in the mud, loaded
var loose := 0.0                         # how bad the ground under its feet is, 0..1 (soil.gd)
var sway := Vector2.ZERO                 # m: its weight, moved over the feet that stand; its speed
var sway_v := Vector2.ZERO
var idle := 6.0                          # s until it shifts a foot, standing still
var told := {"slips": 0, "tries": 0, "probes": 0, "steps": 0, "slip": 0.0, "far": 0.0, "in_house": 0, "hits": 0, "nowhere": 0}      # (for the trial)


func _init(game: Node) -> void:
	g = game
	place = g.place
	_stand(place.d.dir + "/stand.bin")
	var cm := Mesh_.new()
	shade.shader = preload("res://shaders/walk_shade.gdshader")
	shade.set_shader_parameter("org", g.org)
	var body := cm.body()
	cm = Mesh_.new()
	for a: Array in cm.leg():
		var m := MultiMesh.new()
		m.mesh = a[0]
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.instance_count = 8
		leg_m.append([m, a[1], a[2]])
	skin = Look.new(g)
	rolls = Rolls.new(self)
	balls = Balls.new(self)
	birds = Birds.new(self)
	run = Sprint.new(self)
	ground_ = Soil.new(place, place.d.dir)
	crates = Crates.new(self)
	glide = Glide.new(self)
	parts = Parts.new(self)
	if skin.on:
		tip_mat = skin.leg_mat.duplicate()
		tip_mat.set_shader_parameter("tips", 1.0)
		g.mats.append(tip_mat)
	for k in 2:                                              # itself, and what throws its shadow
		var b := MeshInstance3D.new()
		b.mesh = body
		hull.add_child(b)
		hull.add_child(freight_n[k])
		var all: Array = [b, freight_n[k]]
		for m: MultiMesh in leg_m.map(func(a: Array) -> MultiMesh: return a[0]) + [rolls.wheel_m, rolls.arm_m]:
			var n := MultiMeshInstance3D.new()
			n.multimesh = m
			node.add_child(n)
			all.append(n)
		if skin.on:
			if k == 0: plain.append([b, body, skin.mesh.hull, g.car_mat, skin.hull_mat])       # (its shadow keeps the light mesh)
			plain.append([all[8], rolls.arm_m.mesh, skin.mesh.arm, null if k else g.car_mat, null if k else skin.leg_mat])
			plain.append([all[7], rolls.wheel_m.mesh, skin.mesh.wheel, null if k else g.car_mat, null if k else skin.leg_mat])
			for i in 5: plain.append([all[2 + i], leg_m[i][0].mesh, skin.mesh["leg%d" % i], null if k else g.car_mat, null if k else (tip_mat if leg_m[i][1] == 1 else skin.leg_mat)])
		for n: GeometryInstance3D in all:
			n.material_override = shade if k else g.car_mat
			n.layers = LAYER if k else 1
			n.extra_cull_margin = 60.0
	freight_n[0].scale = Vector3.ONE / K                     # (the load is as large as it is: many a truck's)
	freight_n[1].scale = Vector3.ONE / K
	node.add_child(hull)
	_stones()
	if skin.on: wear(not OS.get_cmdline_user_args().has("--plain"))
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
		legs.append({"rest": Vector2(cos(TURN[i % 4]), s * sin(TURN[i % 4])) * REACH, "hip": Vector2(h.x, h.y * s) * K, "foot": Vector3.ZERO, "t": -1.0, "in": 0.0, "deep": -1.0, "slide": -1.0, "tries": 0, "probe": false, "len": 0.0,
			"set": (i % 4 + (0 if i < 4 else 1)) % 2})


func _stones() -> void:
	rng.seed = 7
	var ball := SphereMesh.new()                             # (few-sided: a stone)
	ball.radial_segments = 5
	ball.rings = 2
	ball.radius = 0.5
	ball.height = 0.75
	stones.mesh = ball
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/stone.gdshader")
	m.set_shader_parameter("to_sun", Vector3(g.sun_dir.x, g.sun_dir.z, -g.sun_dir.y))      # (the scene's axes)
	stones.material_override = m
	stones.amount = 22
	stones.lifetime = 1.7
	stones.one_shot = true
	stones.explosiveness = 0.6
	stones.local_coords = false
	stones.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stones.emission_sphere_radius = 0.7
	stones.spread = 28.0
	stones.initial_velocity_min = 1.5
	stones.initial_velocity_max = 6.5
	stones.angle_max = 360.0
	stones.scale_amount_min = 0.12
	stones.scale_amount_max = 0.65
	var c := Curve.new()                                     # (they do not vanish: they grow small at the end)
	c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.8, 1)); c.add_point(Vector2(1, 0))
	stones.scale_amount_curve = c
	stones.emitting = false
	stones.extra_cull_margin = 60.0
	node.add_child(stones)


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
	view.render_target_update_mode = SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED
	shade_was = []
	if on:
		load_()
		put()


func wear(new: bool) -> void:                                # (U: as Blender made it, or as at first)
	skin.on = new
	for a: Array in plain:
		if a[0] is MultiMeshInstance3D: a[0].multimesh.mesh = a[2 if new else 1]
		else: a[0].mesh = a[2 if new else 1]
		if a[3] != null: a[0].material_override = a[4 if new else 3]
	load_()
	if crates: crates._show()


func load_() -> void:
	for n: MeshInstance3D in freight_n:
		n.mesh = Mesh_.new().cargo(2, K) if g.tons > 0.0 and not skin.on else null          # (else its containers: crates.gd)


## all its feet at once, where it stands
func put() -> void:
	speed = 0.0
	spin = 0.0
	tip = Vector2.ZERO
	tip_v = Vector2.ZERO
	sway = Vector2.ZERO
	sway_v = Vector2.ZERO
	loose = 0.0
	vz = 0.0
	z = 0.0
	need_at = -1.0
	_look()
	_need()
	tuck = 0.5 if over_wood else 1.0
	for l: Dictionary in legs:
		var p := _room(l, g.pos + (l.rest as Vector2 * tuck).rotated(g.yaw), g.pos, g.yaw)
		l.foot = Vector3(p.x, p.y, place.z_at(p))
		l.t = -1.0
		l.slide = -1.0
		l.tries = 0
		l.deep = -1.0
		l["in"] = 0.0
	rolls.reset()
	if glide: glide.reset()
	balls.reset()
	run.reset()
	z = _over() if rolls.up() else place.z_at(g.pos) + rolls.HIGH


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
		round_ = _near(g.pos, 48.0)


## where near `to` this foot can stand: as close to it as there is room, else drawn in under the hull
func _room(l: Dictionary, to: Vector2, mid: Vector2, yaw: float) -> Vector2:
	_look()
	var hip := mid + (l.hip as Vector2).rotated(yaw)
	var best := to
	var cost := INF
	var dir := (to - hip).normalized()
	var far := (to - hip).length()
	var over: float = z + place.z_at(mid) - place.z_at(g.pos) if z != 0.0 else place.z_at(mid) + HIGH
	var hs := []                                             # (only what stands near this leg)
	for h: int in round_[0]:
		if (_wall(h, hip.lerp(to, 0.7))[0] as float) < 22.0: hs.append(h)
	var ts := PackedVector2Array()
	for i: int in round_[1]:
		var t := Vector2(trees[i * 3], trees[i * 3 + 1])
		if absf(t.x - to.x) < 14.0 and absf(t.y - to.y) < 14.0: ts.append(t)
	for r: float in [0.0, -1.2, 1.2, -2.5, 2.5, -4.5, 4.5, -7.0, -10.0, -13.0]:
		for a: float in [0.0, 0.07, -0.07, 0.15, -0.15, 0.3, -0.3, 0.5, -0.5, 0.8, -0.8]:
			var c: float = absf(r) + absf(a) * 9.0
			if c >= cost: continue
			var p := hip + dir.rotated(a) * maxf(far + r, 1.0)
			if Vector3(p.x - hip.x, p.y - hip.y, place.z_at(p) - over).length() > LONG or not _fits(p, hip, over, hs, ts): continue
			cost = c
			best = p
	if cost == INF:
		told.nowhere += 1
		for r: float in [0.0, -3.0, 3.0, -6.0, 6.0, -9.0, 9.0, -12.0]:      # (at least on no house, though the leg may brush one)
			for a: float in [0.0, 0.15, -0.15, 0.3, -0.3, 0.5, -0.5, 0.8, -0.8, 1.1, -1.1]:
				var p := hip + dir.rotated(a) * maxf(far + r, 1.0)
				if Vector3(p.x - hip.x, p.y - hip.y, place.z_at(p) - over).length() > 31.0: continue
				var free := true
				for h: int in hs: free = free and (_wall(h, p)[0] as float) > 0.7
				if free: return p
		return g.pos + (l.hip as Vector2).rotated(g.yaw) * 0.6       # (nowhere: drawn in under the hull)
	return best


## may a foot stand at p, its hip at `hip`, `over` m over the sea: nothing there, and the leg goes over the roofs, not through them
func _fits(p: Vector2, hip: Vector2, over: float, hs: Array, ts: PackedVector2Array) -> bool:
	for t in ts:
		if t.distance_squared_to(p) < 1.2: return false
	for h: int in hs:
		if (_wall(h, p)[0] as float) < 1.1: return false
	if crates.touches(p, 0.9): return false
	if hs.is_empty(): return true
	var foot := Vector3(p.x, p.y, place.z_at(p))
	var from := Vector3(hip.x, hip.y, over)
	var knee := _knee(from, foot, Vector3(0, 0, 1))
	for h: int in hs:
		var top := _top(h) + 0.8
		for t: float in [0.3, 0.5, 0.65, 0.8, 0.9, 1.4, 1.75]:       # (up from the foot to the knee, on to the hip)
			var q := foot.lerp(knee, t) if t < 1.0 else knee.lerp(from, t - 1.0)
			if q.z < top and (_wall(h, Vector2(q.x, q.y))[0] as float) < 0.9: return false
	return true


func _top(h: int) -> float:                                  # a house's ridge, over the sea
	return place.z_at(Vector2(homes[h * 6], homes[h * 6 + 1])) + homes[h * 6 + 5]


func _knee(hip: Vector3, foot: Vector3, up: Vector3) -> Vector3:
	var a := Mesh_.A * K
	var low := Mesh_.LOW * K
	var w := foot - hip
	var d := clampf(w.length(), low - a + 0.3, low + a - 0.06)
	var u := w.normalized()
	var x := (a * a - low * low + d * d) / (2.0 * d)
	return hip + u * x + (up - u * u.dot(up)).normalized() * sqrt(maxf(a * a - x * x, 0.0))


## the hull against the roofs: one it is not yet over, with its belly under the ridge, stops it
func _out() -> void:
	_look()
	for x: float in [5.0, -5.6]:
		var p: Vector2 = g.pos + Vector2.from_angle(g.yaw) * x
		for h: int in round_[0]:
			if z - UNDER > _top(h): continue
			var w := _wall(h, p)
			if w[0] < 4.0: _push(w[1], minf(4.0 - w[0], 0.25), h)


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
	if h >= 0 and h != bunker:
		hurt[h] = hurt.get(h, 0.0) - vn
		_rubble(g.pos - n * 5.0, n)
		tell.text = "Houses damaged: %d" % hurt.size()


func _rubble(p: Vector2, n: Vector2) -> void:                # what falls off a wall that was hit, and its dust
	var cm := Mesh_.new()
	cm.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	for i in 16:
		var x := rng.randfn(0.35, 0.45)
		var y := rng.randfn(0.0, 2.2)
		var s := rng.randf_range(0.10, 0.40)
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
	_bear(dt)
	crates.step(dt)
	if crates.busy() or g.plan and (g.plan.finds.busy() or g.plan.bunker.busy()): stay = true
	rolls.live(dt)
	glide.live(dt)
	if glide.on():
		glide.go(dt, gas, brk, turn)
		return
	run.live(dt, g.sprints and glide.now == 0, gas)
	_forest(dt)
	_wade(dt)
	if rolls.want or rolls.t > 0.0:
		rolls.go(dt, gas, brk, turn, stay)
		return
	if rolls.ask: stay = true
	var fwd := Vector2.from_angle(g.yaw)
	var up: float = (place.slope_at(g.pos) as Vector2).dot(fwd) * (1.0 if gas >= brk else -1.0)
	var most: float = by_load(run.FAST if run.on else FAST) * clampf(1.0 - maxf(up, 0.0) * lerpf(0.6, 1.5, pull) - maxf(-up, 0.0) * 0.4, 0.15, 1.0)
	var want := 0.0 if stay else gas * most - brk * most * 0.55
	var long := 0.0                                          # (a leg stretched to its end holds it back)
	for l: Dictionary in legs:
		var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
		l.len = Vector3(l.foot.x - hip.x, l.foot.y - hip.y, l.foot.z - z).length()
		if l.t < 0.0: long = maxf(long, l.len)
	want *= 1.0 - 0.95 * smoothstep(29.0, 31.5, long)
	want *= 1.0 - 0.6 * mired                                # (each foot has to be drawn out)
	want *= 1.0 - 0.35 * loose                               # (carefully, where its feet do not hold; it waits for one that slipped)
	if place.water: want *= place.water.pace(wet)
	want *= 1.0 - (1.0 - Wood_.SLOW) * deep                  # (through the forest: over the crowns, leg by leg)
	for l: Dictionary in legs:
		if l.slide >= 0.0 or l.tries > 0 and l.t >= 0.0: want *= 0.35; break
	want *= 1.0 - 0.9 * smoothstep(1.0, 5.0, _need() - z)      # (it lifts itself first, then goes on over)
	speed = move_toward(speed, want, dt * (6.0 * lerpf(1.1, 0.85, pull) if run.want else 3.8 * lerpf(1.12, 0.45, pull) if absf(want) > absf(speed) else 5.0 * lerpf(1.1, 0.5, heavy) + 25.0 * smoothstep(29.0, 31.5, long)))
	spin = move_toward(spin, turn * lerpf(0.50, 0.28, minf(absf(speed) / FAST[0], 1.35)), dt * lerpf(1.15, 0.45, heavy))
	g.yaw = wrapf(g.yaw + spin * dt, -PI, PI)
	fwd = Vector2.from_angle(g.yaw)
	g.vel = fwd * speed
	g.pos += g.vel * dt
	_out()
	if run.on: run.legs(dt)
	else: _legs(dt)
	# the hull over its feet, on springs
	tuck = move_toward(tuck, lerpf(1.0, 0.5, smoothstep(14.5, 20.0, z - place.z_at(g.pos))) if over_wood else 1.0, dt * 0.5)
	var to := _over()
	vz += ((to - z) * 14.0 - vz * 6.5) * dt
	if vz > 0.0: vz *= 1.0 - smoothstep(31.0, 32.5, long)      # (it rises no higher than the feet on the ground let it)
	z += vz * dt
	_weigh(dt)
	var lean := _lean()
	tip_v += ((lean - tip) * 15.0 - tip_v * 5.2) * dt
	tip += tip_v * dt
	since += dt
	clock += dt


## in the forest it can hardly work (Adrian: "it can struggle over the trees"; its battery stays infinite for now)
func _forest(dt: float) -> void:
	if not place.wood: return
	deep = move_toward(deep, place.wood.depth(g.pos), dt * 1.5)
	if deep > 0.5 and not warned: rolls.tell("The forest: slow going. X: the drones clear the old road")
	warned = deep > 0.5 or warned and deep > 0.05


## in the stream: over a ford it walks on, deeper it is slowed, and the water takes it along
func _wade(dt: float) -> void:
	var w: RefCounted = place.water
	if not w: return
	wet = move_toward(wet, w.depth(g.pos), dt * 2.0)
	if wet > w.ford: g.pos += (w.run(g.pos) as Vector2).limit_length(4.0) * lerpf(0.36, 0.14, heavy) * smoothstep(w.ford, w.deep, wet) * dt      # (the heavier, the better it stands)
	if wet > w.ford and not wet_told: rolls.tell(("The river: %.1f m deep here, it pushes" if (w.run(g.pos) as Vector2).length() > 0.3 else "Deep water: %.1f m. It can hardly walk") % wet)
	wet_told = wet > w.ford or wet_told and wet > 0.2


## to the stream, and back where it was (a trial's key: the way there is long)
func to_water() -> void:
	if not place.water: return
	var there := came_from == Vector2.INF
	if place.d.has("ford"): bank = Vector2(place.d.ford[0], place.d.ford[1])
	var p := bank if there else came_from
	came_from = g.pos if there else Vector2.INF
	g.pos = p
	g.vel = Vector2.ZERO
	g.at = Vector2(p.x, p.y * 0.573576436 + place.z_at(p) * 0.819152044)
	put()


## to a hilltop, empty: to try the gliding at once (a trial's key)
func to_hill() -> void:
	if balls.job.has("build") or crates.busy(): return
	if g.place_dir.get_file() != "magura_sat":
		rolls.tell("That hilltop is at the village: F9 first")
		return
	crates.fill(0)
	var p := Vector2(680, 280)
	g.pos = p
	g.yaw = deg_to_rad(-135.0)
	g.vel = Vector2.ZERO
	g.at = Vector2(p.x, p.y * 0.573576436 + place.z_at(p) * 0.819152044)
	round_at = Vector2.INF
	put()
	rolls.tell("F: down through the air")


func _legs(dt: float) -> void:
	var busy := false
	for l: Dictionary in legs:
		if l.slide >= 0.0:
			_slide(l, dt)
			busy = true
			continue
		if l.t < 0.0: continue
		l.t += dt
		var k := clampf((l.t - l.late) / l.long, 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, k) if l.up < 7.0 else smoothstep(0.24, 0.78, k)                # (up first, over the roof, then down)
		var p := (l.from as Vector3).lerp(l.to, e)
		if l.probe:                                          # (it touches the ground beside, lifts a little, then stands)
			var h := clampf(k / 0.62, 0.0, 1.0)
			var w := clampf((k - 0.62) / 0.38, 0.0, 1.0)
			p = (l.from as Vector3).lerp(l.touch, smoothstep(0.0, 1.0, h)).lerp(l.to, smoothstep(0.15, 0.85, w))
			p.z += sin(PI * pow(h, 0.85)) * l.up + sin(PI * w) * 0.9
		else: p.z += sin(PI * pow(k, 0.85)) * l.up if l.up < 7.0 else smoothstep(0.0, 0.32, k) * (1.0 - smoothstep(0.72, 1.0, k)) * l.up
		l.foot = p
		if k >= 1.0:
			l.foot = l.to
			l.t = -1.0
			told.steps += 1
			l.probe = false
			if _slips(l): busy = true
			else: l.tries = 0
			if since > 0.12 and absf(speed) > 1.5 and place.surface_at(Vector2(l.to.x, l.to.y)) != 1:
				since = 0.0
				g.dust.position = g._w(Vector2(l.to.x, l.to.y), l.to.z + 0.2)
		else: busy = true
	if run.begins(): return
	if busy or rolls.ask and speed == 0.0: return
	var v := absf(speed)
	var long := lerpf(1.05, 0.46, clampf(v / FAST[0], 0.0, 1.0))
	var ahead: float = long + 0.10 + (long + 0.10) * 0.5       # (it stands as long as the others step: its rest passes over it half way)
	var worst := [0.0, 0.0]
	for i in 8:
		var l: Dictionary = legs[i]
		var rest: Vector2 = g.pos + (run.rest(i) * tuck).rotated(g.yaw)
		l.off = rest.distance_to(Vector2(l.foot.x, l.foot.y))
		if l.get("len", 0.0) > 29.4: l.off = maxf(l.off, 18.0)
		worst[l.set] = maxf(worst[l.set], l.off)
	if worst[turn_of] < 1.5 and worst[1 - turn_of] < 1.5:
		if v < 0.3 and absf(spin) < 0.05: _shift()
		return
	if worst[turn_of] < 1.5 or worst[1 - turn_of] > worst[turn_of] + 7.5: turn_of = 1 - turn_of
	if v < 0.3 and absf(spin) < 0.05 and maxf(worst[0], worst[1]) < 2.7:
		_shift()
		return
	idle = 6.0
	var wait := lerpf(0.13, 0.065, clampf(v / FAST[0], 0.0, 1.0))      # (slowly, one foot after the other; fast, nearly together)
	var bad := 0.0
	var yaw: float = g.yaw + spin * ahead
	var mid: Vector2 = g.pos + g.vel * ahead
	for i in 8:
		var l: Dictionary = legs[i]
		if l.set != turn_of: continue
		var p := _room(l, mid + (run.rest(i) * tuck).rotated(yaw), mid, yaw)
		l.from = l.foot
		l.to = Vector3(p.x, p.y, place.z_at(p))
		bad += ground_.loose_at(p) / 4.0
		l.late = wait * (3 - i % 4) * clampf(long / 0.62, 0.0, 1.0) + rng.randf() * wait * 0.8      # (the hind one first)
		l.long = long * rng.randf_range(0.92, 1.08)
		l.tries = 0
		l.up = clampf(2.6 + 0.12 * (l.to as Vector3).distance_to(l.from), 2.6, 4.5)                    # (over any fence)
		if l["in"] > 0.5:                                    # (out of the ground first: the deeper, the slower)
			l.long *= 1.0 + 0.28 * l["in"]
			l.up = clampf(l.up + 0.5 * l["in"], 2.6, 6.5)
		if deep > 0.3:                                       # (over the trees)
			l.up = 6.6
			l.long *= 1.25
		for h: int in round_[0]:
			for t: float in [0.15, 0.3, 0.5, 0.7, 0.85]:
				var q := (l.from as Vector3).lerp(l.to, t)
				if (_wall(h, Vector2(q.x, q.y))[0] as float) < 1.0: l.up = maxf(l.up, maxf(_top(h) + 1.5 - q.z, 7.0))
		if l.up > 7.0: l.long = long * 1.35
		elif rng.randf() < ground_.loose_at(p) * 0.6: _probe(l)
		l.t = 0.0
	loose = lerpf(loose, bad, 0.6)
	turn_of = 1 - turn_of


## it feels for a hold beside where it will stand
func _probe(l: Dictionary) -> void:
	var p := Vector2(l.to.x, l.to.y) + Vector2.from_angle(rng.randf() * TAU) * 1.3
	l.touch = Vector3(p.x, p.y, place.z_at(p))
	l.probe = true
	l.long *= 1.45
	told.probes += 1


## does the foot just set down slip? On steep rock, now and then; tried again, it holds better
func _slips(l: Dictionary) -> bool:
	if l.up >= 7.0 or l.tries >= 2 or rolls.ask: return false
	var p := Vector2(l.to.x, l.to.y)
	if rng.randf() > ground_.loose_at(p) * (0.42 if l.tries == 0 else 0.35) * lerpf(0.8, 1.7, heavy): return false
	var down := -(place.slope_at(p) as Vector2)
	var way := down.normalized().rotated(rng.randf_range(-0.3, 0.3)) * rng.randf_range(1.0, 2.0) * lerpf(0.85, 1.6, heavy)
	var e := p + way
	_look()
	for h: int in round_[0]:
		if (_wall(h, e)[0] as float) < 1.1: return false
	var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
	if Vector3(e.x - hip.x, e.y - hip.y, place.z_at(e) - z).length() > LONG + 1.0: return false
	l.from = l.foot
	l.to = Vector3(e.x, e.y, place.z_at(e))
	l.slide = 0.0
	told.slips += 1
	tip_v += Vector2(way.dot(Vector2.from_angle(g.yaw)), way.dot(Vector2.from_angle(g.yaw + PI / 2))) * -0.09 * heavy      # (the load goes with it)
	var fall := Vector3(down.x, down.y, -down.length_squared()).normalized()      # (down along the ground)
	var f: Vector3 = g._w(Vector2(fall.x, fall.y), fall.z)
	f -= g._w(Vector2.ZERO, 0.0)
	stones.position = g._w(p, l.from.z + 0.35)
	stones.direction = (f + Vector3(0, 0.35, 0)).normalized()
	stones.gravity = f * 5.0
	stones.restart()
	since = 0.0
	g.dust.position = g._w(p, l.from.z + 0.2)
	return true


func _slide(l: Dictionary, dt: float) -> void:
	l.slide += dt
	var k := clampf(l.slide / 0.42, 0.0, 1.0)
	var p := (l.from as Vector3).lerp(l.to, k * k * (2.0 - k))
	p.z = place.z_at(Vector2(p.x, p.y))
	l.foot = p
	if l.slide < 0.55: return                                # (a moment, then it looks for another place)
	l.slide = -1.0
	l.tries += 1
	told.tries += 1
	l.from = l.foot
	l.to = _hold(l)
	l.late = 0.0
	l.long = 0.62
	l.up = 1.9
	l.t = 0.0


## a better place near where it slipped from: the one that holds best and can be reached
func _hold(l: Dictionary) -> Vector3:
	var hip: Vector2 = g.pos + (l.hip as Vector2).rotated(g.yaw)
	var c := Vector2(l.from.x, l.from.y)
	var ts := PackedVector2Array()
	for i: int in round_[1]:
		var t := Vector2(trees[i * 3], trees[i * 3 + 1])
		if t.distance_squared_to(c) < 64.0: ts.append(t)
	var best := c
	var cost := INF
	var turn := rng.randf() * TAU
	for i in 14:
		var p := c + Vector2.from_angle(turn + i * 2.4) * (1.6 + 0.2 * i)
		if Vector3(p.x - hip.x, p.y - hip.y, place.z_at(p) - z).length() > LONG or not _fits(p, hip, z, round_[0], ts): continue
		var v: float = ground_.loose_at(p) + 0.05 * p.distance_to(c)
		if v < cost: cost = v; best = p
	return Vector3(best.x, best.y, place.z_at(best))


## standing still, it now and then sets one foot a little differently
func _shift() -> void:
	idle -= 1.0 / Engine.physics_ticks_per_second
	if idle > 0.0: return
	idle = rng.randf_range(5.0, 11.0)
	var l: Dictionary = legs[rng.randi() % 8]
	var p := _room(l, g.pos + (l.rest as Vector2).rotated(g.yaw) + Vector2.from_angle(rng.randf() * TAU) * 1.1, g.pos, g.yaw)
	l.from = l.foot
	l.to = Vector3(p.x, p.y, place.z_at(p))
	for h: int in round_[0]:
		if (_wall(h, Vector2(l.from.x, l.from.y).lerp(p, 0.5))[0] as float) < 1.0: return
	l.late = 0.25                                            # (its weight goes off it first)
	l.long = 1.1
	l.up = 1.5
	l.t = 0.0


## its weight goes over the feet that stand, a moment before the others lift, and away from one that slips
func _weigh(dt: float) -> void:
	var c := Vector2.ZERO
	var n := 0.0
	for l: Dictionary in legs:
		var w := 0.0 if l.t >= 0.0 or l.slide >= 0.0 else 1.0
		c += (Vector2(l.foot.x, l.foot.y) - g.pos) * w
		n += w
	var to: Vector2 = (c / maxf(n, 1.0) * 0.16 - g.vel * 0.05).limit_length(0.7) if n > 0.0 and not run.on else Vector2.ZERO
	to *= lerpf(0.8, 1.5, heavy)
	sway_v += ((to - sway) * lerpf(25.0, 11.0, heavy) - sway_v * lerpf(8.0, 4.6, heavy)) * dt
	sway += sway_v * dt


## what the load makes of it, before each step
func _bear(dt: float) -> void:
	heavy = move_toward(heavy, clampf(g.tons / 14.0, 0.0, 1.0), dt * 0.7)
	ground_.load_ = heavy
	pull = parts.pull(heavy)
	mired = lerpf(mired, smoothstep(0.9, 5.0, _in()), 1.0 - exp(-dt * 2.0)) if rolls.t <= 0.0 else lerpf(mired, ground_.mud_at(g.pos) * lerpf(0.4, 1.0, heavy), 1.0 - exp(-dt * 2.0))


## a list by the load (empty, 4 t, 8 t), at the load there is; on beyond the last
func by_load(a: Array) -> float:
	var t := pull * 14.0 / 4.0
	if t <= 1.0: return lerpf(a[0], a[1], t)
	if t <= 2.0: return lerpf(a[1], a[2], t - 1.0)
	return lerpf(a[2], a[2] * 0.68, (t - 2.0) / 1.5)


## how deep its feet stand in the ground, m: those that stand
func _in() -> float:
	var s := 0.0
	var n := 0
	for l: Dictionary in legs:
		if l.t >= 0.0: continue
		s += l["in"]
		n += 1
	return s / maxi(n, 1)


## a line for the screen: the load, and how the ground bears it
func footing() -> String:
	if glide.on(): return "Gliding   ·   %d km/h   ·   %d m up" % [roundi(glide.v * 3.6), maxi(roundi(glide.height()), 0)]
	var t := crates.line()
	if rolls.t > 0.0: return t + ("   ·   Mud" if mired > 0.3 else "")
	var w := "holds"
	if loose > 0.25: w = "slippery"
	elif mired > 0.5: w = "mud, it sinks"
	elif mired > 0.12: w = "soft"
	return t + "   ·   Ground: " + w + ("   ·   Feet %.1f m in" % _in() if _in() > 0.3 else "")


func _over() -> float:                                       # where the hull hangs: over its feet, and never close to the ground
	var s := 0.0
	for l: Dictionary in legs: s += place.z_at(Vector2(l.foot.x, l.foot.y))
	return maxf(lerpf(s / 8.0, place.z_at(g.pos), 0.35) + HIGH - 1.8 * loose + run.RISE * run.hard - 1.7 * heavy - 0.55 * _in(), _need()) - glide.dip - sag


## how high the hull must hang for what is under it and just ahead: the ground, the roofs, the thick of the trees' crowns (their tips it brushes)
func _need() -> float:
	if clock == need_at: return need
	need_at = clock
	var ground: float = place.z_at(g.pos)
	var at: Vector2 = g.pos + g.vel * 0.9
	need = maxf(place.z_at(at), place.z_at(g.pos + Vector2.from_angle(g.yaw) * 8.0)) + 8.4
	for h: int in round_[0]:
		if minf(_wall(h, at)[0], _wall(h, g.pos)[0]) < 9.5: need = maxf(need, _top(h) + UNDER + 1.0)
	var top := 0.0
	for i: int in round_[1]:
		if trees[i * 3 + 2] < 13.0: continue
		var t := Vector2(trees[i * 3], trees[i * 3 + 1])
		if minf(t.distance_squared_to(at), t.distance_squared_to(g.pos)) < 64.0: top = maxf(top, place.z_at(t) + trees[i * 3 + 2] * 0.75)
	var none_ := need
	need = minf(maxf(need, top + UNDER), maxf(ground + HIGHEST, need))
	over_wood = need > none_ + 0.5
	return need


var over_wood := false                   # (tall trees are what lifts it)
var tuck := 1.0                          # over them it draws its feet in: so high up, wide apart they would hold it back
var need := 0.0
var need_at := -1.0


func _lean() -> Vector2:                                     # the plane its feet stand on, a little flatter
	var fwd := Vector2.from_angle(g.yaw)
	var left := Vector2(-fwd.y, fwd.x)
	var mid := Vector3.ZERO                                  # (from their own middle: walking, the feet are left behind the hull, and that is no slope)
	var at: Array[Vector3] = []
	for l: Dictionary in legs:
		var o: Vector2 = Vector2(l.foot.x, l.foot.y) - g.pos
		var h: float = place.z_at(Vector2(l.foot.x, l.foot.y)) - z
		if l.slide >= 0.0: h -= 3.2                          # (it leans to one that slips)
		elif l.t >= 0.0: h -= 0.30                           # (and sinks a little to where no leg stands)
		at.append(Vector3(o.dot(fwd), o.dot(left), h))
		mid += at[-1] / 8.0
	var a := Vector2.ZERO
	var n := Vector2(0.01, 0.01)
	for q in at:
		var d := q - mid
		a += Vector2(d.x, d.y) * d.z
		n += Vector2(d.x * d.x, d.y * d.y)
	return (a / n * 0.7).clampf(-0.42, 0.42)


# --- how it is drawn

func draw() -> void:
	var ground: float = place.z_at(g.pos)
	var legs_on := 1.0 if rolls.t <= 0.0 else 0.0
	var breath: float = (1.0 - clampf(absf(speed), 0.0, 1.0)) * legs_on      # (still, it breathes: some centimetres)
	var at: Vector3 = g._w(g.pos + sway * legs_on, z + sin(clock * 1.5) * 0.07 * breath + run.bob())
	var b := Basis(Vector3.UP, g.yaw) * Basis(Vector3(0, 0, 1), tip.x + run.nod()) * Basis(Vector3(1, 0, 0), tip.y)
	hull.transform = Transform3D(b.scaled_local(Vector3(K, K, K)), at)
	told.far = 0.0
	_sink()
	var soil := PackedFloat32Array()
	for i in 8:
		var l: Dictionary = legs[i]
		var hip := at + b * Vector3(l.hip.x, 0.0, -l.hip.y)
		var foot: Vector3 = g._w(Vector2(l.foot.x, l.foot.y), l.foot.z - l["in"])
		soil.append(place.z_at(Vector2(l.foot.x, l.foot.y)) if l["in"] > 0.02 else -1e6)
		told.far = maxf(told.far, foot.distance_to(hip))
		var w := foot - hip
		var d := clampf(w.length(), (Mesh_.LOW - Mesh_.A + 0.1) * K, (Mesh_.LOW + Mesh_.A - 0.02) * K)
		var knee := _knee(hip, foot, run.knee(i, b))
		var toe := hip + w.normalized() * d
		var k: float = rolls.fold(i) if rolls.t > 0.0 else 0.0
		if k > 0.0:                                          # (folding, or folded)
			var way := rolls.pose(i, k, b, (knee - hip).normalized(), (toe - knee).normalized())
			knee = hip + way[0] * (Mesh_.A - Mesh_.IN_UP * k) * K
			toe = knee + way[1] * (Mesh_.LOW - Mesh_.IN_LOW * k) * K
		drawn[i] = [hip, knee, toe]
		var on := [_along(hip, knee), _along(knee, toe)]
		for a: Array in leg_m: a[0].set_instance_transform(i, on[a[1]].translated_local(Vector3(-a[2] * k, 0, 0)))
		parts.leg(i, on[1], k)
	rolls.draw(b, at)
	parts.draw(g.get_process_delta_time())
	balls.draw()
	crates.draw()
	glide.draw()
	birds.draw()
	g.car_mat.set_shader_parameter("stand", ground)
	if skin.on:
		tip_mat.set_shader_parameter("soil", soil)
		tip_mat.set_shader_parameter("coat", coat)
		tip_mat.set_shader_parameter("toe", drawn.map(func(d: Array) -> Vector3: return d[2]))
		var inv := Projection(hull.transform.affine_inverse())
		for m: ShaderMaterial in [skin.hull_mat, skin.cover_mat]: m.set_shader_parameter("keep", 1.0 - rolls.t)
		for m: ShaderMaterial in [skin.hull_mat, skin.leg_mat, tip_mat, skin.cover_mat]:
			m.set_shader_parameter("stand", ground)
			m.set_shader_parameter("to_hull", inv)
	# (in the air: its shadow lies far off, where the sun lays it)
	var high: float = maxf(glide.height(), 0.0) if glide.on() else 0.0
	var under: Vector2 = g.pos
	var sl: Vector2 = place.slope_at(under)
	if high > 0.0:
		var ray: Vector2 = -Vector2(g.sun_dir.x, g.sun_dir.y) / maxf(g.sun_dir.z, 0.1)      # (m along the ground for each down)
		var first := 0.0
		var last := 8.0
		while last < 600.0 and z - last > place.z_at(g.pos + ray * last):
			first = last
			last += 12.0
		for i in 7:
			var mid := (first + last) / 2.0
			if z - mid > place.z_at(g.pos + ray * mid): first = mid
			else: last = mid
		under = g.pos + ray * lerpf(0.0, last, smoothstep(0.0, 6.0, high))
		var wide: Vector2 = Vector2(place.z_at(under + Vector2(18, 0)) - place.z_at(under - Vector2(18, 0)), place.z_at(under + Vector2(0, 18)) - place.z_at(under - Vector2(0, 18))) / 36.0
		sl = sl.lerp(wide, smoothstep(0.0, 6.0, high))
	var low: float = place.z_at(under)
	shade.set_shader_parameter("to_sun", g.sun_dir)
	shade.set_shader_parameter("on", Vector3(under.x, under.y, low))
	shade.set_shader_parameter("slope", sl)
	# (its shadow is drawn anew only when it has moved, every second frame at most: the picture goes with it between)
	shade_wait -= 1
	var stands := [hull.transform.origin.snappedf(0.02), hull.transform.basis.x.snappedf(0.01), hull.transform.basis.y.snappedf(0.01), rolls.t, rolls.turned, skin.on]
	for l: Dictionary in legs: stands.append((l.foot as Vector3).snappedf(0.02))
	if stands != shade_was and shade_wait <= 0 and not no_shade:
		shade_was = stands
		shade_wait = 2
		var ahead := Vector3(0, -0.573576436, -0.819152044)
		eye.position = g._w(under, low) - ahead * 300.0
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	for m: ShaderMaterial in g.square_mats():
		m.set_shader_parameter("walk", Vector3(under.x, under.y * 0.573576436 + low * 0.819152044, 0.001 if no_shade else SHADE))
		m.set_shader_parameter("aloft", smoothstep(2.0, 25.0, high))
		m.set_shader_parameter("walk_t", view.get_texture())
	g.dust.emitting = since < 0.12


## its tips go into soft ground under its weight, and come out as it lifts them; not into rock
var sunk_at := 0.0


var coat := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])      # m: how far up from its tip each leg is muddy
func _sink() -> void:
	var dt := clampf(clock - sunk_at, 0.0, 0.1)
	sunk_at = clock
	for i in 8:                                              # (the ground stays on it; it dries and falls off, in water it is washed)
		var f := Vector2(legs[i].foot.x, legs[i].foot.y)
		var washed: bool = place.water != null and place.water.depth(f) > 0.3
		coat[i] = maxf(move_toward(coat[i], 0.0, dt * (1.5 if washed else 0.05)), 0.0 if washed else (legs[i]["in"] + 0.15) * smoothstep(0.3, 1.4, legs[i]["in"]))
	for l: Dictionary in legs:
		if l.t >= 0.0 or not skin.on or rolls.t > 0.0:
			l.deep = -1.0
			l["in"] = move_toward(l["in"], 0.0, dt * 6.0)
			continue
		if l.deep < 0.0: l.deep = ground_.deep_at(Vector2(l.foot.x, l.foot.y))
		else: l.deep = minf(l.deep + dt * 0.10 * ground_.wide * heavy * ground_.mud_at(Vector2(l.foot.x, l.foot.y)), 5.5 * ground_.wide)      # (in mud, standing still, it goes on sinking)
		l["in"] = lerpf(l["in"], l.deep, 1.0 - exp(-dt * lerpf(9.0, 4.0, heavy)))


func _along(a: Vector3, b: Vector3) -> Transform3D:
	var x := (b - a).normalized()
	var s := x.cross(Vector3.UP).normalized()                  # (the leg's own right)
	return Transform3D(Basis(x, s.cross(x), s).scaled_local(Vector3(K, K, K)), a)
