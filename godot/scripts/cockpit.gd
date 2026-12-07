extends Control
## The view from the glider's seat, in a small window beside the big picture: what the glider sees, as it flies.
## The world in it is the scene's own: the ground's heights as a smooth surface, and laid on it the land as the
## engine paints it seen from straight above (the scene's land, in one piece or several: what covers the ground in
## the engine's colours, lit by the sun in the picture, the cast shadows in it). So the seat's view and the big
## picture show one land.
## Over it: heading, speed, height, climb.
## The window is handled as a desktop's windows are: dragged by its title bar (or anywhere in it), resized by its
## edges and corners, filled over the picture and back by a double click on the title or its square button,
## closed by its cross. Where it was left is remembered for the next start.
## It keeps the game fluid on a weak graphics card (a laptop's own): when its frames come too slowly, it is drawn
## a step plainer (its edges smoothed less, then at fewer pixels, stretched over the window), and finer again when
## there is room.

signal closed                       # its cross was clicked

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")

const WIDE := 480.0                 # px: the window's width at first (at most 0.6 of the picture's), 16:10
const TITLE := 22.0                 # px: its title bar
const GRIP := 7.0                   # px: this near an edge, a drag resizes
const SMALLEST := Vector2(220.0, 160.0)
const MEMORY := "user://cockpit_window.cfg"
const MOVE := 1                     # what a drag does: moves it, or pulls these edges
const LEFT := 2
const RIGHT := 4
const TOP := 8
const BOTTOM := 16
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
const BAR := Color(0.055, 0.078, 0.094)
const DIM := Color(0.62, 0.69, 0.72)
const QUALITY := [                  # the view's steps, finest first: its edges smoothed (MSAA), the share of the
	[Viewport.MSAA_4X, 1.0],        # window's pixels it is drawn at (stretched over the rest)
	[Viewport.MSAA_2X, 1.0],
	[Viewport.MSAA_DISABLED, 1.0],
	[Viewport.MSAA_DISABLED, 0.8],
	[Viewport.MSAA_DISABLED, 0.65],
	[Viewport.MSAA_DISABLED, 0.5],
]
const SLOW := 1.0 / 45.0            # s a frame: slower than this over a second, a step plainer
const FAST := 1.0 / 56.0            # s a frame: faster than this for RISE seconds, a step finer again
const RISE := 5.0

var scene: SceneData
var glider: Glider
var font: Font
var sub: SubViewport
var camera: Camera3D
var ready_to_show := false          # false: the scene has no land's picture, there is nothing to lay on the ground
var thermals_3d: Array[Node3D] = [] # one per thermal, as the scene lists them
var remember := true                # its place kept between starts (off for trials)
var adaptive := true                # its steps follow the frame rate (off for trials: their frames are not timed)
var quality := 0                    # the step of QUALITY it is drawn at
var full := false                   # filling the picture
var _view: TextureRect
var _overlay: Control
var _frame: Control
var _area := Rect2()                # the picture's part of the window: it stays inside
var _ui := 1.0
var _placed := false                # put somewhere by hand (or remembered): it stays there
var _before := Rect2()              # where it was before it filled the picture
var _grab := 0
var _grab_from := Vector2.ZERO
var _grab_rect := Rect2()
var _h: PackedFloat32Array          # the surface's corners' heights (rows from the north)
var _nx := 0
var _ny := 0
var _step := 60.0
var _slow_at: Array[float] = []     # per step: the window's pixels it was too slow at (not taken again at so many)
var _timed := 0.0                   # the frames of the second being timed
var _frames := 0
var _fast_for := 0.0                # s: how long its frames have come fast


func setup(a_scene: SceneData, a_glider: Glider, a_font: Font) -> void:
	scene = a_scene
	glider = a_glider
	font = a_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	var land := _land_textures()
	if land.is_empty():
		visible = false
		return
	ready_to_show = true
	sub = SubViewport.new()
	sub.own_world_3d = true
	sub.msaa_3d = QUALITY[0][0]
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	_slow_at.resize(QUALITY.size())
	_slow_at.fill(INF)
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
	painted.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	painted.texture_repeat = false
	painted.cull_mode = BaseMaterial3D.CULL_DISABLED
	_read_heights()
	_add_ground(land, painted)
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
	_view.offset_top = TITLE
	add_child(_view)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.offset_top = TITLE
	_overlay.draw.connect(_draw_hud)
	add_child(_overlay)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_recall()


