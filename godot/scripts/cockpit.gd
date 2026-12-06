extends Control
## The view from the glider's seat, in a small window beside the big picture: what the glider sees, as it flies.
## Drawn the plain way the flight games of the late 1980s drew their worlds: the ground as flat-coloured facets,
## few pixels shown large, no textures. The facets are the scene's own ground (every FACET-th height), each coloured
## by what covers the ground there (wood, meadow, rock, fields, houses, water) and shaded by the sun in the picture.
## Over it a head-up display: heading, speed, height, climb.

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")

const PX_W := 240                   # the view is drawn this many pixels wide and high, then shown larger
const PX_H := 150
const FACET := 4                    # a facet's side, in the ground's cells (4 x 30 m: 120 m)
const FOV := 60.0                   # degrees, top to bottom
const NEAR := 5.0                   # m: nothing nearer is drawn (less when the eye is close over the ground)
const FAR := 90000.0
const HAZE := [6000.0, 70000.0]     # m: the land pales into the horizon's colour from here to there
const HORIZON := Color(0.72, 0.80, 0.90)
const THERMALS_NEAR := 6000.0       # m: the thermals shown are those this near
const HOOP := 300.0                 # m: a thermal is a column of hoops this far apart
const EYE := 2.4                    # m: the eye at least this much over the facets (they are coarser than the ground)
const STRIP_UP := 1.0               # m: the strip laid this much over the facets
const SKY := Color(0.36, 0.58, 0.88)
const FAR_LAND := Color(0.27, 0.36, 0.24)
const EDGE := Color(0.20, 0.27, 0.19)
const STRIP := Color(0.83, 0.86, 0.56)
const THERMAL := Color(1.0, 0.9, 0.35)
const HUD := Color(0.45, 1.0, 0.55)
const FRAME := Color(0.63, 0.78, 0.86, 0.45)
const SHADES := [0.52, 0.68, 0.84, 1.0]   # a facet's shade by the sun on it: four steps, no more
const COVER := {                    # what covers the ground -> its colour in full sun
	"none": Color(0.60, 0.62, 0.45), "water": Color(0.20, 0.36, 0.78), "wetland": Color(0.30, 0.56, 0.52),
	"sessile oak": Color(0.36, 0.56, 0.20), "beech": Color(0.22, 0.52, 0.20), "alder, willow": Color(0.30, 0.60, 0.30),
	"fir": Color(0.10, 0.38, 0.24), "spruce": Color(0.07, 0.30, 0.22), "dwarf pine": Color(0.27, 0.42, 0.18),
	"shrubs": Color(0.50, 0.54, 0.24), "meadow": Color(0.50, 0.74, 0.30), "alpine meadow": Color(0.70, 0.72, 0.40),
	"rock wall": Color(0.86, 0.85, 0.82), "scree": Color(0.66, 0.63, 0.58), "farmland": Color(0.82, 0.72, 0.36),
	"orchard, vineyard": Color(0.52, 0.64, 0.26), "settlement": Color(0.74, 0.36, 0.28),
}
const FIELDS := Color(0.70, 0.76, 0.34)   # farmland's other colour: the fields as a patchwork

var scene: SceneData
var glider: Glider
var font: Font
var sub: SubViewport
var camera: Camera3D
var thermals_3d: Array[MeshInstance3D] = []   # one per thermal, as the scene lists them
var _view: TextureRect
var _overlay: Control
var _h: PackedFloat32Array          # the facets' corners' heights (rows from the north)
var _nx := 0
var _ny := 0
var _step := 120.0


