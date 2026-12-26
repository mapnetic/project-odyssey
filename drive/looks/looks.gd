extends Node3D
## Three looks for the view from the seat, side by side (Adrian, 26 Dec 2026: "as for the first person... it will be hard to
## find a style... for now it seems so dry", then "make the three pictures"). Only pictures: the game is as it was.
##   godot --path drive res://looks/looks.tscn -- --data <data.py's out> --out <folder> [--only 0|1|2]

const Place := preload("res://scripts/place.gd")
const Cabin := preload("res://scripts/cabin.gd")
const Motor := preload("res://scripts/motor.gd")
const DIR := "res://data/petresti"

var place := Place.new()
var org := Vector3.ZERO
var look := 0
var mats: Array[ShaderMaterial] = []


func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://looks/%s.gdshader" % n)
	m.set_shader_parameter("look", look)
	m.set_shader_parameter("org", org)
	m.set_shader_parameter("win", Vector4(place.u0, place.v0, place.size, place.size * Place.SP))
	mats.append(m)
	return m


func _read(p: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(p).to_float32_array()


func _put(mesh: Mesh, m: Material, shadow := true) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	return i


## corners of `n` numbers: x y z, normal, (u v,) colour -> a mesh
func _soup(f: PackedFloat32Array, n: int, house := false) -> ArrayMesh:
	var k := f.size() / n
	var v := PackedVector3Array(); v.resize(k)
	var nn := PackedVector3Array(); nn.resize(k)
	var uv := PackedVector2Array(); uv.resize(k)
	var c := PackedColorArray(); c.resize(k)
	var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array()
	if house: c0.resize(k * 4); c1.resize(k * 4)
	var at := 8 if n > 9 else 6
	for i in k:
		var j := i * n
		v[i] = Vector3(f[j] - org.x, f[j + 2] - org.z, org.y - f[j + 1])
		nn[i] = Vector3(f[j + 3], f[j + 5], -f[j + 4])
		if n > 9: uv[i] = Vector2(f[j + 6], f[j + 7])
		if house:
			for q in 3:
				c1[i * 4 + q] = f[j + 8 + q]
				c0[i * 4 + q] = f[j + 11 + q]
		else:
			c[i] = Color(f[j + at], f[j + at + 1], f[j + at + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = nn; a[Mesh.ARRAY_TEX_UV] = uv
	var flags := 0
	if house:
		a[Mesh.ARRAY_CUSTOM0] = c0; a[Mesh.ARRAY_CUSTOM1] = c1
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	else:
		a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	return m


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var data := ""
	var out := ""
	for i in a.size():
		if a[i] == "--data": data = a[i + 1]
		if a[i] == "--out": out = a[i + 1]
		if a[i] == "--only": look = int(a[i + 1])
	place.open(DIR)
	org = Vector3(place.u0 + place.size / 2, place.y0 + place.size / 2, place.zmin)
	# the ground
	var ht := ImageTexture.create_from_image(Image.create_from_data(place.hn, place.hn, false, Image.FORMAT_RF, place.height.to_byte_array()))
	var rd := Image.new()
	rd.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + "/roads.png"))
	rd.convert(Image.FORMAT_RGH)
	var rt := ImageTexture.create_from_image(rd)
	var ground := []
	for near: float in [1.0, 0.0]:
		var m := _mat("ground")
		m.set_shader_parameter("height_t", ht)
		m.set_shader_parameter("roads_t", rt)
		m.set_shader_parameter("under_t", place.tex.under)
		m.set_shader_parameter("light_t", place.tex.light)
		m.set_shader_parameter("size", place.size)
		m.set_shader_parameter("zmin", place.zmin)
		m.set_shader_parameter("near_mesh", near)
		ground.append(m)
	var pm := PlaneMesh.new()
	pm.size = Vector2(place.size, place.size)
	pm.subdivide_width = 400; pm.subdivide_depth = 400
	pm.custom_aabb = AABB(Vector3(-place.size / 2, -5, -place.size / 2), Vector3(place.size, 150, place.size))
	_put(pm, ground[0])
	var ff := _read(DIR + "/far.f32")
	var fv := PackedVector3Array()
	for i in range(0, ff.size(), 3): fv.append(Vector3(ff[i] - org.x, ff[i + 2] - org.z, org.y - ff[i + 1]))
	var fa := []
	fa.resize(Mesh.ARRAY_MAX)
	fa[Mesh.ARRAY_VERTEX] = fv
	fa[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(DIR + "/far.i32").to_int32_array()
	var fm := ArrayMesh.new()
	fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fa)
	_put(fm, ground[1], false)
	# the dashes on the asphalt
	var mk := _read(DIR + "/marks.f32")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, mk.size(), 3):
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(mk[i] - org.x, mk[i + 2] - org.z - 0.02, org.y - mk[i + 1]))
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.86, 0.83, 0.76); dm.roughness = 1.0; dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_put(st.commit(), dm, false)
	# the houses, the trees, the grass
	var sheet := Image.new()
	sheet.load_png_from_buffer(FileAccess.get_file_as_bytes(data + "/pics.png"))
	var layers: Array[Image] = []
	for i in sheet.get_height() / 512:
		var l := sheet.get_region(Rect2i(0, i * 512, 512, 512))
		l.generate_mipmaps()
		layers.append(l)
	var ta := Texture2DArray.new()
	ta.create_from_images(layers)
	var hm := _mat("house")
	hm.set_shader_parameter("pics", ta)
	_put(_soup(_read(data + "/houses.f32"), 14, true), hm)
	var lm := _mat("leaf")
	if look == 1:
		_put(_soup(_read(data + "/blobs.f32"), 9), _blob())
	else:
		_put(_soup(_read(data + "/leaves.f32"), 11), lm)
		var gm := _mat("leaf")
		gm.set_shader_parameter("grass", 1.0)
		gm.set_shader_parameter("under_t", place.tex.under)
		_put(_soup(_read(data + "/grass.f32"), 11), gm, false)

	# the car, on its own side of the road
	var p := place.loop[0]
	var way := (place.loop[2] - p).normalized()
	p += way.rotated(-PI / 2) * 1.9
	var sl := place.slope_at(p)
	var x := Vector3(way.x, sl.dot(way), -way.y).normalized()
	var z := Vector3(-way.y, 0, -way.x).cross(x).cross(x) * 1.0
	z = x.cross(Vector3.UP).normalized()
	var car := Transform3D(Basis(x, z.cross(x), z), Vector3(p.x - org.x, place.z_at(p) - org.z, org.y - p.y))
	var cabin := Cabin.new()
	add_child(cabin)
	cabin.build(1)
	cabin.transform = car
	var motor := Motor.new()
	motor.fuel = 27.0; motor.heat = 84.0; motor.running = true
	cabin.live(motor, 11.5, 0.05, 11.5, 0.016)
	var cm := _mat("cabin")
	cm.set_shader_parameter("car_inv", Projection(car.affine_inverse()))
	for n in cabin.find_children("*", "MeshInstance3D", true, false):
		if n.material_override == cabin.mat: n.material_override = cm

	# the light
	var az := deg_to_rad([242.0, 215.0, 272.0][look])
	var alt := deg_to_rad([15.0, 38.0, 6.0][look])
	var to_sun := Vector3(sin(az) * cos(alt), sin(alt), -cos(az) * cos(alt))
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(to_sun, Vector3.ZERO)
	sun.light_color = [Color(1.0, 0.74, 0.44), Color(1.0, 0.93, 0.80), Color(0.42, 0.52, 0.85)][look]
	sun.light_energy = [2.6, 1.0, 0.45][look]
	sun.shadow_enabled = true
	sun.shadow_blur = [1.0, 2.6, 2.5][look]
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.05
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.42
	sun.shadow_normal_bias = 1.4
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://looks/sky.gdshader")
	sm.set_shader_parameter("look", look)
	sm.set_shader_parameter("sun", to_sun)
	env.sky.sky_material = sm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = [Color(0.66, 0.68, 0.84), Color(0.92, 0.90, 0.86), Color(0.30, 0.38, 0.62)][look]
	env.ambient_light_energy = [1.55, 0.62, 3.4][look]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if look != 1 else Environment.TONE_MAPPER_LINEAR
	env.tonemap_white = 3.0
	env.fog_enabled = true
	env.fog_light_color = [Color(0.86, 0.70, 0.56), Color(0.82, 0.78, 0.66), Color(0.12, 0.13, 0.23)][look]
	env.fog_density = [0.0011, 0.0004, 0.0016][look]
	env.fog_sky_affect = 0.0
	if look != 1:
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 0.95
	if look == 2:
		for m: float in [-0.55, 0.55]:
			var s := SpotLight3D.new()
			s.light_color = Color(1.0, 0.83, 0.55)
			s.light_energy = 150.0
			s.spot_range = 60.0
			s.spot_angle = 30.0
			s.spot_attenuation = 1.1
			s.shadow_enabled = m < 0
			cabin.add_child(s)
			s.position = Vector3(2.2, 0.62, m)
			s.rotation = Vector3(-0.085, -PI / 2, 0)
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 58; cam.near = 0.12; cam.far = 4000
	add_child(cam)
	cam.transform = car * Transform3D(Basis(Vector3.UP, -PI / 2) * Basis(Vector3.RIGHT, -0.065), Cabin.EYE)
	cam.current = true
	for i in 6:
		cabin.live(motor, 11.5, 0.05, 11.5, 0.016)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/look%d.png" % look)
	print("look ", look, " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()


func _blob() -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.62, 0.92, 0.42)
	return m
