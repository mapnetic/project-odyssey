extends Control
## The view from the driver's seat, over the whole screen (V; the picture from above is not drawn then): painted, or as the
## drones of the game see it (the LiDAR's calm style, or the shapes' echo). Its things are on a layer of their own, drawn by its own camera alone.

const LAYER := 2                         # what both of its views have: the cabin, the things (shape.gd)
const SCAN := 4                          # what the LiDAR alone has
const Painted := preload("res://scripts/painted.gd")
const Cabin := preload("res://scripts/cabin.gd")
const Shape := preload("res://scripts/shape.gd")
const PAINT := Color(0.40, 0.15, 0.055)
const STYLES := ["PAINTED", "LIDAR, CALM", "LIDAR, ECHO"]

var view := SubViewport.new()
var cam := Camera3D.new()
var pic := TextureRect.new()
var echo := MeshInstance3D.new()
var cabin := Cabin.new()
var mats: Array[ShaderMaterial] = []
var style := 1
var less := 0                             # 0..2: fewer pixels, for a slow computer (drive.gd)
var painted: Painted = null
var scan_env := Environment.new()
var paint_env: Environment
var head := Vector2.ZERO                 # where the driver looks: round (+ left), up
var scan: ShaderMaterial                 # shape.gd's things, as the LiDAR draws them; searched; with no warning on them
var spent: ShaderMaterial
var scan_plain: ShaderMaterial
var hull: Node3D                         # the car from outside, for who left it
var held := Node3D.new()                 # what one carries, before the eye
var foot := false
var idle := 0.0                          # s since the head was last moved
var look := Basis.IDENTITY


func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	mats.append(m)
	return m


func _put(world: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.layers = SCAN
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


func open(world: Node3D, dir: String, place: RefCounted, org: Vector3, bare := false) -> bool:      # (bare: the LiDAR alone, for the fixed cameras)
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
	rd.convert(Image.FORMAT_RGH)             # (blended in more than 8 bits: a road's edge has no steps)
	for m: ShaderMaterial in [gm, fm]:
		m.set_shader_parameter("height_t", ht)
		m.set_shader_parameter("roads_t", ImageTexture.create_from_image(rd))
		m.set_shader_parameter("size", place.size)
		m.set_shader_parameter("zmin", place.zmin)
		m.set_shader_parameter("org", org)
	fm.set_shader_parameter("near_mesh", 0.0)
	var pm := PlaneMesh.new()
	pm.size = Vector2(place.size, place.size)
	pm.subdivide_width = 266
	pm.subdivide_depth = 266
	pm.custom_aabb = AABB(Vector3(-place.size / 2, -5, -place.size / 2), Vector3(place.size, 150, place.size))
	_put(world, pm, gm)
	var far := _mesh(Mesh.PRIMITIVE_TRIANGLES, {Mesh.ARRAY_VERTEX: _corners(read.call("far.f32"), 3, org),
		Mesh.ARRAY_INDEX: FileAccess.get_file_as_bytes(dir + "/far.i32").to_int32_array()})
	_put(world, far, fm)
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
	_crowns(world, _corners(read.call("points.f32"), 3, org), place.size)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.80, 0.76, 0.64)
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lines: PackedVector3Array = _corners(read.call("marks.f32"), 3, org)       # (a gravel road has none)
	var marks := _mesh(Mesh.PRIMITIVE_TRIANGLES, {Mesh.ARRAY_VERTEX: lines}) if lines.size() else ArrayMesh.new()
	if lines.size(): _put(world, marks, white)
	painted = Painted.new()
	if bare: painted = null
	elif painted.open(world, dir, place, org, ht, gm.get_shader_parameter("roads_t"), pm, far, marks):
		mats.append_array(painted.mats)
	else:
		painted = null
	cabin.build(LAYER)
	world.add_child(cabin)
	scan = _mat("lidar_solid")
	spent = _mat("lidar_solid")
	spent.set_shader_parameter("spent", 1.0)
	scan_plain = scan.duplicate()
	hull = _hull().node(null, scan_plain)
	hull.visible = false
	world.add_child(hull)

	var env := scan_env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _mat("lidar_sky")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	if painted:
		paint_env = env.duplicate()
		paint_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		paint_env.sky = Sky.new()
		paint_env.sky.sky_material = painted.sky
		paint_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
		paint_env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		for m: ShaderMaterial in [scan, spent, scan_plain]:
			for k: String in ["shade_t", "shade_u", "noise_t", "size", "org"]:
				m.set_shader_parameter(k, painted.tex[k])
			painted.day.mats.append(m)
		if scan_plain not in mats: mats.append(scan_plain)
	cam.fov = 58
	cam.near = 0.12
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
	echo.layers = SCAN
	echo.visible = false
	cam.add_child(echo)
	cam.add_child(held)
	held.position = Vector3(0.34, -0.20, -0.75)
	held.rotation = Vector3(0.0, 1.1, 0.0)
	echo.position = Vector3(0, 0, -1)

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = view.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	_wear(0 if painted else 1)
	resized.connect(_lay)
	get_viewport().size_changed.connect(_lay)
	_lay()
	return true


