extends RefCounted
## The painted view from the seat: the same place as the LiDAR's, with the map's own ground, roofs and walls under a low sun
## (tools/painted.py makes what it needs). Its things are on a layer of their own; the light is in the shaders alone.

const LAYER := 8
const Place := preload("res://scripts/place.gd")
const Day := preload("res://scripts/day.gd")
const VARIANTS := 4
#              cards, their width (of the crown's radius), from, to (m)
const LODS := [[250, 0.42, 0.0, 62.0], [64, 0.78, 62.0, 210.0], [9, 1.55, 210.0, 0.0]]

var mats: Array[ShaderMaterial] = []
var sky: ShaderMaterial
var solid: ShaderMaterial                # for the things both views share (shape.gd)
var cabin: ShaderMaterial
var tex := {}
var day: Day
var windows: ArrayMesh
var pics: Texture2DArray


func _tex(p: String, mip := true) -> ImageTexture:
	var im := Image.new()
	var b := FileAccess.get_file_as_bytes(p)
	if p.ends_with(".jpg"): im.load_jpg_from_buffer(b)
	else: im.load_png_from_buffer(b)
	if mip: im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _bin(p: String, most: int) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(p).decompress_dynamic(most, FileAccess.COMPRESSION_DEFLATE)


func mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	for k: String in tex:
		m.set_shader_parameter(k, tex[k])
	mats.append(m)
	return m


func _put(world: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.layers = LAYER
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(i)
	return i


func open(world: Node3D, dir: String, place: RefCounted, org: Vector3, height_t: Texture2D, roads_t: Texture2D,
		ground: Mesh, far: Mesh, marks: Mesh) -> bool:
	var at := dir + "/painted/"
	if not FileAccess.file_exists(at + "houses.bin"):
		return false
	day = Day.new()
	world.add_child(day)
	day.open(ImageTexture.create_from_image(Image.create_from_data(place.n, place.n, false, Image.FORMAT_RH, _bin(at + "top.bin", 1 << 24))), place.n, place.size)
	tex = {"height_t": height_t, "roads_t": roads_t, "under_t": place.tex.under, "light_t": place.tex.light,
		"shade_t": day.shade(0), "shade_u": day.shade(1),
		"noise_t": _tex(at + "noise.png"), "leaf_t": _tex(at + "leaf.png"), "size": place.size, "zmin": place.zmin, "org": org,
		"win": Vector4(place.u0, place.v0, place.size, place.size * Place.SP)}
	_put(world, ground, mat("painted_ground"))
	var fm := mat("painted_ground")
	fm.set_shader_parameter("near_mesh", 0.0)
	_put(world, far, fm)
	_put(world, marks, mat("painted_mark"))
	_houses(world, at)
	_trees(world, at)
	_grass(world, place)
	sky = mat("painted_sky")
	mats.erase(sky)
	cabin = mat("painted_cabin")
	day.mats = mats.duplicate()
	day.sky = sky
	return true


func _houses(world: Node3D, at: String) -> void:
	var b := _bin(at + "houses.bin", 1 << 26)
	var n := b.size() / 64                                     # (16 numbers a corner)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = b.slice(0, n * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = b.slice(n * 12, n * 24).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = b.slice(n * 24, n * 32).to_vector2_array()
	a[Mesh.ARRAY_COLOR] = b.slice(n * 32, n * 48).to_color_array()
	a[Mesh.ARRAY_CUSTOM0] = b.slice(n * 48, n * 64).to_float32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var sheet := Image.new()
	sheet.load_jpg_from_buffer(FileAccess.get_file_as_bytes(at + "pics.jpg"))
	var w := sheet.get_width()
	var layers: Array[Image] = []
	for i in sheet.get_height() / w:
		var l := sheet.get_region(Rect2i(0, i * w, w, w))
		l.generate_mipmaps()
		layers.append(l)
	var ta := Texture2DArray.new()
	ta.create_from_images(layers)
	var hm := mat("painted_house")
	hm.set_shader_parameter("pics", ta)
	_put(world, m, hm)
	# the windows alone, for the picture from above (drive.gd)
	var pick := PackedInt32Array()
	var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	for i in n:
		if int(cu[i * 4 + 1] + 0.5) == 2: pick.append(i)
	a[Mesh.ARRAY_INDEX] = pick
	windows = ArrayMesh.new()
	windows.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	pics = ta


## a crown a metre round and a metre high, its foot at 0, and its trunk
func _crown(cards: int, wide: float, seed_: int, trunk: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray()
	var dir := func() -> Vector3: return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
	var l1: Vector3 = dir.call()
	var l2: Vector3 = dir.call()
	for i in cards:
		var q: Vector3 = dir.call()
		var deep := pow(rng.randf_range(0.45, 1.0), 0.4)
		var lump := 1.0 + 0.15 * sin(q.dot(l1) * 5.0 + 2.0) + 0.10 * sin(q.dot(l2) * 9.0)
		var mid := Vector3(q.x, q.y * 0.36, q.z) * deep * lump + Vector3(0, 0.64, 0)
		var a: Vector3 = dir.call()
		var b := a.cross(dir.call()).normalized()
		a *= wide * 0.5; b *= wide * 0.5
		a.y *= 0.42; b.y *= 0.42                                  # (a crown is some 2.4 times as high as its radius)
		var t := float(rng.randi_range(0, 3))
		var k := (0.45 + 0.75 * deep * deep * deep) * rng.randf_range(0.8, 1.2)
		var p := [mid - a - b, mid + a - b, mid + a + b, mid - a + b]
		var u := [Vector2(t + 0.01, 1), Vector2(t + 0.99, 1), Vector2(t + 0.99, 0), Vector2(t + 0.01, 0)]
		for j: int in [0, 1, 2, 0, 2, 3]:
			v.append(p[j]); nn.append(q); uv.append(u[j]); c.append(Color(k, k, k))
	if trunk:
		for i in 6:
			var d0 := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6))
			var d1 := Vector3(cos(TAU * (i + 1) / 6), 0, sin(TAU * (i + 1) / 6))
			var p := [d0 * 0.075 - Vector3(0, 0.03, 0), d1 * 0.075 - Vector3(0, 0.03, 0), d1 * 0.04 + Vector3(0, 0.5, 0), d0 * 0.04 + Vector3(0, 0.5, 0)]
			for j: int in [0, 1, 2, 0, 2, 3]:
				v.append(p[j]); nn.append(d0); uv.append(Vector2(9, 0)); c.append(Color.WHITE)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## the trees by squares of ground, each square in three degrees of detail