## Kept inside the picture's part of the window (area); until it is put somewhere by hand, in its lower right corner.
func place(area: Rect2, ui: float) -> void:
	if not ready_to_show:
		return
	_area = area
	_ui = ui
	if full:
		_set_rect(area)
	elif _placed:
		_set_rect(Rect2(position, size))
	else:
		var w := minf(WIDE, area.size.x * 0.6)
		var s := Vector2(w, w * 0.625 + TITLE)
		_set_rect(Rect2(area.end - s - Vector2(12, 12), s))


func _set_rect(r: Rect2) -> void:       # inside the picture, on whole screen pixels; the view drawn at that size
	var s := r.size.clamp(SMALLEST.min(_area.size), _area.size)
	var p := r.position.clamp(_area.position, _area.end - s)
	position = (p * _ui).round() / _ui
	size = (s * _ui).round() / _ui
	while quality < QUALITY.size() - 1 and _pixels() >= _slow_at[quality]:   # (a step too slow at this size)
		quality += 1
	_draw_at_quality()
	_frame.queue_redraw()


func _pixels() -> float:                # the view's pixels on the screen
	return size.x * maxf(size.y - TITLE, 0.0) * _ui * _ui


func _draw_at_quality() -> void:
	sub.msaa_3d = QUALITY[quality][0]
	sub.size = Vector2i(((size - Vector2(0, TITLE)) * _ui * QUALITY[quality][1]).round()).max(Vector2i(2, 2))
	_timed = 0.0                        # (a change makes a slow frame or two: the timing starts again)
	_frames = 0
	_fast_for = 0.0


func _process(delta: float) -> void:
	if not adaptive or not visible or not ready_to_show:
		return
	_timed += delta
	_frames += 1
	if _timed >= 1.0:
		judge(_timed / _frames, _timed)


## The frame rate of the last while (a frame's seconds, over so many seconds): too slow, a step plainer; fast for
## RISE seconds, a step finer, unless that step was too slow at a window this large.
func judge(frame_s: float, over: float) -> void:
	_timed = 0.0
	_frames = 0
	if frame_s > SLOW and quality < QUALITY.size() - 1:
		_slow_at[quality] = minf(_slow_at[quality], _pixels())
		quality += 1
		_draw_at_quality()
	elif frame_s < FAST and quality > 0:
		_fast_for += over
		if _fast_for >= RISE and _pixels() < 0.8 * _slow_at[quality - 1]:
			quality -= 1
			_draw_at_quality()
	else:
		_fast_for = 0.0


## Filling the picture, or back where it was.
func set_full(on: bool) -> void:
	if on == full or not ready_to_show:
		return
	full = on
	if on:
		_before = Rect2(position, size)
		_set_rect(_area)
	else:
		_placed = true
		_set_rect(_before)
	_remember()


func _recall() -> void:                 # where it was left at the last start
	var cfg := ConfigFile.new()
	if not remember or cfg.load(MEMORY) != OK:
		return
	var r: Variant = cfg.get_value("window", "rect", null)
	if r is Rect2 and r.size.x > 1.0:
		position = r.position
		size = r.size
		_before = r
		_placed = true
		full = bool(cfg.get_value("window", "full", false))


func _remember() -> void:
	if not remember:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("window", "rect", _before if full else Rect2(position, size))
	cfg.set_value("window", "full", full)
	cfg.save(MEMORY)


# --- the window in the hand: moved, resized, filled, closed --------------------------------------------------------

func _edges_at(p: Vector2) -> int:      # the edges a press here would pull
	if full:
		return 0
	var e := 0
	if p.x < GRIP:
		e |= LEFT
	elif p.x > size.x - GRIP:
		e |= RIGHT
	if p.y < GRIP * 0.6:
		e |= TOP
	elif p.y > size.y - GRIP:
		e |= BOTTOM
	return e