## the trees' points, in squares: what is out of sight is not asked for, and the farther a square the fewer of its points (a forest's million and a
## half, all of them at every frame, were 22 ms on Adrian's card)
const SQUARE := 30.0
const FAR := [[0.12, 0.0], [0.38, 130.0], [1.0, 60.0]]       # so many of a square's points as far as (m; 0: always)

func _crowns(world: Node3D, v: PackedVector3Array, size_: float) -> void:
	var m := _mat("lidar_points")
	var n := ceili(size_ / SQUARE)
	var cells := []
	for i in n * n: cells.append(PackedVector3Array())
	for p in v:                                                       # (in no order in the file: any first part of a square is all of it, thinner)
		cells[clampi(int((p.z + size_ / 2) / SQUARE), 0, n - 1) * n + clampi(int((p.x + size_ / 2) / SQUARE), 0, n - 1)].append(p)
	for c: PackedVector3Array in cells:
		var a := 0
		for f: Array in FAR:
			var b := int(c.size() * f[0])
			if b - a > 2:
				var i := _put(world, _mesh(Mesh.PRIMITIVE_POINTS, {Mesh.ARRAY_VERTEX: c.slice(a, b)}), m)
				i.visibility_range_end = f[1]
			a = b


## the car's outside, its edges
func _hull() -> Shape:
	var s := Shape.new()
	s.block([-2.12, 2.12, 0.79, 0.28], [-2.15, 2.16, 0.82, 0.62], PAINT, 4, 0.0, true)
	s.block([-2.15, 2.16, 0.82, 0.62], [-2.08, 2.04, 0.755, 0.86], PAINT, 4)
	s.block([-1.32, 0.82, 0.735, 0.86], [-0.92, 0.20, 0.60, 1.37], Color(0.05, 0.065, 0.08), 2)
	s.block([-0.92, 0.20, 0.60, 1.37], [-0.86, 0.13, 0.55, 1.41], PAINT, 4)
	s.box(-0.80, 0.10, -0.34, 0.48, 1.47, 1.67, Color(0.16, 0.10, 0.06), 3)
	for x: float in [1.30, -1.14]:
		for y: float in [-0.80, 0.80]:
			s.block([x - 0.22, x + 0.22, 0.07, 0.02], [x - 0.30, x + 0.30, 0.07, 0.22], Color(0.022, 0.021, 0.021), 3, y)
			s.block([x - 0.30, x + 0.30, 0.07, 0.22], [x - 0.20, x + 0.20, 0.07, 0.56], Color(0.022, 0.021, 0.021), 3, y)
	return s


## one of the fixed cameras: at w, looking so; the car seen if it is the drone's
func fixed(w: Vector3, look_: Basis, car: Transform3D, with_car: bool, wide: float) -> void:
	_foot(true)
	held.visible = false
	hull.transform = car
	hull.visible = with_car
	cam.fov = wide
	cam.transform = Transform3D(look_ * Basis(Vector3.UP, -PI / 2), w)
	for m in mats:
		m.set_shader_parameter("car", Vector4(0, 0, 0, 0))
		m.set_shader_parameter("way", Vector3(0, 100.0, 0))


## on foot: the eye at w (the scene's), looking so; the car where it stands
func walk(w: Vector3, yaw: float, nod: float, bob: float, car: Transform3D) -> void:
	_foot(true)
	if not visible:
		return
	hull.transform = car
	cam.transform = Transform3D(Basis(Vector3.UP, yaw - PI / 2) * Basis(Vector3.RIGHT, nod), w + Vector3(0, absf(sin(bob)) * 0.035, 0))
	for m in mats:
		m.set_shader_parameter("car", Vector4(0, 0, 0, 0))
		m.set_shader_parameter("way", Vector3(0, 100.0, 0))    # (nothing to warn of)


