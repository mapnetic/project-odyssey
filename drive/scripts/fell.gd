extends RefCounted
## The woods over a ruin, cleared (Adrian: "the trees... should one see that they are cut?"): the two round drones go round the house (balls.gd), behind each the
## picture of the woods opens into that of the ruin (square.gdshader: cut), and each tree falls from where it stood in it (tools/fell.py), its log lies there a while.

const KINDS := 4
const FALL := 1.5                        # s
const LIES := 9.0                        # s, a log, before it is taken
const CELL := Vector2(30.0, 18.0)        # m, of a tree 10 m high
const FOOT := Vector2(18.0, 6.0)
const MOST := 320

var wide: RefCounted                     # wide.gd
var trees := {}                          # {house's name: [[kind, x, y, z, height]...]}
var now := {}                            # the one being cleared: {house, name, at, uv, from, to, left, whole}
var was := {}                            # Vector2i: a square's picture as it was before
var mats := {}                           # Vector2i: its material
var down := []                           # [{kind, uv, high, side, t}], what falls or lies
var show_: MultiMeshInstance3D
var told := {"fell": 0, "most": 0}


func _init(w: RefCounted, dir: String) -> void:
	wide = w
	var f := dir + "/h/trees.json"
	if not FileAccess.file_exists(f) or not FileAccess.file_exists(dir + "/h/fall.webp"): return
	trees = JSON.parse_string(FileAccess.get_file_as_string(f))
	var im := Image.new()
	im.load_webp_from_buffer(FileAccess.get_file_as_bytes(dir + "/h/fall.webp"))
	im.generate_mipmaps()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fell.gdshader")
	m.set_shader_parameter("map_t", ImageTexture.create_from_image(im))
	m.render_priority = 1
	var q := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var up := Vector3(0, wide.CP, -wide.SP)
	var p := func(x: float, y: float) -> Vector3: return Vector3(x * CELL.x - FOOT.x, 0, 0) + up * (y * CELL.y - FOOT.y)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([p.call(0, 0), p.call(1, 0), p.call(1, 1), p.call(0, 1)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	q.surface_set_material(0, m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = MOST
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	show_ = MultiMeshInstance3D.new()
	show_.multimesh = mm
	show_.visible = false
	wide.holder.add_child(show_)


## the first drone is at it: from which side each of the two goes round, counted from the east
func begin(house: int, from: Array) -> void:
	var h: Dictionary = wide.houses.all[house]
	now = {"house": house, "at": h.at, "uv": _uv(h.at, wide.z_at(h.at)), "from": from, "to": [0.0, 0.0], "left": []}
	for t: Array in trees.get(h.name, []):
		if float(t[4]) < 2.0: continue
		var p := Vector2(t[1], t[2])
		var a: float = (p - h.at).angle()
		var n := 0 if fposmod(a - from[0], TAU) < PI else 1
		now.left.append([fposmod(a - from[n], TAU), n, t, p])
	was.clear()
	mats.clear()
	for k: Vector2i in wide.houses.patches:
		if wide.laid.get(k) != null: was[k] = wide.laid[k].pic
	wide.houses.put(house, 1)


func _uv(p: Vector2, z: float) -> Vector2: return Vector2(p.x, p.y * wide.SP + z * wide.CP)


## a square's new picture (wide.gd): it shows only where they have been; false: not one of this house's
func dress(k: Vector2i, m: ShaderMaterial) -> bool:
	if now.is_empty() or not was.has(k): return false
	mats[k] = m
	m.set_shader_parameter("was_t", was[k])
	m.set_shader_parameter("cut_at", Vector3(now.uv.x, now.uv.y, 1.0))
	_open(m)
	return true


func _open(m: ShaderMaterial) -> void:
	m.set_shader_parameter("cut", Vector4(now.from[0], now.to[0], now.from[1], now.to[1]))


## drone n has come round as far as p
func at(n: int, p: Vector2) -> void:
	if now.is_empty(): return
	var a := fposmod((p - now.at as Vector2).angle() - now.from[n], TAU)
	if a < PI + 0.6 and a < now.to[n] + 1.0: now.to[n] = maxf(now.to[n], a)
	for m: ShaderMaterial in mats.values(): _open(m)
	for t: Array in now.left.duplicate():
		if t[1] == n and t[0] < now.to[n] + 0.10: _fell(t)


func _fell(t: Array) -> void:
	now.left.erase(t)
	if down.size() >= MOST: return
	var z: float = wide.z_at(t[3])
	down.append({"kind": int(t[2][0]), "uv": _uv(t[3], z), "high": float(t[2][4]), "side": int(t[3].x < now.at.x), "t": -randf() * 0.25})
	down.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.uv.y > b.uv.y)
	told.fell += 1
	told.most = maxi(told.most, down.size())


## one of the forest's (wood.gd)
func one(kind: int, p: Vector2, high: float) -> void:
	if down.size() >= MOST: return
	down.append({"kind": kind, "uv": _uv(p, wide.z_at(p)), "high": high, "side": randi() % 2, "t": -randf() * 0.35})
	down.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.uv.y > b.uv.y)
	told.fell += 1
	told.most = maxi(told.most, down.size())


func done() -> void:
	if now.is_empty(): return
	for t: Array in now.left.duplicate(): _fell(t)
	for m: ShaderMaterial in mats.values():
		m.set_shader_parameter("cut_at", Vector3.ZERO)
		m.set_shader_parameter("was_t", null)
	now = {}
	was.clear()
	mats.clear()


func live(dt: float) -> void:
	if show_ == null: return
	show_.visible = not down.is_empty()
	if down.is_empty(): return
	var mm := show_.multimesh
	var n := 0
	for d: Dictionary in down.duplicate():
		d.t += dt
		var lies: float = d.t - FALL
		if lies > (LIES if d.kind != 3 else 0.6):
			down.erase(d)
			continue
		# it leans, then goes faster and faster; the crown gone, the log
		var f := 6.0 * pow(clampf(d.t / FALL, 0.0, 1.0), 2.2)
		var a := 1.0
		if d.kind == 3:                                      # (a bush: it leans and is gone)
			f *= 0.6
			a = 1.0 - smoothstep(-0.4, 0.3, lies)
		else:
			f += smoothstep(0.5, 1.3, lies)
			a = 1.0 - smoothstep(LIES - 1.0, LIES, lies)
		var s: float = d.high / 10.0
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(s, s, s)), wide._on(d.uv) + Vector3(0, wide.SP, wide.CP) * 0.5))
		mm.set_instance_custom_data(n, Color(d.kind * 2 + d.side, f, a, 0))
		n += 1
	mm.visible_instance_count = n
