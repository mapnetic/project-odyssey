extends Control
## The view from the glider's seat, in a small window beside the big picture: what the glider sees, as it flies.
## The world in it is the scene's own: the ground's heights as a smooth surface, and laid on it the land as the
## engine paints it seen from straight above (the scene's land.jpg: what covers the ground in the engine's colours,
## lit by the sun in the picture, the cast shadows in it). So the seat's view and the big picture show one land.
## Over it: heading, speed, height, climb.

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")

const WIDE := 480.0                 # px: the window's width (at most 0.6 of the picture's), 16:10
const STEP := 2                     # the surface's corners: every STEP-th of the ground's heights (2 x 30 m: 60 m)
const FOV := 60.0                   # degrees, top to bottom
const NEAR := 5.0                   # m: nothing nearer is drawn (less when the eye is close over the ground)
const FAR := 90000.0
const HAZE := [5000.0, 70000.0]     # m: the land pales into the horizon's colour from here to there
const EYE := 2.0                    # m: the eye at least this much over the surface (it is coarser than the ground)
const STRIP_UP := 0.8               # m: the strip laid this much over the surface
const THERMALS_NEAR := 6000.0       # m: the thermals shown are those this near
const HOOP := 300.0                 # m: a thermal's hoops this far apart
const SKY_TOP := Color(0.27, 0.47, 0.80)
const HORIZON := Color(0.76, 0.83, 0.90)
const FAR_LAND := Color(0.44, 0.52, 0.36)
const EDGE := Color(0.33, 0.40, 0.29)
const STRIP := [Color(0.76, 0.83, 0.54), Color(0.70, 0.78, 0.49)]   # mown in bands: the roll reads by them
const THERMAL := Color(1.0, 0.9, 0.4)
const INK := Color(0.95, 0.97, 0.98)
const DOWN := Color(1.0, 0.62, 0.48)
const FRAME := Color(0.63, 0.78, 0.86, 0.45)

var scene: SceneData
var glider: Glider
var font: Font
var sub: SubViewport
var camera: Camera3D
var ready_to_show := false          # false: the scene has no land.jpg, there is nothing to lay on the ground
var thermals_3d: Array[Node3D] = [] # one per thermal, as the scene lists them
var _view: TextureRect
var _overlay: Control
var _h: PackedFloat32Array          # the surface's corners' heights (rows from the north)
var _nx := 0
var _ny := 0
var _step := 60.0


func setup(a_scene: SceneData, a_glider: Glider, a_font: Font) -> void:
	scene = a_scene
	glider = a_glider
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var land := _land_texture()
	if land == null:
		visible = false
		return
	ready_to_show = true
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.msaa_3d = Viewport.MSAA_4X
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = SKY_TOP
	sky_look.sky_horizon_color = HORIZON
	sky_look.sky_curve = 0.2
	sky_look.ground_horizon_color = HORIZON
	sky_look.ground_bottom_color = HORIZON
	var sky := Sky.new()
	sky.sky_material = sky_look
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_enabled = true                      # the far land pales into the horizon: distance reads
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HORIZON
	env.fog_depth_begin = HAZE[0]
	env.fog_depth_end = HAZE[1]
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = env
	sub.add_child(world)
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = NEAR
	camera.far = FAR
	sub.add_child(camera)

	var painted := StandardMaterial3D.new()     # the land's picture as it is: its light is painted in it
	painted.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	painted.albedo_texture = land
	painted.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	painted.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(_ground_mesh(), painted)
	var plain := StandardMaterial3D.new()       # one colour per corner, no light
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(_beyond_mesh(), plain)
	if not scene.strip.is_empty():
		_add_mesh(_strip_mesh(), plain)
	var lines: StandardMaterial3D = plain.duplicate()   # a thermal: a column of hoops, their colour kept however far
	lines.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lines.disable_fog = true
	for t in scene.thermals:
		thermals_3d.append(_add_mesh(_thermal_hoops(t), lines))

	_view = TextureRect.new()
	_view.texture = sub.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_hud)
	add_child(_overlay)


## Its place: the picture's lower right corner; drawn at the screen's own pixels.
func place(area: Rect2, ui: float) -> void:
	if not ready_to_show:
		return
	var w := minf(WIDE, area.size.x * 0.6)
	size = Vector2(w, w * 0.625)
	position = ((area.end - size - Vector2(12, 12)) * ui).round() / ui
	sub.size = Vector2i((size * ui).round())