func setup(a_scene: SceneData, a_glider: Glider, a_font: Font) -> void:
	scene = a_scene
	glider = a_glider
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.size = Vector2i(PX_W, PX_H)
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.fog_enabled = true                      # the far land pales: distance reads, and the far facets do not flicker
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

	var flat := StandardMaterial3D.new()        # every facet in its own one colour: no light, no texture
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.vertex_color_use_as_albedo = true
	flat.vertex_color_is_srgb = true
	flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh(_ground_mesh(), flat)
	if not scene.strip.is_empty():
		_add_mesh(_strip_mesh(), flat)
	var lines := flat.duplicate()               # the thermals' hoops keep their colour however far
	lines.disable_fog = true
	for t in scene.thermals:
		thermals_3d.append(_add_mesh(_thermal_mesh(t), lines))

	_view = TextureRect.new()
	_view.texture = sub.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST     # its pixels shown as they are: large squares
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


## Its place: the picture's lower right corner; its size a whole number of screen pixels per pixel of the view.
func place(area: Rect2, ui: float) -> void:
	var k := maxf(1.0, floorf(2.0 * ui + 0.25))
	while k > 1.0 and PX_W * k / ui > area.size.x * 0.6:
		k -= 1.0
	size = Vector2(PX_W, PX_H) * k / ui
	position = ((area.end - size - Vector2(12, 12)) * ui).round() / ui


func show_view(on: bool) -> void:
	visible = on
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## The eye brought to where the glider is and turned as it is turned.
func refresh(show_thermals: bool) -> void:
	if not visible:
		return
	var ax := glider.axes()
	var eye := Vector3(glider.x, glider.y, maxf(glider.z + 1.0, _facet_height(glider.x, glider.y) + EYE))
	camera.transform = Transform3D(Basis(_g(ax[1]), _g(ax[2]), _g(-ax[0])), _g(eye))
	camera.near = clampf((eye.z - _facet_height(eye.x, eye.y) - STRIP_UP) * 0.4, 0.3, NEAR)
	for k in thermals_3d.size():
		var t := scene.thermals[k]
		thermals_3d[k].visible = (show_thermals
				and Vector2(t.x - glider.x, t.y - glider.y).length_squared() < THERMALS_NEAR * THERMALS_NEAR)
	_overlay.queue_redraw()


# --- the world as facets -------------------------------------------------------------------------------------------

func _g(v: Vector3) -> Vector3:         # the scene's east, north, up -> Godot's x, y (up), z (to the south)
	return Vector3(v.x, v.z, -v.y)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	sub.add_child(m)
	return m


func _surface(verts: PackedVector3Array, cols: PackedColorArray, kind := Mesh.PRIMITIVE_TRIANGLES) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(kind, arrays)
	return mesh