func _foot(on: bool) -> void:
	if foot == on:
		return
	foot = on
	head = Vector2.ZERO
	cabin.visible = not on
	hull.visible = on
	held.visible = on
	_lay()


func _lay() -> void:
	size = get_viewport_rect().size
	pic.size = size
	var w := size.x
	var h := size.y
	var k := get_viewport().get_screen_transform().get_scale().x
	var px := minf(w * k, [1600.0, 1360.0, 1120.0][less])
	view.size = Vector2i(int(px), int(px * h / w))
	get_viewport().disable_3d = visible               # (one view at a time: Adrian, 27 Dec 2026)
	if painted: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if visible else Input.MOUSE_MODE_VISIBLE      # (the fixed cameras: drone.gd's)
	queue_redraw()


## the clock; the car's place, for its lamps and its own shade
func pass_time(car: Transform3D) -> void:
	if painted == null:
		return
	cabin.dash.clock = painted.day.clock()
	if visible and style == 0:
		var back := Projection(car.affine_inverse())
		for m in painted.day.mats: m.set_shader_parameter("car_back", back)


func ease_off(n: int) -> void:
	less = n
	_lay()


## one of its looks put on
func _wear(s: int) -> void:
	style = s
	var p := 1.0 if s == 0 else 0.0
	cam.cull_mask = LAYER | (Painted.LAYER if s == 0 else SCAN)
	cam.environment = paint_env if s == 0 else scan_env
	for m: ShaderMaterial in [scan, spent, scan_plain]:
		m.set_shader_parameter("painted", p)
	cabin.wear(painted.cabin if s == 0 else null)
	echo.visible = s == 2


## the seat's view over the whole screen, or none (V)
func show_it(on: bool) -> void:
	visible = on
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	ahead()
	_lay()


## L: the next of its looks
func next() -> void:
	_wear((style + 1) % STYLES.size() if painted or style + 1 < STYLES.size() else 1)


## the head turned by the mouse (pixels), all the way round
func turn(by: Vector2) -> void:
	if visible:
		head = Vector2(wrapf(head.x - by.x * 0.0028, -PI, PI), clampf(head.y - by.y * 0.0028, -0.75, 0.75))
		idle = 0.0


## (C, or a click) back to the road
func ahead() -> void:
	idle = 9.0


## the car as it stands, its body on its springs, its speed
func follow(car: Transform3D, lean: Vector2, along: float, steer: float, motor: RefCounted, dt: float) -> void:
	_foot(false)
	if not visible:
		return
	var speed := absf(along)
	idle = idle + dt if idle > 8.0 else minf(idle + dt, 7.0)
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.3:                                  # (a gamepad's right stick: the way it points)
		head.x = lerp_angle(head.x, -atan2(stick.x, -stick.y), 1.0 - exp(-dt * 9.0))
		idle = 1.0
	elif idle > 8.0 or (idle > 2.5 and along > 4.0):          # driving on, the eyes come back to the road
		head = Vector2(lerp_angle(head.x, 0.0, 1.0 - exp(-dt * 5.0)), lerpf(head.y, 0.0, 1.0 - exp(-dt * 5.0)))
	cabin.live(motor, speed, steer, along, dt)
	var b := car.basis * Basis(Vector3(0, 0, 1), lean.x) * Basis(Vector3(1, 0, 0), lean.y)
	look = look.orthonormalized().slerp(b.orthonormalized(), 1.0 - exp(-dt * 14.0))   # (the road's small bumps out)
	cabin.transform = Transform3D(look, car.origin)
	if style == 0:
		painted.cabin.set_shader_parameter("car_inv", Projection(cabin.transform.affine_inverse()))
	var turn := Basis(Vector3.UP, -PI / 2 + clampf(steer * 0.30, -0.14, 0.14) * maxf(0.0, cos(head.x)) + head.x)     # (looking a little into the bend)
	var back := 0.5 - 0.5 * cos(head.x)                       # (looking behind, one leans to the car's middle)
	cam.transform = Transform3D(look * turn * Basis(Vector3.RIGHT, -0.17 * (1.0 - back) + head.y), car.origin + look * (Cabin.EYE + Vector3(0.06, 0.02, 0.17) * back))
	var way := car.basis.x
	var nose := car.origin + way * 2.2
	for m in mats:
		m.set_shader_parameter("car", Vector4(nose.x, nose.y, nose.z, speed))
		m.set_shader_parameter("way", Vector3(way.x, 0, way.z).normalized())