func show_view(on: bool) -> void:
	if not ready_to_show:
		return
	visible = on
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## The eye brought to where the glider is and turned as it is turned.
func refresh(show_thermals: bool) -> void:
	if not visible or not ready_to_show:
		return
	var ax := glider.axes()
	var eye := Vector3(glider.x, glider.y, maxf(glider.z + 1.0, _surface_height(glider.x, glider.y) + EYE))
	camera.transform = Transform3D(Basis(_g(ax[1]), _g(ax[2]), _g(-ax[0])), _g(eye))
	camera.near = clampf((eye.z - _surface_height(eye.x, eye.y) - STRIP_UP) * 0.4, 0.3, NEAR)
	for k in thermals_3d.size():
		var t := scene.thermals[k]
		thermals_3d[k].visible = (show_thermals
				and Vector2(t.x - glider.x, t.y - glider.y).length_squared() < THERMALS_NEAR * THERMALS_NEAR)
	_overlay.queue_redraw()


# --- the world ---------------------------------------------------------------------------------------------------

func _g(v: Vector3) -> Vector3:         # the scene's east, north, up -> Godot's x, y (up), z (to the south)
	return Vector3(v.x, v.z, -v.y)


func _land_texture() -> ImageTexture:   # the land from above (read as a file: nothing for the editor to import)
	if scene.land.is_empty():
		return null
	var img := Image.load_from_file(ProjectSettings.globalize_path(scene.dir.path_join(scene.land.file)))
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	sub.add_child(m)
	return m


func _coloured(verts: PackedVector3Array, cols: PackedColorArray, kind := Mesh.PRIMITIVE_TRIANGLES) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(kind, arrays)
	return mesh


func _surface_height(x: float, y: float) -> float:   # the surface's height at a place (between its corners)
	var gj := clampf((x - scene.g_x0) / _step, 0.0, _nx - 1.001)
	var gi := clampf((scene.g_y1 - y) / _step, 0.0, _ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := i * _nx + j
	return ((_h[k] * (1.0 - fx) + _h[k + 1] * fx) * (1.0 - fy)
			+ (_h[k + _nx] * (1.0 - fx) + _h[k + _nx + 1] * fx) * fy)


func _ground_mesh() -> ArrayMesh:       # the ground as one surface, the land's picture laid on it from above
	@warning_ignore("integer_division")
	_nx = (scene.g_nx - 1) / STEP + 1
	@warning_ignore("integer_division")
	_ny = (scene.g_ny - 1) / STEP + 1
	_step = scene.g_cell * STEP
	_h.resize(_nx * _ny)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(_nx * _ny)
	uvs.resize(_nx * _ny)
	var land := scene.land
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var l_nx: float = land.nx
	var l_ny: float = land.ny
	for i in _ny:
		var y := scene.g_y1 - i * _step
		var v := ((l_y1 - y) / l_px + 0.5) / l_ny
		var row := i * STEP * scene.g_nx
		for j in _nx:
			var k := i * _nx + j
			var x := scene.g_x0 + j * _step
			var z := scene.ground.decode_u16((row + j * STEP) * 2) * scene.g_unit
			_h[k] = z
			verts[k] = Vector3(x, z, -y)
			uvs[k] = Vector2(((x - l_x0) / l_px + 0.5) / l_nx, v)
	var index := PackedInt32Array()
	index.resize((_nx - 1) * (_ny - 1) * 6)
	var n := 0
	for i in _ny - 1:
		for j in _nx - 1:
			var a := i * _nx + j        # north-west; b north-east, c south-west, d south-east
			var b := a + 1
			var c := a + _nx
			var d := c + 1
			if absf(_h[a] - _h[d]) <= absf(_h[b] - _h[c]):   # cut along the diagonal that climbs less: crests stay whole
				index[n] = a; index[n + 1] = c; index[n + 2] = d
				index[n + 3] = a; index[n + 4] = d; index[n + 5] = b
			else:
				index[n] = a; index[n + 1] = c; index[n + 2] = b
				index[n + 3] = b; index[n + 4] = c; index[n + 5] = d
			n += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _beyond_mesh() -> ArrayMesh:       # beyond the scene: flat land far off, and the scene's edge closed down to it
	var low := 1e9
	for z in _h:
		low = minf(low, z)
	var base := low - 30.0
	var x0 := scene.g_x0
	var y1 := scene.g_y1
	var rim: Array[Vector3] = []
	for j in _nx:
		rim.append(Vector3(x0 + j * _step, y1, _h[j]))
	for i in range(1, _ny):
		rim.append(Vector3(x0 + (_nx - 1) * _step, y1 - i * _step, _h[i * _nx + _nx - 1]))
	for j in range(_nx - 2, -1, -1):
		rim.append(Vector3(x0 + j * _step, y1 - (_ny - 1) * _step, _h[(_ny - 1) * _nx + j]))
	for i in range(_ny - 2, -1, -1):
		rim.append(Vector3(x0, y1 - i * _step, _h[i * _nx]))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for e in rim.size() - 1:
		var p := rim[e]
		var q := rim[e + 1]
		var pb := Vector3(p.x, p.y, base)
		var qb := Vector3(q.x, q.y, base)
		for v: Vector3 in [p, pb, q, q, pb, qb]:
			verts.append(_g(v))
			cols.append(EDGE)
	var far := 200000.0
	for v: Vector3 in [Vector3(-far, far, base), Vector3(-far, -far, base), Vector3(far, far, base),
			Vector3(far, far, base), Vector3(-far, -far, base), Vector3(far, -far, base)]:
		verts.append(_g(v))
		cols.append(FAR_LAND)
	return _coloured(verts, cols)


func _strip_mesh() -> ArrayMesh:        # the airstrip laid on the surface, piece by piece along its length
	var s := scene.strip
	var h := deg_to_rad(s.heading)
	var length: float = s.length
	var along := Vector2(sin(h), cos(h))
	var across: Vector2 = Vector2(along.y, -along.x) * (float(s.width) / 2.0)
	var pieces := maxi(1, int(length / 40.0))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var was: Array[Vector3] = []
	for e in pieces + 1:
		var m: Vector2 = Vector2(s.x, s.y) + along * (length * (float(e) / pieces - 0.5))
		var now: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = m + across * side
			now.append(Vector3(p.x, p.y, _surface_height(p.x, p.y) + STRIP_UP))
		if not was.is_empty():
			for v: Vector3 in [was[0], was[1], now[0], now[0], was[1], now[1]]:
				verts.append(_g(v))
				cols.append(STRIP[e % 2])
		was = now
	return _coloured(verts, cols)


func _thermal_hoops(t: Dictionary) -> ArrayMesh:    # a thermal as a column of hoops, in lines
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var line := Color(THERMAL, 0.85)
	var z: float = t.z + 100.0
	while z < t.top + 1.0:
		for e in 28:
			for q: int in [e, e + 1]:
				var a := TAU * q / 28.0
				verts.append(_g(Vector3(t.x + cos(a) * t.r, t.y + sin(a) * t.r, z)))
				cols.append(line)
		z += HOOP
	return _coloured(verts, cols, Mesh.PRIMITIVE_LINES)


# --- heading, speed, height, climb, over the view --------------------------------------------------------------

func _write(at: Vector2, text: String, px := 12, align := HORIZONTAL_ALIGNMENT_CENTER, col := INK) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	_overlay.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.6))
	_overlay.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _line(a: Vector2, b: Vector2, col := INK) -> void:
	_overlay.draw_line(a, b, Color(0, 0, 0, 0.5), 3.5, true)
	_overlay.draw_line(a, b, col, 1.5, true)