func _facet_height(x: float, y: float) -> float:   # the facets' height at a place (between their corners)
	var gj := clampf((x - scene.g_x0) / _step, 0.0, _nx - 1.001)
	var gi := clampf((scene.g_y1 - y) / _step, 0.0, _ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := i * _nx + j
	return ((_h[k] * (1.0 - fx) + _h[k + 1] * fx) * (1.0 - fy)
			+ (_h[k + _nx] * (1.0 - fx) + _h[k + _nx + 1] * fx) * fy)


func _ground_mesh() -> ArrayMesh:
	_nx = (scene.g_nx - 1) / FACET + 1
	_ny = (scene.g_ny - 1) / FACET + 1
	_step = scene.g_cell * FACET
	_h.resize(_nx * _ny)
	var low := 1e9
	for i in _ny:
		for j in _nx:
			var z := scene.ground.decode_u16((i * FACET * scene.g_nx + j * FACET) * 2) * scene.g_unit
			_h[i * _nx + j] = z
			low = minf(low, z)
	var colours := {}
	for n: String in COVER:
		var c: Color = COVER[n]
		colours[n] = SHADES.map(func(s: float) -> Color: return Color(c.r * s, c.g * s, c.b * s))
	colours["fields"] = SHADES.map(func(s: float) -> Color: return Color(FIELDS.r * s, FIELDS.g * s, FIELDS.b * s))
	var cells := (_nx - 1) * (_ny - 1)
	var edge := 2 * (_nx - 1) + 2 * (_ny - 1)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(cells * 6 + edge * 6 + 6)
	cols.resize(verts.size())
	var sun := scene.sun
	var n := 0
	var x0 := scene.g_x0
	var y1 := scene.g_y1
	for i in _ny - 1:
		for j in _nx - 1:
			var k := i * _nx + j
			var a := Vector3(x0 + j * _step, y1 - i * _step, _h[k])                    # north-west
			var b := Vector3(a.x + _step, a.y, _h[k + 1])                              # north-east
			var c := Vector3(a.x, a.y - _step, _h[k + _nx])                            # south-west
			var d := Vector3(a.x + _step, a.y - _step, _h[k + _nx + 1])                # south-east
			var tris: Array = [a, c, b, b, c, d] if (i + j) % 2 == 0 else [a, c, d, a, d, b]
			for t in 2:
				var p0: Vector3 = tris[t * 3]
				var p1: Vector3 = tris[t * 3 + 1]
				var p2: Vector3 = tris[t * 3 + 2]
				var normal := (p1 - p0).cross(p2 - p0).normalized()
				if normal.z < 0.0:
					normal = -normal
				var mid := (p0 + p1 + p2) / 3.0
				var what := _cover(mid, normal)
				if what == "farmland" and (int(mid.x / 360.0) + int(mid.y / 360.0)) % 2 == 0:
					what = "fields"
				var shade := clampi(int(maxf(0.0, normal.dot(sun)) / 0.85 * 4.0), 0, 3)
				var col: Color = colours[what][shade]
				verts[n] = _g(p0); verts[n + 1] = _g(p1); verts[n + 2] = _g(p2)
				cols[n] = col; cols[n + 1] = col; cols[n + 2] = col
				n += 3
	# beyond the scene: flat land far off, and the scene's edge closed down to it
	var base := low - 30.0
	var rim: Array[Vector3] = []
	for j in _nx:
		rim.append(Vector3(x0 + j * _step, y1, _h[j]))
	for i in range(1, _ny):
		rim.append(Vector3(x0 + (_nx - 1) * _step, y1 - i * _step, _h[i * _nx + _nx - 1]))
	for j in range(_nx - 2, -1, -1):
		rim.append(Vector3(x0 + j * _step, y1 - (_ny - 1) * _step, _h[(_ny - 1) * _nx + j]))
	for i in range(_ny - 2, -1, -1):
		rim.append(Vector3(x0, y1 - i * _step, _h[i * _nx]))
	for e in rim.size() - 1:
		var p := rim[e]
		var q := rim[e + 1]
		var pb := Vector3(p.x, p.y, base)
		var qb := Vector3(q.x, q.y, base)
		for v: Vector3 in [p, pb, q, q, pb, qb]:
			verts[n] = _g(v)
			cols[n] = EDGE
			n += 1
	var far := 200000.0
	for v: Vector3 in [Vector3(-far, far, base), Vector3(-far, -far, base), Vector3(far, far, base),
			Vector3(far, far, base), Vector3(-far, -far, base), Vector3(far, -far, base)]:
		verts[n] = _g(v)
		cols[n] = FAR_LAND
		n += 1
	verts.resize(n)
	cols.resize(n)
	return _surface(verts, cols)


func _cover(at: Vector3, normal: Vector3) -> String:   # what covers a facet; without the scene's word, by its lie
	var what := scene.cover_at(at.x, at.y)
	if COVER.has(what) and what != "none":
		return what
	var slope := rad_to_deg(acos(clampf(normal.z, -1.0, 1.0)))
	if slope > 40.0:
		return "rock wall"
	if at.z > 1800.0:
		return "alpine meadow"
	return "beech" if slope > 10.0 else "meadow"


func _strip_mesh() -> ArrayMesh:        # the airstrip laid on the facets, piece by piece along its length
	var s := scene.strip
	var h := deg_to_rad(s.heading)
	var length: float = s.length
	var along := Vector2(sin(h), cos(h))
	var across: Vector2 = Vector2(along.y, -along.x) * (float(s.width) / 2.0)
	var pieces := maxi(1, int(length / 100.0))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var was: Array[Vector3] = []
	for e in pieces + 1:
		var m: Vector2 = Vector2(s.x, s.y) + along * (length * (float(e) / pieces - 0.5))
		var now: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = m + across * side
			now.append(Vector3(p.x, p.y, _facet_height(p.x, p.y) + STRIP_UP))
		if not was.is_empty():
			for v: Vector3 in [was[0], was[1], now[0], now[0], was[1], now[1]]:
				verts.append(_g(v))
				cols.append(STRIP)
		was = now
	return _surface(verts, cols)


func _thermal_mesh(t: Dictionary) -> ArrayMesh:   # a thermal as a column of hoops, in lines
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var z: float = t.z + 100.0
	while z < t.top + 1.0:
		for e in 14:
			for q: int in [e, e + 1]:
				var a := TAU * q / 14.0
				verts.append(_g(Vector3(t.x + cos(a) * t.r, t.y + sin(a) * t.r, z)))
				cols.append(THERMAL)
		z += HOOP
	return _surface(verts, cols, Mesh.PRIMITIVE_LINES)


# --- the head-up display -------------------------------------------------------------------------------------------

func _write(at: Vector2, text: String, px := 12, align := HORIZONTAL_ALIGNMENT_CENTER, col := HUD) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	_overlay.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 3, Color(0, 0, 0, 0.7))
	_overlay.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _line(a: Vector2, b: Vector2, col := HUD) -> void:
	_overlay.draw_line(a, b, Color(0, 0, 0, 0.6), 3.0)
	_overlay.draw_line(a, b, col, 1.5)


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
		_line(Vector2(x, 20), Vector2(x, 26 if long else 23))
		if long:
			var names := {0: "N", 90: "E", 180: "S", 270: "W"}
			_write(Vector2(x, 15), names.get(whole, "%03d" % whole), 11)
	_line(Vector2(w / 2.0 - 5, 34), Vector2(w / 2.0, 28))
	_line(Vector2(w / 2.0 + 5, 34), Vector2(w / 2.0, 28))
	# the nose: where the glider points
	var c := Vector2(w / 2.0, h / 2.0)
	_line(c + Vector2(-26, 0), c + Vector2(-9, 0))
	_line(c + Vector2(9, 0), c + Vector2(26, 0))
	_line(c + Vector2(-9, 0), c + Vector2(0, 7))
	_line(c + Vector2(9, 0), c + Vector2(0, 7))
	# speed on the left; height and climb on the right
	_write(Vector2(12, h / 2.0 + 5), "%d" % roundi(g.v * Glider.KMH), 15, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(12, h / 2.0 + 19), "km/h", 10, HORIZONTAL_ALIGNMENT_LEFT)
	_write(Vector2(w - 12, h / 2.0 + 5), "%d" % roundi(g.z), 15, HORIZONTAL_ALIGNMENT_RIGHT)
	_write(Vector2(w - 12, h / 2.0 + 19), "m", 10, HORIZONTAL_ALIGNMENT_RIGHT)
	if g.state == Glider.AIR:
		var up := g.vz >= 0.0
		_write(Vector2(w - 12, h / 2.0 + 37), "%s%.1f" % ["+" if up else "−", absf(g.vz)], 12, HORIZONTAL_ALIGNMENT_RIGHT,
				HUD if up else Color(1.0, 0.6, 0.45))
	elif g.state == Glider.CRASHED:
		_write(Vector2(w / 2.0, h * 0.72), "CRASHED", 15, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.6, 0.45))
	# the window's frame
	_overlay.draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.06), false, 4.0)
	_overlay.draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), FRAME, false, 1.0)