func _button_at(p: Vector2) -> String:  # the title bar's buttons: "close", "full" or ""
	if p.y > TITLE or p.y < GRIP * 0.6:
		return ""
	if p.x > size.x - 26.0 and p.x < size.x - GRIP:
		return "close"
	if p.x > size.x - 50.0 and p.x <= size.x - 26.0:
		return "full"
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index != MOUSE_BUTTON_LEFT:
			accept_event()              # (the wheel over it does nothing: it is not the map)
			return
		if not e.pressed:
			if _grab != 0:
				_grab = 0
				_remember()
		elif _button_at(e.position) == "close":
			closed.emit()
		elif _button_at(e.position) == "full" or (e.double_click and e.position.y <= TITLE):
			set_full(not full)
		elif not full:
			var edges := _edges_at(e.position)
			_grab = edges if edges != 0 else MOVE
			_grab_from = e.global_position
			_grab_rect = Rect2(position, size)
		accept_event()
	elif e is InputEventMouseMotion:
		if _grab == 0:
			var edges := _edges_at(e.position)
			var shape := Control.CURSOR_ARROW
			if edges in [LEFT | TOP, RIGHT | BOTTOM]:
				shape = Control.CURSOR_FDIAGSIZE
			elif edges in [RIGHT | TOP, LEFT | BOTTOM]:
				shape = Control.CURSOR_BDIAGSIZE
			elif edges & (LEFT | RIGHT):
				shape = Control.CURSOR_HSIZE
			elif edges & (TOP | BOTTOM):
				shape = Control.CURSOR_VSIZE
			elif _button_at(e.position) != "":
				shape = Control.CURSOR_POINTING_HAND
			mouse_default_cursor_shape = shape
			return
		var d: Vector2 = e.global_position - _grab_from
		var r := _grab_rect
		if _grab == MOVE:
			r.position += d
		else:                           # an edge follows the pointer; the opposite one stays
			var smallest := SMALLEST.min(_area.size)
			if _grab & LEFT:
				var x := clampf(r.position.x + d.x, _area.position.x, r.end.x - smallest.x)
				r = Rect2(x, r.position.y, r.end.x - x, r.size.y)
			elif _grab & RIGHT:
				r.size.x = clampf(r.size.x + d.x, smallest.x, _area.end.x - r.position.x)
			if _grab & TOP:
				var y := clampf(r.position.y + d.y, _area.position.y, r.end.y - smallest.y)
				r = Rect2(r.position.x, y, r.size.x, r.end.y - y)
			elif _grab & BOTTOM:
				r.size.y = clampf(r.size.y + d.y, smallest.y, _area.end.y - r.position.y)
		_placed = true
		_set_rect(r)
		accept_event()


func _draw_frame() -> void:             # the title bar with its two buttons, the line round the window
	var w := size.x
	_frame.draw_rect(Rect2(0, 0, w, TITLE), BAR)
	_frame.draw_string(font, Vector2(9, 15.5), "Cockpit view", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
	var c := Vector2(w - 16.0, TITLE / 2.0)                 # the cross: close
	_frame.draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), DIM, 1.5, true)
	_frame.draw_line(c + Vector2(-4, 4), c + Vector2(4, -4), DIM, 1.5, true)
	var m := Vector2(w - 39.0, TITLE / 2.0)                 # the square: fill the picture, or back
	if full:
		_frame.draw_rect(Rect2(m + Vector2(-4.5, -2.5), Vector2(7, 7)), DIM, false, 1.5)
		_frame.draw_line(m + Vector2(-2, -4.5), m + Vector2(4.5, -4.5), DIM, 1.5)
		_frame.draw_line(m + Vector2(4.5, -4.5), m + Vector2(4.5, 2), DIM, 1.5)
	else:
		_frame.draw_rect(Rect2(m + Vector2(-4.5, -4.5), Vector2(9, 9)), DIM, false, 1.5)
	_frame.draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), FRAME, false, 1.0)


func show_view(on: bool) -> void:
	if not ready_to_show:
		return
	visible = on
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_timed = 0.0
	_frames = 0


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


func _land_textures() -> Array:         # the land's pieces, as the scene lists them (read as files: nothing for the
	var out := []                       # editor to import); none when one of them is missing
	if scene.land.is_empty() or not scene.land.has("pieces"):
		return out
	for row: Array in scene.land.pieces:
		var textures := []
		for piece: Dictionary in row:
			var img := Image.load_from_file(ProjectSettings.globalize_path(scene.dir.path_join(piece.file)))
			if img == null or img.is_empty():
				return []
			img.generate_mipmaps()
			textures.append(ImageTexture.create_from_image(img))
		out.append(textures)
	return out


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