func _trees(world: Node3D, at: String) -> void:
	var f := _bin(at + "trees.bin", 1 << 24).to_float32_array()
	var m := mat("painted_leaf")
	var crowns := []
	for l: Array in LODS:
		var r := []
		for i in VARIANTS: r.append(_crown(l[0], l[1], 7 + i, l[0] > 20))
		crowns.append(r)
	var cells := {}
	for i in range(0, f.size(), 8):
		var side := 40.0 if maxf(absf(f[i]), absf(f[i + 2])) < 280.0 else 110.0
		var key := Vector3i(floori(f[i] / side), floori(f[i + 2] / side), int(side))
		if not cells.has(key): cells[key] = PackedInt32Array()
		cells[key].append(i)
	for key: Vector3i in cells:
		var who: PackedInt32Array = cells[key]
		for l in LODS.size():
			if key.z > 50 and l == 0: continue                    # (one never drives there)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = crowns[l][absi(key.x * 7 + key.y * 3) % VARIANTS]
			mm.instance_count = who.size()
			for j in who.size():
				var i := who[j]
				var r := f[i + 3]
				mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, float(i) * 1.7).scaled(Vector3(r, f[i + 4], r)), Vector3(f[i], f[i + 1], f[i + 2])))
				mm.set_instance_color(j, Color(f[i + 5], f[i + 6], f[i + 7]))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = m
			n.layers = LAYER
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_begin = 0.0 if key.z > 50 and l == 1 else LODS[l][2]
			n.visibility_range_end = LODS[l][3]
			world.add_child(n)


func _grass(world: Node3D, place: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 16000
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat("painted_grass")
	n.layers = LAYER
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-place.size, -20, -place.size), Vector3(place.size * 2, 300, place.size * 2))
	world.add_child(n)
