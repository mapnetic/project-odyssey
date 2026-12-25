extends Control
## The car's LiDAR in a window over the picture: the same place from the driver's seat, as the drones of the game see it
## (its calm style, or the shapes' echo). Its things are on a layer of their own, drawn by its own camera alone.

const LAYER := 2
const EYE := Vector3(0.10, 1.52, 0.0)         # in the car (x forward, y up): over the bonnet
const STYLES := ["calm", "echo"]

var view := SubViewport.new()
var cam := Camera3D.new()
var pic := TextureRect.new()
var title := Label.new()
var echo := MeshInstance3D.new()
var hood := MeshInstance3D.new()
var mats: Array[ShaderMaterial] = []
var style := 0
var large := false
var look := Basis.IDENTITY
var right := true                        # which side of the screen it is on: never over the car
var under := 0.0


func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	mats.append(m)
	return m


func _put(world: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.layers = LAYER
	world.add_child(i)
	return i


func _mesh(kind: Mesh.PrimitiveType, arr: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	for k: int in arr:
		a[k] = arr[k]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(kind, a)
	return m


## the place's metres (x east, y north, z up), three a corner -> the scene's
func _corners(f: PackedFloat32Array, step: int, org: Vector3) -> PackedVector3Array:
	var v := PackedVector3Array()
	v.resize(f.size() / step)
	for i in v.size():
		var j := i * step
		v[i] = Vector3(f[j] - org.x, f[j + 2] - org.z, org.y - f[j + 1])
	return v


func open(world: Node3D, dir: String, place: RefCounted, org: Vector3) -> bool:
	if not FileAccess.file_exists(dir + "/solid.f32"):
		return false
	var read := func(n: String) -> PackedFloat32Array:
		return FileAccess.get_file_as_bytes(dir + "/" + n).to_float32_array()
	# the ground: the place's own, and the relief round it
	var gm := _mat("lidar_ground")
	var fm := _mat("lidar_ground")
	var hb: PackedByteArray = (place.height as PackedFloat32Array).to_byte_array()
	var ht := ImageTexture.create_from_image(Image.create_from_data(place.hn, place.hn, false, Image.FORMAT_RF, hb))
	var rd := Image.new()
	rd.load_png_from_buffer(FileAccess.get_file_as_bytes(dir + "/roads.png"))
	for m: ShaderMaterial in [gm, fm]:
		m.set_shader_parameter("height_t", ht)
		m.set_shader_parameter("roads_t", ImageTexture.create_from_image(rd))
		m.set_shader_parameter("size", place.size)
		m.set_shader_parameter("zmin", place.zmin)
	fm.set_shader_parameter("near_mesh", 0.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(place.size, place.size)
	pm.subdivide_width = 266
	pm.subdivide_depth = 266
	pm.custom_aabb = AABB(Vector3(-place.size / 2, -5, -place.size / 2), Vector3(place.size, 150, place.size))
	_put(world, pm, gm)
	_put(world, _mesh(Mesh.PRIMITIVE_TRIANGLES, {Mesh.ARRAY_VERTEX: _corners(read.call("far.f32"), 3, org),
		Mesh.ARRAY_INDEX: FileAccess.get_file_as_bytes(dir + "/far.i32").to_int32_array()}), fm)
	# the houses and the fences
	var f: PackedFloat32Array = read.call("solid.f32")
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	a.resize(f.size() / 7)
	b.resize(f.size() / 7)
	for i in a.size():
		a[i] = Vector2(f[i * 7 + 3], f[i * 7 + 4])
		b[i] = Vector2(f[i * 7 + 5], f[i * 7 + 6])
	_put(world, _mesh(Mesh.PRIMITIVE_TRIANGLES, {Mesh.ARRAY_VERTEX: _corners(f, 7, org), Mesh.ARRAY_TEX_UV: a,
		Mesh.ARRAY_TEX_UV2: b}), _mat("lidar_solid"))
	_put(world, _mesh(Mesh.PRIMITIVE_POINTS, {Mesh.ARRAY_VERTEX: _corners(read.call("points.f32"), 3, org)}), _mat("lidar_points"))
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.80, 0.76, 0.64)
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(world, _mesh(Mesh.PRIMITIVE_TRIANGLES, {Mesh.ARRAY_VERTEX: _corners(read.call("marks.f32"), 3, org)}), white)
	# the bonnet, seen from the seat: dark, its edges and its two creases drawn
	var ridge := [Vector3(-0.3, 0.93, 0), Vector3(0.75, 0.93, 0), Vector3(2.06, 0.86, 0)]
	var rim := [Vector3(-0.3, 0.87, 0.78), Vector3(0.75, 0.87, 0.76), Vector3(2.0, 0.80, 0.72)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: float in [1.0, -1.0]:
		var side := Vector3(1, 1, m)
		var put := func(p: Array, c: Color) -> void:
			for i: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.add_vertex(p[i])
		var line := func(p: Vector3, q: Vector3, w: float, c: Color) -> void:
			var o := (q - p).cross(Vector3.UP).normalized() * w
			var up := Vector3(0, 0.006, 0)
			put.call([p - o + up, q - o + up, q + o + up, p + o + up], c)
		var line_c := Color(0.62, 0.66, 0.68)
		for i in 2:
			put.call([ridge[i], ridge[i + 1], rim[i + 1] * side, rim[i] * side], Color(0.155, 0.175, 0.20))
			line.call(rim[i] * side, rim[i + 1] * side, 0.010, line_c)
		put.call([ridge[2], rim[2] * side, (rim[2] - Vector3(0, 0.3, 0)) * side, ridge[2] - Vector3(0, 0.3, 0)], Color(0.10, 0.11, 0.13))
		line.call(ridge[2], rim[2] * side, 0.012, line_c)
		line.call((ridge[1] as Vector3).lerp(rim[1] * side, 0.55), (ridge[2] as Vector3).lerp(rim[2] * side, 0.5), 0.006, line_c.darkened(0.35))
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.vertex_color_use_as_albedo = true
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	hood.mesh = st.commit()
	hood.material_override = dark
	hood.layers = LAYER
	world.add_child(hood)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _mat("lidar_sky")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	cam.environment = env
	cam.cull_mask = LAYER
	cam.fov = 60
	cam.near = 0.3
	cam.far = 4000
	view.msaa_3d = Viewport.MSAA_2X
	view.audio_listener_enable_3d = false
	view.add_child(cam)
	add_child(view)
	view.world_3d = world.get_world_3d()
	cam.current = true
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	echo.mesh = qm
	echo.material_override = _mat("lidar_echo")
	(echo.material_override as ShaderMaterial).render_priority = 100
	echo.extra_cull_margin = 16000
	echo.layers = LAYER
	echo.visible = false
	cam.add_child(echo)
	echo.position = Vector3(0, 0, -1)

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = view.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	add_child(title)
	resized.connect(_lay)
	get_viewport().size_changed.connect(_lay)
	_lay()
	return true


func _lay() -> void:
	var s := get_viewport_rect().size
	var w := roundf(s.x * (0.62 if large else 0.40))
	var h := roundf(w * 9.0 / 16.0)
	position = Vector2(s.x - w - 24 if right else 24.0, 24)
	size = Vector2(w, h + 24)
	pic.position = Vector2(0, 24)
	pic.size = Vector2(w, h)
	title.position = Vector2(10, 2)
	title.text = "CAR-1  ·  LIDAR, %s" % STYLES[style].to_upper()
	var k := get_viewport().get_screen_transform().get_scale().x
	var px := minf(w * k, 1280.0)
	view.size = Vector2i(int(px), int(px * 9.0 / 16.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2(-1, 0), size + Vector2(2, 1)), Color(0.055, 0.066, 0.08, 0.95))
	draw_rect(Rect2(Vector2(-1, 0), size + Vector2(2, 1)), Color(0.30, 0.36, 0.42, 0.9), false, 1.0)


## L: the next style, then off, then back
func next() -> void:
	if not visible:
		visible = true
		style = 0
	elif style + 1 < STYLES.size():
		style += 1
	else:
		visible = false
	echo.visible = style == 1
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	_lay()


func resize() -> void:
	large = not large
	_lay()


## the car's place on the screen: under the window for a moment, and the window goes to the other side
func clear_of(p: Vector2, dt: float) -> void:
	under = under + dt if visible and Rect2(position, size).grow(30).has_point(p) else 0.0
	if under > 0.25:
		under = 0.0
		right = not right
		_lay()


## how far the picture moves aside for it (a share of the screen's width and height)
func aside() -> Vector2:
	if not visible:
		return Vector2.ZERO
	return Vector2((0.31 if large else 0.10) * (1.0 if right else -1.0), 0.0 if large else 0.10)


## the car as it stands, its body on its springs, its speed
func follow(car: Transform3D, lean: Vector2, speed: float, steer: float, dt: float) -> void:
	if not visible:
		return
	var b := car.basis * Basis(Vector3(0, 0, 1), lean.x) * Basis(Vector3(1, 0, 0), lean.y)
	look = look.orthonormalized().slerp(b.orthonormalized(), 1.0 - exp(-dt * 14.0))   # (the road's small bumps out)
	hood.transform = Transform3D(look, car.origin)
	var turn := Basis(Vector3.UP, -PI / 2 + clampf(steer * 0.35, -0.2, 0.2))          # (looking a little into the bend)
	cam.transform = Transform3D(look * turn * Basis(Vector3.RIGHT, -0.02), car.origin + look * EYE)
	var way := car.basis.x
	var nose := car.origin + way * 2.2
	for m in mats:
		m.set_shader_parameter("car", Vector4(nose.x, nose.y, nose.z, speed))
		m.set_shader_parameter("way", Vector3(way.x, 0, way.z).normalized())