func _read_heights() -> void:           # the surface's corners: every STEP-th of the ground's heights
	@warning_ignore("integer_division")
	_nx = (scene.g_nx - 1) / STEP + 1
	@warning_ignore("integer_division")
	_ny = (scene.g_ny - 1) / STEP + 1
	_step = scene.g_cell * STEP
	_h.resize(_nx * _ny)
	for i in _ny:
		var row := i * STEP * scene.g_nx
		for j in _nx:
			_h[i * _nx + j] = scene.ground.decode_u16((row + j * STEP) * 2) * scene.g_unit


## The surface's squares shared out among the land's pieces along one side: the squares before cuts[c + 1] and from
## cuts[c] on are piece c's (a square is the piece's in whose part of the land its middle lies; at: the land's
## pixels where the parts meet; first: the first square's middle, in the land's pixels; per: a square in pixels).
func _cuts(at: Array, first: float, per: float, squares: int) -> PackedInt32Array:
	var cuts := PackedInt32Array()
	cuts.append(0)
	for c in range(1, at.size() - 1):
		cuts.append(clampi(ceili((float(at[c]) - first) / per), 0, squares))
	cuts.append(squares)
	return cuts


## The ground as a smooth surface, the land's picture laid on it from above: one mesh for each piece of the picture
## (a piece is one texture; each lies a little over its neighbours, so a square reads all of itself from one).
func _add_ground(textures: Array, painted: StandardMaterial3D) -> void:
	var land := scene.land
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var per := _step / l_px
	var cols := _cuts(land.cols_at, (scene.g_x0 + 0.5 * _step - l_x0) / l_px + 0.5, per, _nx - 1)
	var rows := _cuts(land.rows_at, (l_y1 - scene.g_y1 + 0.5 * _step) / l_px + 0.5, per, _ny - 1)
	for r in textures.size():
		for c in textures[r].size():
			if rows[r + 1] <= rows[r] or cols[c + 1] <= cols[c]:
				continue
			var material: StandardMaterial3D = painted.duplicate()
			material.albedo_texture = textures[r][c]
			_add_mesh(_ground_piece(rows[r], rows[r + 1], cols[c], cols[c + 1], land.pieces[r][c]), material)


## The surface's squares from row ia to ib and column ja to jb (the last ones not in it), under one piece of the land.
func _ground_piece(ia: int, ib: int, ja: int, jb: int, piece: Dictionary) -> ArrayMesh:
	var land := scene.land
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var p_i: float = piece.i
	var p_j: float = piece.j
	var p_nx: float = piece.nx
	var p_ny: float = piece.ny
	var w := jb - ja + 1
	var h := ib - ia + 1
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	verts.resize(w * h)
	uvs.resize(w * h)
	for i in h:
		var y := scene.g_y1 - (ia + i) * _step
		var v := ((l_y1 - y) / l_px - p_j + 0.5) / p_ny
		var row := (ia + i) * _nx + ja
		for j in w:
			var x := scene.g_x0 + (ja + j) * _step
			verts[i * w + j] = Vector3(x, _h[row + j], -y)
			uvs[i * w + j] = Vector2(((x - l_x0) / l_px - p_i + 0.5) / p_nx, v)
	var index := PackedInt32Array()
	index.resize((w - 1) * (h - 1) * 6)
	var n := 0
	for i in h - 1:
		for j in w - 1:
			var a := i * w + j          # north-west; b north-east, c south-west, d south-east
			var b := a + 1
			var c := a + w
			var d := c + 1
			var k := (ia + i) * _nx + ja + j
			if absf(_h[k] - _h[k + _nx + 1]) <= absf(_h[k + 1] - _h[k + _nx]):   # cut along the diagonal that climbs
				index[n] = a; index[n + 1] = c; index[n + 2] = d                  # less: crests stay whole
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
	var far_land := FAR_LAND            # in the land's own colour on the whole, when the scene says it
	var edge := EDGE
	if scene.land.has("colour"):
		var c: Array = scene.land.colour
		far_land = Color(c[0], c[1], c[2])
		edge = far_land.darkened(0.25)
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
			cols.append(edge)
	var far := 200000.0
	for v: Vector3 in [Vector3(-far, far, base), Vector3(-far, -far, base), Vector3(far, far, base),
			Vector3(far, far, base), Vector3(-far, -far, base), Vector3(far, -far, base)]:
		verts.append(_g(v))
		cols.append(far_land)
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
	var w := _overlay.size.x
	var h := _overlay.size.y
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