func _draw_hud() -> void:
	var w := size.x
	var h := size.y
	var g := glider
	# the heading: a tape across the top, 60 degrees of it, the glider's own in the middle
	var hdg := fposmod(rad_to_deg(g.hdg), 360.0)
	var per_deg := w * 0.7 / 60.0
	var first := int(floorf((hdg - 30.0) / 5.0)) * 5
	for d in range(first, first + 70, 5):
		var x := w / 2.0 + (d - hdg) * per_deg
		if x < w * 0.15 or x > w * 0.85:
			continue
		var whole := posmod(d, 360)
		var long := whole % 30 == 0
		_line(Vector2(x, 20), Vector2(x, 27 if long else 23))
		if long:
			var names := {0: "N", 90: "E", 180: "S", 270: "W"}
			_write(Vector2(x, 15), names.get(whole, "%03d" % whole), 11)
	_line(Vector2(w / 2.0 - 5, 35), Vector2(w / 2.0, 29))
	_line(Vector2(w / 2.0 + 5, 35), Vector2(w / 2.0, 29))
	# the nose: where the glider points
	var c := Vector2(w / 2.0, h / 2.0)
	_line(c + Vector2(-26, 0), c + Vector2(-9, 0))
	_line(c + Vector2(9, 0), c + Vector2(26, 0))
	_line(c + Vector2(-9, 0), c + Vector2(0, 7))
	_line(c + Vector2(9, 0), c + Vector2(0, 7))
	# speed on the left; height and climb on the right
	_write(Vector2(12, h / 2.0 + 5), "%d" % roundi(g.v * Glider.KMH), 16, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(12, h / 2.0 + 19), "km/h", 10, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(w - 12, h / 2.0 + 5), "%d" % roundi(g.z), 16, HORIZONTAL_ALIGNMENT_RIGHT)
	_write(Vector2(w - 12, h / 2.0 + 19), "m", 10, HORIZONTAL_ALIGNMENT_RIGHT)
	if g.state == Glider.AIR:
		var up := g.vz >= 0.0
		_write(Vector2(w - 12, h / 2.0 + 37), "%s%.1f" % ["+" if up else "−", absf(g.vz)], 12, HORIZONTAL_ALIGNMENT_RIGHT,
				INK if up else DOWN)
	elif g.state == Glider.CRASHED:
		_write(Vector2(w / 2.0, h * 0.72), "CRASHED", 15, HORIZONTAL_ALIGNMENT_CENTER, DOWN)
	# the window's frame
	_overlay.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.06), false, 4.0)
	_overlay.draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), FRAME, false, 1.0)
