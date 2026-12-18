extends Control
## The flight's view: the land as a whole, the way real-time strategy games show theirs, seen obliquely from the
## south by a parallel camera (tools/map_render.py: every pixel as wide on the ground, the same detail all over),
## and the glider flying over it, where it truly is. The glider drawn as itself (larger than life when the view is
## far: it must read), lit by the sun; its shadow laid on the ground where the sun's ray from it lands; a dashed line
## straight down to its place on the ground, its height above it; the way it has flown behind it. Faint where the
## land between it and the eye hides it (behind a crest: the eye's ray from it, followed up, dips under the ground).
## On the ground: the strip; the thermals (T: their feet, their columns of rings, their rise; near the glider, the
## ring at its height: inside it, it rises); the wind in the upper right corner.
## The detailed map is made of blocks (maps/<col>_<row>/: each 7 x 7 km rendered on its own, all on one picture
## plane), laid where their windows say, each fading into the one drawn before it over their overlap. Under them a
## coarser level may lie (maps/4m_<col>_<row>/: the same picture plane at 4 m a pixel, over a far larger window),
## the finer blocks fading into it at their edges. Beyond them
## (the scene holds 30 x 29 km) the land as the engine paints it from straight above (the cockpit view's land
## pictures), laid on the ground's heights every BEYOND m and seen the same way: coarser, but the flight goes on over
## it (its cells drawn from the north to the south: the nearer over the farther); tinted to the map's colours, the
## blocks' outer edges fading into it over their last FEATHER pixels.
## The view follows the glider (F); it moves when dragged or when the pointer is at the window's edge (that stops the
## following); the wheel zooms about the pointer, from the whole land to ZOOM_MAX screen pixels for each of the map's;
## M: the whole detailed map, M again: back to the glider. A small map sits in the lower left corner with the view's
## frame on it; a click there takes the view to that place. A click on the land picks a target (a right click: none):
## the place on the ground under the pointer (the eye's ray through it, followed down to where it first meets the
## ground), shown in the cockpit view (cockpit.gd) and on the instruments (main.gd).
## It is the map from before (Adrian, 10 Dec 2026: "a virtually rendered map ... the map rendered from spatial data
## from before the game's event"): the area as it was, not what a camera sees now (now a sea of fog lies over it); a
## caption says so, its corners framed.
## The map's pixels and the scene's metres are one frame (the first block's map.json: the source project's local
## metres): a place (x east, y north, z up) is at ((x - u0) / mpp, (v0 + size sin(pitch) - (y sin(pitch) +
## z cos(pitch))) / mpp); the other blocks' pixels are offset from it by their windows.

signal target_set(where: Variant)   # a place on the ground (the scene's x, y, z) picked by a click; null: none

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")
const RadarLayer := preload("res://scripts/radar_layer.gd")
const AiLayer := preload("res://scripts/ai_layer.gd")

const EDGE := 14.0              # px: the pointer this near the window's edge moves the view
const SCROLL := 1200.0          # px a second the view moves then (the screen's, whatever the zoom)
const ZOOM_MAX := 2.0           # screen pixels for one of the map's, at most (the render's own pixels, enlarged)
const FOLLOW_ZOOM := 0.5        # screen pixels for one of the map's, following the glider at first
const STEP := 1.2               # a notch of the wheel: this much nearer or farther
const MINI := 240.0             # px: the small map's width
const PAD := 14.0
const CLICK := 5.0              # px: a press let go this near where it was is a click, not a drag
const FOLLOW := 5.0             # 1/s: how fast the view comes to the glider when following it
const TRAIL_STEP := 25.0        # m between the points of the way flown
const TRAIL_MOST := 4000        # the points kept (100 km of it)
const RAY_TOP := 3500.0         # m: a click's ray is followed down from this height (over every summit)
const RAY_STEP := 4.0           # m down at a time, then halved to the ground
const BEYOND := 120.0           # m: beyond the detailed map, the land laid on the ground's heights this far apart
const FEATHER := 150.0          # px: the detailed map fades into the land beyond over its last pixels
const BEYOND_TINT := Color(0.88, 0.89, 0.62)   # the land beyond brought to the map's colours: their means over the
                                               # map's ground (Piatra Craiului: the render from above is bluer, paler)
const SPAN := 18.0              # m: the glider's wing
const WING_PX := 52.0           # px: its wing on the screen at least this wide
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const BACK := Color(0.04, 0.05, 0.06)
const PROBE := Color("9ad8ff")
const SEEN := Color("7fe3d0")       # the camera's view on the ground
const SWATH_COL := Color(0.6, 0.85, 1.0)    # the radar's swath
const SWATH_NOW := 1200.0           # m: the swath's ground lit now, drawn so long along her way
const SWATH_AHEAD := 5000.0         # m: its edges drawn so far ahead
const THERMAL := Color(1.0, 0.91, 0.51)
const TARGET := Color(1.0, 0.45, 0.85)
const WARN := Color("ffcf5a")
# the glider's shape in its own axes (m): x forward, y to the right, z up (the wing's and the tail's chord fuller than
# a real glider's: a few pixels must read as a glider); top: the ones that make its shadow
const MODEL := [
	{c = Color("f6f7f3"), top = true, p = [Vector3(0.9, 0, 0.3), Vector3(0.45, 9, 0.75), Vector3(-0.25, 9, 0.75),
			Vector3(-0.7, 0, 0.3), Vector3(-0.25, -9, 0.75), Vector3(0.45, -9, 0.75)]},                    # the wing
	{c = Color("e0432c"), top = false, p = [Vector3(0.45, 9, 0.76), Vector3(0.52, 7.4, 0.69), Vector3(-0.33, 7.4, 0.69),
			Vector3(-0.25, 9, 0.76)]},                                                                    # its red tips
	{c = Color("e0432c"), top = false, p = [Vector3(0.45, -9, 0.76), Vector3(0.52, -7.4, 0.69),
			Vector3(-0.33, -7.4, 0.69), Vector3(-0.25, -9, 0.76)]},
	{c = Color("eceee9"), top = true, p = [Vector3(3.6, 0, 0), Vector3(2.3, 0.45, 0.1), Vector3(-0.5, 0.36, 0.1),
			Vector3(-4.3, 0.14, 0.25), Vector3(-4.3, -0.14, 0.25), Vector3(-0.5, -0.36, 0.1),
			Vector3(2.3, -0.45, 0.1)]},                                                                   # the body, from above
	{c = Color("e2e5e0"), top = false, p = [Vector3(3.6, 0, 0), Vector3(2.4, 0, 0.5), Vector3(0.5, 0, 0.55),
			Vector3(-4.3, 0, 0.32), Vector3(-4.3, 0, 0.12), Vector3(0, 0, -0.4), Vector3(2.4, 0, -0.35)]},  # and from the side
	{c = Color("f6f7f3"), top = true, p = [Vector3(-3.5, 0, 1.3), Vector3(-3.75, 1.7, 1.3), Vector3(-4.35, 1.7, 1.3),
			Vector3(-4.5, 0, 1.3), Vector3(-4.35, -1.7, 1.3), Vector3(-3.75, -1.7, 1.3)]},                # the tailplane
	{c = Color("e0432c"), top = false, p = [Vector3(-3.1, 0, 0.3), Vector3(-3.7, 0, 1.35), Vector3(-4.5, 0, 1.35),
			Vector3(-4.4, 0, 0.25)]},                                                                     # the fin
]
const SEEN_AT := [Vector3.ZERO, Vector3(3.6, 0, 0), Vector3(-4.3, 0, 0.3), Vector3(0, 9, 0.7), Vector3(0, -9, 0.7),
		Vector3(0, 4.5, 0.5), Vector3(0, -4.5, 0.5)]   # the glider's points tried for being in sight

var ready_to_show := false      # the blocks read, their pieces
var info := {}                  # the first block's map.json: the frame (u0, v0, size, pitch, mpp)
var blocks: Array[Dictionary] = []   # each: name, info (its map.json), at (its rect in the frame's pixels), small
var detail := Rect2()           # the detailed map: all its blocks (the rect round them, in the frame's pixels)
var fine := Rect2()             # its finest level's blocks
var caption := PackedStringArray()   # the map's caption (its name, then what it is); none: not drawn
var view_s := 1.0               # screen px for one of the map's
var view_o := Vector2.ZERO      # where the map's top left corner is on the screen
var fit := 1.0                  # view_s with the whole detailed map in the window
var fit_all := 1.0              # with the whole land in it (the farthest the wheel goes)
var zoom_max := ZOOM_MAX
var follow_zoom := FOLLOW_ZOOM
var title := ""
var font: Font
var world: Node2D               # the land beyond the map, and the map's pieces over it
var top: Node2D                 # the flight, the small map, over them
var m_whole := true                     # M: the whole map and back (false: M is main.gd's, the map's screen)
var edge_scroll := true             # the pointer at its edge moves the view (main.gd: only when it fills the desk)
var mouse_in := true            # the pointer in the window (out of it, its edge does not move the view)
var scene: SceneData            # the flight: its ground, its strip, its thermals, the sun; the glider
var glider: Glider                  # what is flown (its trail, its height, followed)
var seen := {}                      # the camera's view on the ground (cockpit.gd's ground_seen; main.gd sets it), and
var plans := []                     # the ways the drones sent somewhere will fly (main.gd show_plans: pts, ring, quad)
var seen_name := ""                 # whose camera it is ("MOTHER · EO 360", "QUAD-1")
var other: Glider = null            # and what else flies (the glider, circling, while its quadcopter is flown)
var inset_right := 0.0              # px: the map's right side under panels (one view: the fleet's); the wind left of it
var aside: Glider = null            # and the quadcopter left hovering while the Mother is flown
var pace := false               # F9: the map's pace on it (its frames, the processor's and the graphics card's time)
var _pace := Vector3.ZERO       # (ms, smoothed: the frame, the processor's drawing, the graphics card's)
var show_air := true            # the thermals shown (T)
var follow := true              # the view kept on the glider (F)
var target: Variant = null      # the place picked (the scene's x, y, z), or null
var seen_part := 1.0            # how much of the glider the land leaves in sight of the eye
var _quad_model: Array = []         # the quadcopter's shape, the same way (made once: its rotors' rounds)
var trail := PackedVector2Array()          # the way flown, at its height (the map's pixels)
var trail_ground := PackedVector2Array()   # and under it, on the ground
var _dir := ""
var _drag := false
var _drag_from := Vector2.ZERO
var _drag_o := Vector2.ZERO
var _mini_drag := false
var _last := Vector3.INF        # the trail's last point (m)
var _sin := 0.0                 # the map's pitch
var _cos := 1.0
var _high := 2600.0             # m: the highest ground (an eye's ray over it is in the clear)
var _bounds := Rect2()          # where the view may go: the detailed map and the land beyond it (the map's pixels)
var _beyond: Node2D
var _beyond_meshes: Array[Dictionary] = []   # the land beyond, a mesh for each of its pictures (north first)
var _pieces: Array[Sprite2D] = []
var _lows: Array[Image] = []           # each piece's smaller copy (a pixel: some 32 of the frame's), for the 3D view
var _strip_px := PackedVector2Array()      # the strip's outline (the map's pixels)
var _thermals: Array[Dictionary] = []      # each thermal as the map shows it
var _press := Vector2.INF       # where the left button went down (a click if it comes up there)
var radar: RadarLayer           # the Mother's radar over the map, where she has scanned (H: shown or not)
var ai: AiLayer                 # the Corporation's AI: its products over the radar, its menu


func setup(dir: String, a_font: Font, ui: float, a_title: String) -> void:
	_dir = dir
	font = a_font
	title = a_title
	zoom_max = ZOOM_MAX / ui            # (the window's scaled text: a screen pixel is ui of ours)
	follow_zoom = FOLLOW_ZOOM / ui
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world = Node2D.new()
	add_child(world)
	_beyond = Node2D.new()
	_beyond.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_beyond.draw.connect(_draw_beyond)
	world.add_child(_beyond)
	top = Node2D.new()
	top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top.draw.connect(_draw_top)
	add_child(top)
	resized.connect(_on_resized)
	get_window().mouse_entered.connect(func() -> void: mouse_in = true)
	get_window().mouse_exited.connect(func() -> void: mouse_in = false)
	var names: Array = []
	var maps := DirAccess.open(dir.path_join("maps"))
	if maps != null:
		names = Array(maps.get_directories())
	names.sort()
	if names.has("0_0"):                # (the first block: the frame)
		names.erase("0_0")
		names.push_front("0_0")
	for n: String in names:
		var bdir := dir.path_join("maps").path_join(n)
		var text := FileAccess.get_file_as_string(bdir.path_join("map.json"))
		var data: Variant = JSON.parse_string(text) if text != "" else null
		if not (data is Dictionary) or not data.has("pieces"):
			push_error("the map's block %s: no map.json" % n)
			continue
		if info.is_empty():
			info = data
			_sin = sin(deg_to_rad(float(info.pitch)))
			_cos = cos(deg_to_rad(float(info.pitch)))
		elif not is_equal_approx(float(data.pitch), float(info.pitch)):
			push_error("the map's block %s: another picture plane (pitch): left out" % n)
			continue
		var mpp := float(info.mpp)
		var k := float(data.mpp) / mpp  # (a coarser level's pixel: k of the frame's)
		var at := Rect2(Vector2((float(data.u0) - float(info.u0)) / mpp, (float(info.v0) + float(info.size) * _sin
				- float(data.v0) - float(data.size) * _sin) / mpp).round(), Vector2(int(data.width), int(data.height)) * k)
		var b := {name = n, dir = bdir, info = data, at = at, k = k, small = null}
		var img := Image.load_from_file(ProjectSettings.globalize_path(bdir.path_join(data.small)))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			b.small = ImageTexture.create_from_image(img)
		blocks.append(b)
		detail = at if blocks.size() == 1 else detail.merge(at)
	if blocks.is_empty():
		return
	var finest := 1.0e9
	for b in blocks:
		finest = minf(finest, b.k)
	for b in blocks:
		if b.k == finest:
			fine = b.at if fine.size == Vector2.ZERO else fine.merge(b.at)
	blocks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:   # (drawn: the coarser under the finer)
		return a.k > b.k if a.k != b.k else names.find(a.name) < names.find(b.name))
	_bounds = detail
	var fade := load("res://shaders/map_piece.gdshader")
	for n in blocks.size():
		var b: Dictionary = blocks[n]
		var at: Rect2 = b.at
		var k: float = b.k
		for row: Array in b.info.pieces:
			for p: Dictionary in row:
				var img := Image.load_from_file(ProjectSettings.globalize_path(b.dir.path_join(p.file)))
				if img == null or img.is_empty():
					push_error("the map's piece %s/%s could not be read" % [b.name, p.file])
					return
				img.generate_mipmaps()
				_lows.append(SceneData.mip(img, maxi(1, roundi(log(32.0 / k) / log(2.0)))))
				var s := Sprite2D.new()
				s.texture = ImageTexture.create_from_image(img)
				s.centered = false
				var r := Rect2(at.position + Vector2(p.i, p.j) * k, Vector2(img.get_width(), img.get_height()) * k)
				s.position = r.position
				s.scale = Vector2(k, k)
				s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				var m := ShaderMaterial.new()          # (faded where it is the block's edge: in its own pixels)
				m.shader = fade
				m.set_shader_parameter("px", r.size / k)
				m.set_shader_parameter("feather", _feather(n, r) / k)
				s.material = m
				s.use_parent_material = false
				_pieces.append(s)
				world.add_child(s)
	ready_to_show = true


## How a piece of block k fades at each side (left, top, right, bottom; the frame's px, 0: not at all): where it
## is its block's edge, into what lies under it (a coarser level, or the land beyond: FEATHER), or over the overlap
## with a block of its own level drawn before it (one drawn after it fades over it instead).
func _feather(k: int, r: Rect2) -> Vector4:
	var at: Rect2 = blocks[k].at
	var f := Vector4.ZERO
	var sides := [[r.position.x <= at.position.x + 0.5, Vector2(r.position.x + 1.0, r.get_center().y), 0],
			[r.position.y <= at.position.y + 0.5, Vector2(r.get_center().x, r.position.y + 1.0), 1],
			[r.end.x >= at.end.x - 0.5, Vector2(r.end.x - 1.0, r.get_center().y), 0],
			[r.end.y >= at.end.y - 0.5, Vector2(r.get_center().x, r.end.y - 1.0), 1]]
	for n in 4:
		if not sides[n][0]:
			continue
		var w := FEATHER
		for o in blocks.size():
			var ot: Rect2 = blocks[o].at
			if o != k and blocks[o].k == blocks[k].k and ot.has_point(sides[n][1]):
				var over := at.intersection(ot).size
				w = (over.x if sides[n][2] == 0 else over.y) if o < k else 0.0
				break
		f[n] = w
	return f


## The map's pieces, for the cockpit view to lay on its ground (the same textures: nothing loaded twice): each its
## texture, where it lies on the frame (x, y, width, height: px), its fade at the sides (its own px), its level (k:
## the frame's px in one of its own; 1, the finest) and its smaller copy (low), in the order they are drawn (each over
## those before it: the coarser first).
func pieces_3d() -> Array:
	var out := []
	for n in _pieces.size():
		var s: Sprite2D = _pieces[n]
		var m: ShaderMaterial = s.material
		var size := Vector2(s.texture.get_width(), s.texture.get_height()) * s.scale.x
		out.append({tex = s.texture, at = Vector4(s.position.x, s.position.y, size.x, size.y),
				fade = m.get_shader_parameter("feather"), k = s.scale.x, low = _lows[n]})
	return out


func in_detail(p: Vector2) -> bool:     # a pixel of the frame on the detailed map (a block of the finest level)
	return mpp_at(p) == float(info.mpp)


func mpp_at(p: Vector2) -> float:       # the finest map under a pixel of the frame: its metres a pixel (0: none)
	var best := 0.0
	for b in blocks:
		if (b.at as Rect2).has_point(p):
			var mpp := float(b.info.mpp)
			best = mpp if best == 0.0 else minf(best, mpp)
	return best


func block(name: String) -> Dictionary:  # a block by its folder's name ({} if there is none)
	for b in blocks:
		if b.name == name:
			return b
	return {}


## The flight it shows: the glider, its scene (the ground, the strip, the thermals); the land's pictures from above
## (the cockpit view's: laid beyond the detailed map), or none.
func attach(a_scene: SceneData, a_glider: Glider, land_textures: Array) -> void:
	scene = a_scene
	glider = a_glider
	if not ready_to_show:
		return
	_build_beyond(land_textures)
	radar = RadarLayer.new()        # (over the map's pieces: what the Mother's radar has seen of it)
	world.add_child(radar)
	radar.setup(self, _dir, info, _bounds, OS.get_cmdline_user_args().find("--trial") < 0)
	if not radar.ok:
		print("the radar: ", radar.why)
	_under_radar()
	ai = AiLayer.new()                # (over the map, under the flight: the AI's products, and its menu)
	add_child(ai)
	move_child(ai, top.get_index())
	ai.setup(self, _dir, OS.get_cmdline_user_args().find("--trial") < 0)
	if not scene.strip.is_empty():
		var st := scene.strip
		var h := deg_to_rad(st.heading)
		var along := Vector2(sin(h), cos(h))
		var across := Vector2(along.y, -along.x) * maxf(float(st.width) / 2.0, 4.0)
		var half: float = st.length / 2.0
		for c: Vector2 in [along * half + across, along * half - across, -along * half - across, -along * half + across]:
			var q := Vector2(st.x, st.y) + c
			_strip_px.append(map_px(q.x, q.y, scene.ground_at(q.x, q.y)))
	var mpp := float(info.mpp)
	for t in scene.thermals:
		var mid := map_px(t.x, t.y, scene.ground_at(t.x, t.y))
		if not _bounds.grow(t.r).has_point(mid):
			continue
		var foot := PackedVector2Array()
		for n in 24:
			var a := n / 24.0 * TAU
			var x: float = t.x + t.r * cos(a)
			var y: float = t.y + t.r * sin(a)
			foot.append(map_px(x, y, scene.ground_at(x, y)))
		var rings := PackedFloat32Array()
		var z: float = t.z + 500.0
		while z < t.top - 200.0:        # a faint ring every 500 m
			rings.append(z)
			z += 500.0
		_thermals.append({t = t, foot = foot, mid = mid, top_at = map_px(t.x, t.y, t.top), low_at = map_px(t.x, t.y, t.z),
				r = Vector2(t.r, t.r * _sin) / mpp, rings = rings, label = "+%.1f" % t.w,
				strong = clampf((t.w - 1.2) / 3.0, 0.0, 1.0)})
	_on_resized()


## The land beyond the detailed map: its pictures from above laid on the ground's heights, a mesh for each picture,
## its cells from the north to the south (drawn in that order, the nearer over the farther); the cells the detailed
## map covers left out. Where the view may go: all of it. With no pictures: only the map.
func _build_beyond(textures: Array) -> void:
	var land := scene.land
	_high = 0.0
	if textures.is_empty() or land.is_empty():
		for s in _pieces:                   # (nothing beyond: the map's edges stay sharp)
			s.material = null
		for b in blocks:                    # (the highest ground near the map, roughly)
			var bi: Dictionary = b.info
			var y := float(bi.v0)
			while y < float(bi.v0) + float(bi.size):
				var x := float(bi.u0)
				while x < float(bi.u0) + float(bi.size):
					_high = maxf(_high, scene.ground_at(x, y))
					x += BEYOND
				y += BEYOND
		return
	var l_x0: float = land.x0
	var l_y1: float = land.y1
	var l_px: float = land.px
	var nc := int((float(land.nx) - 1.0) * l_px / BEYOND)
	var nr := int((float(land.ny) - 1.0) * l_px / BEYOND)
	var pts := PackedVector2Array()
	pts.resize((nr + 1) * (nc + 1))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in nr + 1:
		var y := l_y1 - i * BEYOND
		for j in nc + 1:
			var x := l_x0 + j * BEYOND
			var z := scene.ground_at(x, y)
			_high = maxf(_high, z)
			var p := map_px(x, y, z)
			pts[i * (nc + 1) + j] = p
			lo = lo.min(p)
			hi = hi.max(p)
	_bounds = Rect2(lo, hi - lo).merge(detail)
	var inside: Array[Rect2] = []       # (under the blocks' fading edges: laid too)
	for b in blocks:
		inside.append((b.at as Rect2).grow(-FEATHER - 10.0))
	var cols_at: Array = land.cols_at
	var rows_at: Array = land.rows_at
	for r in land.pieces.size():
		for c in land.pieces[r].size():
			var piece: Dictionary = land.pieces[r][c]
			var p_i: float = piece.i
			var p_j: float = piece.j
			var p_nx: float = piece.nx
			var p_ny: float = piece.ny
			var verts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in nr:
				var row_px := (i + 0.5) * BEYOND / l_px            # (the cell's middle, in the land's pixels)
				if row_px < float(rows_at[r]) or row_px >= float(rows_at[r + 1]):
					continue
				var v0 := (i * BEYOND / l_px - p_j + 0.5) / p_ny
				var v1 := ((i + 1) * BEYOND / l_px - p_j + 0.5) / p_ny
				for j in nc:
					var col_px := (j + 0.5) * BEYOND / l_px
					if col_px < float(cols_at[c]) or col_px >= float(cols_at[c + 1]):
						continue
					var k := i * (nc + 1) + j
					var a := pts[k]                                 # north-west; b north-east, d south-west, e south-east
					var b := pts[k + 1]
					var d := pts[k + nc + 1]
					var e := pts[k + nc + 2]
					var under := false
					for q in inside:
						if q.has_point(a) and q.has_point(b) and q.has_point(d) and q.has_point(e):
							under = true                            # (the detailed map shows it)
							break
					if under:
						continue
					var u0 := (j * BEYOND / l_px - p_i + 0.5) / p_nx
					var u1 := ((j + 1) * BEYOND / l_px - p_i + 0.5) / p_nx
					verts.append_array([a, d, e, a, e, b])
					uvs.append_array([Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u0, v0), Vector2(u1, v1),
							Vector2(u1, v0)])
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			_beyond_meshes.append({mesh = mesh, tex = textures[r][c]})
	_beyond.modulate = BEYOND_TINT
	_beyond.queue_redraw()


## A place (the scene's metres: x east, y north, z up) as the map's pixel.
func map_px(x: float, y: float, z: float) -> Vector2:
	var mpp := float(info.mpp)
	return Vector2((x - float(info.u0)) / mpp,
			(float(info.v0) + float(info.size) * _sin - (y * _sin + z * _cos)) / mpp)


## The ground the map shows at a pixel of it (the scene's x, y, z): the ray from the eye through it, followed down
## from over every summit to where it first meets the ground. Null outside the land.
func ground_of(p: Vector2) -> Variant:
	if scene == null or not _bounds.has_point(p):
		return null
	var mpp := float(info.mpp)
	var x := float(info.u0) + p.x * mpp
	if x < scene.g_x0 or x > scene.g_x0 + (scene.g_nx - 1) * scene.g_cell:
		return null
	var v := float(info.v0) + float(info.size) * _sin - p.y * mpp     # y sin(pitch) + z cos(pitch), along the ray
	var z := RAY_TOP
	while z > -500.0:
		if z <= scene.ground_at(x, (v - z * _cos) / _sin):
			var above := z + RAY_STEP
			var below := z
			for n in 12:
				var m := (above + below) / 2.0
				if m <= scene.ground_at(x, (v - m * _cos) / _sin):
					below = m
				else:
					above = m
			var y := (v - below * _cos) / _sin
			if y > scene.g_y1 or y < scene.g_y1 - (scene.g_ny - 1) * scene.g_cell:
				return null
			return Vector3(x, y, scene.ground_at(x, y))
		z -= RAY_STEP
	return null


## How deep the eye's ray from a place dips under the ground on its way up (m; 0 or less: the place is in sight).
func cover(x: float, y: float, z: float) -> float:
	var most := -INF
	var s := 12.0
	while z + s * _sin < _high:
		most = maxf(most, scene.ground_at(x, y - s * _cos) - (z + s * _sin))
		s += 25.0
	return most


## The glider as it is now: the way flown grows (a point every TRAIL_STEP m), how much of it is in sight; drawn again.
func note() -> void:
	if glider == null or not ready_to_show:
		return
	var at := Vector3(glider.x, glider.y, glider.z)
	var mother: Glider = other if other != null else glider   # (the radar is hers: not the quadcopter's)
	if radar != null:
		radar.scan(mother.x, mother.y, mother.z, mother.hdg, mother.state == Glider.AIR)
	if _last == Vector3.INF or at.distance_to(_last) >= TRAIL_STEP:
		_last = at
		trail.append(map_px(at.x, at.y, at.z))
		trail_ground.append(map_px(at.x, at.y, scene.ground_at(at.x, at.y)))
		if trail.size() > TRAIL_MOST:
			trail = trail.slice(trail.size() - TRAIL_MOST)
			trail_ground = trail_ground.slice(trail_ground.size() - TRAIL_MOST)
	var k := _larger()
	var ax := glider.axes()
	var seen := 0
	for q: Vector3 in SEEN_AT:
		var p := at + k * (q.x * ax[0] + q.y * ax[1] + q.z * ax[2])
		if cover(p.x, p.y, p.z) <= 2.0:
			seen += 1
	seen_part = float(seen) / SEEN_AT.size()
	if visible:
		top.queue_redraw()


func clear_trail() -> void:             # (a new flight: its own way)
	trail.clear()
	trail_ground.clear()
	_last = Vector3.INF


func probe_px() -> Vector2:
	return map_px(glider.x, glider.y, glider.z)


## The view kept on the glider (on), or let go; zoomed in to follow it (closer: as near as it was) or when asked.
func set_follow(on: bool, zoom_in := false) -> void:
	follow = on and glider != null
	if follow:
		if zoom_in or view_s < follow_zoom * 0.99:
			view_s = follow_zoom
		centre_on(probe_px())
	top.queue_redraw()


func show_whole() -> void:              # the whole detailed map
	follow = false
	view_s = fit
	centre_on(detail.get_center())


func set_target(where: Variant) -> void:
	target = where
	target_set.emit(where)
	top.queue_redraw()


func _on_resized() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	fit = minf(size.x / detail.size.x, size.y / detail.size.y)   # the whole detailed map in the window
	fit_all = minf(fit, minf(size.x / _bounds.size.x, size.y / _bounds.size.y))
	_clamp()


func _clamp() -> void:                  # within the land; where it is smaller than the window, in its middle
	view_s = clampf(view_s, fit_all, maxf(fit_all, zoom_max))
	var b := _bounds
	var room := size - b.size * view_s
	view_o.x = (room.x / 2.0 - b.position.x * view_s) if room.x >= 0.0 \
			else clampf(view_o.x, size.x - b.end.x * view_s, -b.position.x * view_s)
	view_o.y = (room.y / 2.0 - b.position.y * view_s) if room.y >= 0.0 \
			else clampf(view_o.y, size.y - b.end.y * view_s, -b.position.y * view_s)
	world.position = view_o
	world.scale = Vector2(view_s, view_s)
	top.queue_redraw()


func zoom(k: float, at: Vector2) -> void:   # about a point of the screen: the map's pixel there stays there
	var s0 := view_s
	view_s = clampf(view_s * k, fit_all, maxf(fit_all, zoom_max))
	view_o = at - (at - view_o) * view_s / s0
	_clamp()


func move(by: Vector2) -> void:         # the view moved this many screen px (the map the other way)
	view_o -= by
	_clamp()


func centre_on(p: Vector2) -> void:     # a pixel of the map in the window's middle (as near as the land's edges allow)
	view_o = size / 2.0 - p * view_s
	_clamp()


func to_map(at: Vector2) -> Vector2:    # a point of the screen as the map's pixel
	return (at - view_o) / view_s


func edge_push(pointer: Vector2) -> Vector2:   # which way the pointer at the window's edge moves the view
	var d := Vector2.ZERO
	if not mouse_in or not Rect2(Vector2.ZERO, size).grow(1.0).has_point(pointer):
		return d
	if pointer.x < EDGE:
		d.x = -1.0
	elif pointer.x > size.x - EDGE:
		d.x = 1.0
	if pointer.y < EDGE:
		d.y = -1.0
	elif pointer.y > size.y - EDGE:
		d.y = 1.0
	return d


func _process(delta: float) -> void:
	if not visible or glider == null:
		return
	if pace:                            # (F9: Adrian's machine says where the time goes)
		var vp := get_viewport().get_viewport_rid()
		var now := Vector3(delta * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vp)
				+ RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_pace = _pace.lerp(now, 0.1)
		top.queue_redraw()
	if (_drag or _mini_drag) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_drag = false
		_mini_drag = false
	var d := Vector2.ZERO               # (the arrows and W S fly the glider: the view moves by the edges and the hand)
	if edge_scroll and get_window().has_focus() and not (_drag or _mini_drag):
		d = edge_push(get_local_mouse_position())
	if d != Vector2.ZERO:
		follow = false
		move(d.limit_length(1.0) * SCROLL * minf(delta, 0.1))
	elif follow:
		view_o += (size / 2.0 - (view_o + probe_px() * view_s)) * (1.0 - exp(-FOLLOW * minf(delta, 0.1)))
		_clamp()


func _mini_rect() -> Rect2:             # the small map: the detailed map's blocks, in the lower left corner
	var aspect := detail.size.x / detail.size.y
	var w := minf(MINI * maxf(1.0, aspect / 2.0), size.x * 0.4)   # (wider as the blocks go on sideways)
	var h := w / aspect
	return Rect2(PAD, size.y - PAD - h, w, h)


func _mini_go(at: Vector2) -> void:
	var m := _mini_rect()
	centre_on(detail.position + ((at - m.position) / m.size).clamp(Vector2.ZERO, Vector2.ONE) * detail.size)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse_in = true
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(STEP, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / STEP, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			set_target(null)
		elif e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_MIDDLE:
			if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _mini_rect().has_point(e.position):
				_mini_drag = true
				follow = false
				_mini_go(e.position)
			elif e.pressed:
				_drag = true
				_drag_from = e.position
				_drag_o = view_o
				_press = e.position if e.button_index == MOUSE_BUTTON_LEFT else Vector2.INF
			else:
				if e.button_index == MOUSE_BUTTON_LEFT and _press != Vector2.INF \
						and e.position.distance_to(_press) <= CLICK:     # a click, not a drag: the target there
					var g: Variant = ground_of(to_map(e.position))
					if g != null:
						set_target(g)
				_press = Vector2.INF
				_drag = false
				_mini_drag = false
	elif e is InputEventMouseMotion:
		if _mini_drag:
			_mini_go(e.position)
		elif _drag:
			view_o = _drag_o + (e.position - _drag_from)
			if (e.position - _drag_from).length() > CLICK:
				follow = false
			_clamp()
	elif e is InputEventMagnifyGesture:
		zoom(e.factor, e.position)
	elif e is InputEventPanGesture:
		zoom(pow(1.1, -e.delta.y), e.position)


func _unhandled_key_input(e: InputEvent) -> void:   # its own keys; the others are the flight's
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo or glider == null:
		return
	match e.keycode:
		KEY_M:                          # the whole detailed map; again, back to the glider (one view: the map's
			if not m_whole:             # screen's key, main.gd's)
				return
			if not follow and view_s <= fit * 1.01:
				set_follow(true, true)
			else:
				show_whole()
		KEY_HOME, KEY_0:
			show_whole()
		KEY_EQUAL, KEY_KP_ADD:
			zoom(STEP, size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom(1.0 / STEP, size / 2.0)
		KEY_F:
			set_follow(not follow)
		KEY_O:                          # the radar's side: her right or her left (not while it looks both ways)
			if radar != null and radar.ok and not radar.CENTRED:
				radar.side = -radar.side
				top.queue_redraw()
		KEY_F9:                         # the map's pace on it, or not
			pace = not pace
			RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), pace)
			top.queue_redraw()
		KEY_H:                          # the Mother's radar over the map, or the map from before alone
			if radar != null and radar.ok:
				set_radar_shown(not radar.visible)
		_:
			return
	get_viewport().set_input_as_handled()


# --- drawing ---------------------------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)


func _draw_beyond() -> void:
	for m in _beyond_meshes:
		_beyond.draw_mesh(m.mesh, m.tex)


func _on_screen(p: Vector2) -> Vector2:  # the map's pixel on the screen
	return view_o + p * view_s


func _at(x: float, y: float, z: float) -> Vector2:   # a place on the screen
	return view_o + map_px(x, y, z) * view_s


func _label(at: Vector2, text: String, col: Color, px := 12) -> void:   # centred on a point, a dark edge
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w / 2.0, 0.0)
	top.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.7))
	top.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


func _ellipse(at: Vector2, r: Vector2, col: Color, width := 1.5) -> void:
	var pts := PackedVector2Array()
	for n in 33:
		pts.append(at + Vector2(cos(n / 32.0 * TAU) * r.x, sin(n / 32.0 * TAU) * r.y))
	top.draw_polyline(pts, col, width, true)


func _fan(pts: PackedVector2Array, col: Color) -> void:   # a filled shape, as triangles round its middle
	var mid := Vector2.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	var points := PackedVector2Array([mid])
	points.append_array(pts)
	var idx := PackedInt32Array()
	for n in pts.size():
		idx.append_array([0, 1 + n, 1 + (n + 1) % pts.size()])
	var cols := PackedColorArray()
	cols.resize(points.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(top.get_canvas_item(), idx, points, cols)


func _model(c: Glider) -> Array:        # the shape of what flies: the glider's, or the quadcopter's
	if c.kind() != "quad":
		return MODEL
	if _quad_model.is_empty():          # (drawn far larger than life, as the glider is: some 14 m across, to be seen)
		_quad_model = []
		for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			var a := corner * 4.2
			var side := Vector2(-corner.y, corner.x).normalized() * 0.35
			_quad_model.append({c = Color("3c4449"), top = true, p = [Vector3(side.x, side.y, 0.3),
					Vector3(a.x + side.x, a.y + side.y, 0.3), Vector3(a.x - side.x, a.y - side.y, 0.3),
					Vector3(-side.x, -side.y, 0.3)]})                            # an arm
			var disc: Array[Vector3] = []
			for i in 14:
				var t := TAU * i / 14.0
				disc.append(Vector3(a.x + 2.4 * cos(t), a.y + 2.4 * sin(t), 0.6))
			_quad_model.append({c = Color("e0432c") if corner.x > 0.0 else Color("dfe4e6"), top = false, p = disc})   # a rotor (the front ones red)
		_quad_model.append({c = Color("4a5258"), top = true, p = [Vector3(1.4, 0, 0.4), Vector3(0.4, 1.0, 0.4),
				Vector3(-1.2, 0.8, 0.4), Vector3(-1.2, -0.8, 0.4), Vector3(0.4, -1.0, 0.4)]})   # the body, its nose ahead
	return _quad_model


func _larger() -> float:                # how many times larger than life the glider is drawn
	return maxf(1.0, WING_PX / (SPAN * view_s / float(info.mpp)))


func _shadow_hit() -> Variant:          # where the sun's ray through the glider meets the ground: (x, y, its length)
	var s := scene.sun
	var t0 := 0.0
	var t := 15.0
	while t < 9000.0:
		if glider.z - s.z * t <= scene.ground_at(glider.x - s.x * t, glider.y - s.y * t):
			var a := t0
			var b := t
			for n in 8:
				var m := (a + b) / 2.0
				if glider.z - s.z * m <= scene.ground_at(glider.x - s.x * m, glider.y - s.y * m):
					b = m
				else:
					a = m
			return Vector3(glider.x - s.x * b, glider.y - s.y * b, b)
		t0 = t
		t += 15.0
	return null


func _draw_ground_things() -> void:     # the strip and the thermals, laid on the ground
	var xf := Transform2D(0.0, Vector2(view_s, view_s), 0.0, view_o)
	var screen := Rect2(Vector2.ZERO, size)
	if _strip_px.size() == 4:
		var st := xf * _strip_px
		top.draw_colored_polygon(st, Color(0.85, 0.92, 0.65, 0.55))
		var edge := st.duplicate()
		edge.append(st[0])
		top.draw_polyline(edge, Color(1, 1, 1, 0.9), 1.5, true)
		if view_s < 0.6:
			_label((st[0] + st[2]) / 2.0 + Vector2(0, 22), "strip", Color.WHITE, 11)
	if not show_air:
		return
	for th in _thermals:
		var low: Vector2 = _on_screen(th.low_at)
		var top_at: Vector2 = _on_screen(th.top_at)
		var r: Vector2 = th.r * view_s
		if not screen.intersects(Rect2(top_at.x - r.x, top_at.y - r.y, 2.0 * r.x, low.y - top_at.y + 2.0 * r.y).grow(40.0)):
			continue
		var strong: float = th.strong
		var t: Dictionary = th.t
		_fan(xf * th.foot, Color(THERMAL, 0.15 + 0.12 * strong))
		var foot: PackedVector2Array = xf * th.foot
		foot.append(foot[0])
		top.draw_polyline(foot, Color(THERMAL, 0.7), 1.0 + strong, true)
		for e: float in [-1.0, 1.0]:    # its sides, upright (as all that is upright on the map)
			top.draw_line(low + Vector2(e * r.x, 0.0), top_at + Vector2(e * r.x, 0.0), Color(THERMAL, 0.16 + 0.14 * strong),
					1.0, true)
		for z: float in th.rings:
			_ellipse(_at(t.x, t.y, z), r, Color(THERMAL, 0.22), 1.0)
		_ellipse(top_at, r, Color(THERMAL, 0.85), 1.0 + strong)
		_label(top_at + Vector2(0, 4), th.label, THERMAL, 11)
		_label(_on_screen(th.mid) + Vector2(0, 4), th.label, THERMAL, 11)
		if glider.state == Glider.AIR and glider.z > t.z and glider.z < t.top \
				and Vector2(glider.x - t.x, glider.y - t.y).length() < 2500.0:   # at the glider's height: inside, it rises
			_ellipse(_at(t.x, t.y, glider.z), r, Color(1, 1, 1, 0.85), 2.0)


func _draw_glider(c: Glider, alpha: float) -> void:   # what flies, lit by the sun, faint as much as the land hides it
	var k := _larger()
	var ax := c.axes()
	var o := Vector3(c.x, c.y, c.z)
	var polys: Array[Dictionary] = []
	for m: Dictionary in _model(c):
		var w: Array[Vector3] = []
		var pts := PackedVector2Array()
		var depth := 0.0
		for q: Vector3 in m.p:
			var p3 := o + k * (q.x * ax[0] + q.y * ax[1] + q.z * ax[2])
			w.append(p3)
			pts.append(_at(p3.x, p3.y, p3.z))
			depth += p3.y * _cos - p3.z * _sin              # (along the eye's ray: larger, farther)
		var lit := absf((w[1] - w[0]).cross(w[2] - w[0]).normalized().dot(scene.sun))
		var shade := 0.72 + 0.28 * lit
		polys.append({pts = pts, d = depth / pts.size(), c = Color(m.c.r * shade, m.c.g * shade, m.c.b * shade, alpha)})
	polys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d > b.d)   # the far ones first
	for q in polys:                     # a dark rim under it all: white on a white wall still reads
		var rim: PackedVector2Array = q.pts.duplicate()
		rim.append(rim[0])
		top.draw_polyline(rim, Color(0.055, 0.078, 0.11, 0.9 * alpha), 3.0, true)
	for q in polys:
		_fan(q.pts, q.c)
		var edge: PackedVector2Array = q.pts.duplicate()
		edge.append(edge[0])
		top.draw_polyline(edge, q.c, 1.0, true)


func _draw_flight() -> void:            # the strip, the thermals, the target, the way flown, the shadow, the glider
	_draw_ground_things()
	var gz := scene.surface_at(glider.x, glider.y)
	var under := _at(glider.x, glider.y, gz)
	var xf := Transform2D(0.0, Vector2(view_s, view_s), 0.0, view_o)
	var me := _on_screen(probe_px())
	_draw_target(under)
	_draw_plans()
	if trail.size() >= 1:               # the way flown: its track on the ground, faint; at its height, bright
		var tg := xf * trail_ground
		tg.append(under)
		if tg.size() >= 2:
			top.draw_polyline(tg, Color(0, 0, 0, 0.3), 2.0, true)
		var tr := xf * trail
		tr.append(me)
		if tr.size() >= 2:
			top.draw_polyline(tr, Color(0.02, 0.05, 0.08, 0.5), 4.0, true)
			top.draw_polyline(tr, Color(PROBE, 0.8), 2.0, true)
	var hit: Variant = _shadow_hit()    # the glider's shadow, laid on the ground where the sun's ray from it lands
	if hit != null and cover(hit.x, hit.y, scene.ground_at(hit.x, hit.y)) <= 3.0:
		var k := _larger()
		var sh := sin(glider.hdg)
		var ch := cos(glider.hdg)
		var col := Color(0, 0, 0, 0.5 * maxf(0.35, 1.0 - hit.z / 4000.0))
		for m: Dictionary in _model(glider):
			if not m.top:
				continue
			var pts := PackedVector2Array()
			for q: Vector3 in m.p:
				var x: float = hit.x + k * (q.x * sh + q.y * ch)
				var y: float = hit.y + k * (q.x * ch - q.y * sh)
				pts.append(_at(x, y, scene.ground_at(x, y)))
			_fan(pts, col)
	if glider.agl() > 3.0:              # straight down to its place on the ground (upright on the map, as all that is)
		top.draw_dashed_line(me, under, Color(1, 1, 1, 0.75), 1.5, 5.0, true, true)
		_ellipse(under, Vector2(6, 3), Color(1, 1, 1, 0.35 if cover(glider.x, glider.y, gz) > 3.0 else 0.9))
	_draw_swath()
	_draw_seen()
	if other != null:                   # (the glider circling over its quadcopter)
		_draw_glider(other, 0.85)
	if aside != null:                   # (the quadcopter hovering where it was left)
		_draw_glider(aside, 0.85)
	_draw_glider(glider, lerpf(0.3, 1.0, seen_part))
	_draw_seen_centre()
	if glider.agl() > 3.0:
		_label(me + Vector2(0, -0.5 * WING_PX - 6.0), "%d m" % roundi(glider.agl()), Color.WHITE)
	if not Rect2(Vector2.ZERO, size).has_point(me):   # out of the view: an arrow at its edge, its way
		var e := Vector2(clampf(me.x, 22.0, size.x - 22.0), clampf(me.y, 22.0, size.y - 22.0))
		top.draw_set_transform(e, (me - e).angle(), Vector2.ONE)
		top.draw_colored_polygon(PackedVector2Array([Vector2(13, 0), Vector2(-8, 9), Vector2(-8, -9)]), WARN)
		top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var here := mpp_at(probe_px())
	if here != float(info.mpp) and not radar_on():   # off the detailed map: on a coarser one, or beyond them all
		var note := ("Beyond the detailed map: the land from above" if here == 0.0
				else "A coarser map here: %d m a pixel" % roundi(here))
		var w := font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var y := PAD + (16.0 + 17.0 * (caption.size() + (1 if radar != null else 0)) if caption.size() > 0 else 0.0)   # (under the map's caption)
		top.draw_rect(Rect2(PAD, y, w + 20.0, 26.0), Color(0, 0, 0, 0.6))
		top.draw_string(font, Vector2(PAD + 10.0, y + 17.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)


func _draw_target(from: Variant) -> void:   # a pin on its place; a faint line to it from under the glider (from)
	if target == null:
		return
	var tp := _at(target.x, target.y, target.z)
	if from != null:
		top.draw_dashed_line(from, tp, Color(TARGET, 0.45), 1.5, 6.0, true, true)
	_ellipse(tp, Vector2(7, 3.5), TARGET, 2.0)
	var head := tp + Vector2(0, -30)
	top.draw_line(tp, head, Color(0, 0, 0, 0.5), 4.0, true)
	top.draw_line(tp, head, TARGET, 2.0, true)
	var dia := PackedVector2Array([head + Vector2(0, -7), head + Vector2(6, 0), head + Vector2(0, 7), head + Vector2(-6, 0)])
	top.draw_colored_polygon(dia, TARGET)
	dia.append(dia[0])
	top.draw_polyline(dia, Color(0, 0, 0, 0.6), 1.0, true)
	var d := Vector2(target.x - glider.x, target.y - glider.y).length()
	_label(head + Vector2(0, -12), "target  ·  " + _far(d), TARGET)


## The map's ground (the layers' panel, H): the Mother's SAR, or the final render (the map from before).
func set_radar_shown(on: bool) -> void:
	if radar == null or not radar.ok:
		return
	radar.visible = on
	_under_radar()
	top.queue_redraw()
	if ai != null:
		ai._refresh_panel()


## The map from before (its pieces, the land beyond) not drawn while the radar is laid over it (Adrian, 18 Dec 2026:
## "it still moves choppily"): the radar covers it all, opaque (the land not scanned its own dark), so drawing it under
## was a whole screen of large pictures more, every frame, for nothing.
func _under_radar() -> void:
	var hide := radar != null and radar.ok and radar.visible
	for s in _pieces:
		s.visible = not hide
	if _beyond != null:
		_beyond.visible = not hide


func radar_on() -> bool:                # the Mother's radar shown over the map
	return radar != null and radar.ok and radar.visible


func _draw_caption() -> void:           # the map's frame: its corners, its caption
	var c := Color(1, 1, 1, 0.55)
	var arm := 26.0
	var inset := 6.0
	for k in 4:
		var at := Vector2(inset if k % 2 == 0 else size.x - inset, inset if k < 2 else size.y - inset)
		var sx := 1.0 if k % 2 == 0 else -1.0
		var sy := 1.0 if k < 2 else -1.0
		top.draw_polyline(PackedVector2Array([at + Vector2(arm * sx, 0), at, at + Vector2(0, arm * sy)]), c, 2.0, true)
	var lines := caption.duplicate()
	var on := radar_on()
	if on:                              # (the radar's, not the map from before)
		lines = PackedStringArray(["THE MOTHER'S RADAR  ·  from the south, %d° down" % roundi(float(info.pitch)),
				"what she has scanned; black: no data yet", "H: the map from before  ·  " + radar.look])
	elif radar != null:
		lines.append("RADAR hidden (H: show)" if radar.ok else "RADAR: " + radar.why)
	var w := 0.0
	for line in lines:
		w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	top.draw_rect(Rect2(PAD, PAD, w + 20.0, 10.0 + 17.0 * lines.size()), Color(0, 0, 0, 0.6))
	for n in lines.size():
		top.draw_string(font, Vector2(PAD + 10.0, PAD + 19.0 + 17.0 * n), lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
				INK if n == 0 else (PROBE if on and n == lines.size() - 1 else DIM))


func _draw_wind() -> void:              # the wind, as it lies on the map's ground, in the upper right corner
	var w := deg_to_rad(scene.wind_from)
	var g := Vector3(glider.x, glider.y, scene.ground_at(glider.x, glider.y))
	var q0 := map_px(g.x, g.y, g.z)
	var q1 := map_px(g.x - sin(w) * 800.0, g.y - cos(w) * 800.0, g.z)
	var at := Vector2(size.x - 64.0 - inset_right, 52.0)
	top.draw_set_transform(at, (q1 - q0).angle(), Vector2.ONE)
	for pass_n in 2:
		var col := Color.WHITE if pass_n == 1 else Color(0, 0, 0, 0.55)
		var w_px := 2.0 if pass_n == 1 else 5.0
		top.draw_line(Vector2(-22, 0), Vector2(22, 0), col, w_px, true)
		top.draw_polyline(PackedVector2Array([Vector2(13, -6), Vector2(22, 0), Vector2(13, 6)]), col, w_px, true)
	top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_label(at + Vector2(0, 30), "wind %d km/h" % roundi(scene.wind_speed * Glider.KMH), Color.WHITE, 11)


## What the camera's window shows, on the ground (Adrian, 14 Dec 2026: "draw on the map the area seen by the
## cameras"): its outline, faintly filled; where it reaches no ground (the sky, or farther than its rays go) its edge
## faint and dashed; lines from the camera to its corners' places; its middle's place (where the picture's centre
## looks) a cross, with whose camera and how far.
## The Mother's radar's swath (Adrian, 14 Dec 2026: "draw the radar's swath on the map"): the ground it lights
## now, beside her way from its near edge to its far one, SWATH_NOW m along it, outlined and faintly filled; its
## edges ahead, SWATH_AHEAD m, dashed (where it goes while she flies on straight); a line across from under her to
## its near edge (the nadir gap: not seen); "SAR · RIGHT · 1.8–8.7 km". Not while she is not flying, nor with H.
func _draw_swath() -> void:
	if radar == null or not radar.ok or not radar.visible or not radar.scanning:
		return
	var mo: Glider = other if other != null else glider
	var r: Vector2 = radar.swath(mo.z - scene.ground_at(mo.x, mo.y))
	if r.y <= r.x:
		return
	var o := Vector2(mo.x, mo.y)
	var ahead := Vector2(sin(mo.hdg), cos(mo.hdg))
	var across: Vector2 = radar.aside(mo.hdg)
	var on := func(a: float, d: float) -> Vector2:     # (along her way, across it) -> the screen, on the ground
		var p := o + ahead * a + across * d
		return _at(p.x, p.y, scene.ground_at(p.x, p.y))
	var n := 12
	var near: float = -r.y if radar.CENTRED else r.x   # (centred: from her left edge to her right)
	var lit := PackedVector2Array()     # the ground lit now: its near edge forward, its far edge back
	for k in n + 1:
		lit.append(on.call(lerpf(-SWATH_NOW / 2.0, SWATH_NOW / 2.0, float(k) / n), near))
	for k in n + 1:
		lit.append(on.call(lerpf(SWATH_NOW / 2.0, -SWATH_NOW / 2.0, float(k) / n), r.y))
	if not Geometry2D.triangulate_polygon(lit).is_empty():
		top.draw_colored_polygon(lit, Color(SWATH_COL, 0.16))
	var closed := lit.duplicate()
	closed.append(lit[0])
	top.draw_polyline(closed, Color(0, 0, 0, 0.45), 3.0, true)
	top.draw_polyline(closed, Color(SWATH_COL, 0.9), 1.5, true)
	for d: float in [near, r.y]:        # its edges ahead
		var line := PackedVector2Array()
		for k in 13:
			line.append(on.call(SWATH_NOW / 2.0 + SWATH_AHEAD * k / 12.0, d))
		for k in range(0, line.size() - 1, 2):
			top.draw_line(line[k], line[k + 1], Color(SWATH_COL, 0.55), 1.2, true)
	if radar.CENTRED:
		_label(on.call(-SWATH_NOW * 0.5, 0.0) + Vector2(0, 14.0), "SAR · %.1f km wide" % (2.0 * r.y / 1000.0), SWATH_COL, 11)
		return
	top.draw_dashed_line(on.call(0.0, 0.0), on.call(0.0, r.x), Color(SWATH_COL, 0.4), 1.0, 3.0, true, true)
	_label(on.call(0.0, (r.x + r.y) / 2.0) + Vector2(0, 4.0), "SAR · %s · %.1f–%.1f km" % [
			"RIGHT" if radar.side > 0.0 else "LEFT", r.x / 1000.0, r.y / 1000.0], SWATH_COL, 11)


## The ways planned (main.gd show_plans): each at its height, dashed, with its line on the ground faint under it; the
## Mother's circle round the place where she will turn; the quadcopter's in its own blue.
func _draw_plans() -> void:
	for w: Dictionary in plans:
		var col: Color = Color("4ea3e0") if w.quad else INK
		var air := PackedVector2Array()
		var ground := PackedVector2Array()
		for p: Vector3 in w.pts:
			air.append(_at(p.x, p.y, p.z))
			ground.append(_at(p.x, p.y, scene.ground_at(p.x, p.y)))
		# a curtain from its way down to the ground (Adrian, 18 Dec 2026: "a cylinder or a cone from top to bottom...
		# to some it would seem the dashed line ends farther north than it does, only an illusion of the height"):
		# faintly filled, a drop line every 10 points
		for k in air.size() - 1:
			var quad4 := PackedVector2Array([air[k], air[k + 1], ground[k + 1], ground[k]])
			if not Geometry2D.triangulate_polygon(quad4).is_empty():
				top.draw_colored_polygon(quad4, Color(col, 0.07))
		for k in range(0, air.size(), 10):
			top.draw_line(air[k], ground[k], Color(col, 0.22), 1.0, true)
		if ground.size() >= 2:          # (its track on the ground: where it goes over, under its way drawn high)
			top.draw_polyline(ground, Color(0, 0, 0, 0.45), 3.0, true)
			top.draw_polyline(ground, Color(col, 0.45), 1.2, true)
		if air.size() >= 2:
			for k in range(0, air.size() - 1, 2):
				top.draw_line(air[k], air[k + 1], Color(0, 0, 0, 0.5), 4.0, true)
				top.draw_line(air[k], air[k + 1], Color(col, 0.95), 2.0, true)
		if w.ring != null:
			var r: Vector4 = w.ring
			var ring := PackedVector2Array()
			for k in 49:
				var a := k * TAU / 48.0
				var rx := r.x + r.z * cos(a)    # (on the ground round the place: drawn at her height it would
				var ry := r.y + r.z * sin(a)    # stand far up the map from it, the map's slant)
				ring.append(_at(rx, ry, scene.ground_at(rx, ry)))
			var high := PackedVector2Array()   # (and at her height: a cylinder, its sides where it shows them)
			for k in 49:
				var a := k * TAU / 48.0
				high.append(_at(r.x + r.z * cos(a), r.y + r.z * sin(a), r.w))
			var lo := 0
			var hi := 0
			for k in 48:
				if high[k].x < high[lo].x:
					lo = k
				if high[k].x > high[hi].x:
					hi = k
			var side := PackedVector2Array()
			side.append_array(high.slice(0, 48))
			if not Geometry2D.triangulate_polygon(side).is_empty():
				top.draw_colored_polygon(side, Color(col, 0.06))
			for k in [lo, hi]:
				top.draw_line(high[k], ring[k], Color(0, 0, 0, 0.4), 3.0, true)
				top.draw_line(high[k], ring[k], Color(col, 0.6), 1.2, true)
			for k in range(0, 48, 2):
				top.draw_line(high[k], high[k + 1], Color(col, 0.8), 1.5, true)
			top.draw_polyline(ring, Color(0, 0, 0, 0.45), 3.5, true)
			top.draw_polyline(ring, Color(col, 0.7), 1.5, true)


func _draw_seen() -> void:
	if seen.is_empty():
		return
	var edge: PackedVector3Array = seen.edge
	var far: PackedByteArray = seen.far
	var pts := PackedVector2Array()
	for p: Vector3 in edge:
		pts.append(_at(p.x, p.y, p.z))
	if not Geometry2D.triangulate_polygon(pts).is_empty():
		top.draw_colored_polygon(pts, Color(SEEN, 0.14))
	var n := pts.size()
	for k in n:
		var a := pts[k]
		var b := pts[(k + 1) % n]
		if far[k] == 1 or far[(k + 1) % n] == 1:
			top.draw_dashed_line(a, b, Color(SEEN, 0.4), 1.0, 4.0, true, true)
		else:
			top.draw_line(a, b, Color(0, 0, 0, 0.45), 3.0, true)
			top.draw_line(a, b, Color(SEEN, 0.9), 1.5, true)
	var f: Vector3 = seen.from
	var eye := _at(f.x, f.y, f.z)
	var per := n / 4
	for k in [0, per, 2 * per, 3 * per]:   # (the picture's corners)
		top.draw_line(eye, pts[k], Color(SEEN, 0.22 if far[k] == 0 else 0.1), 1.0, true)


func _draw_seen_centre() -> void:       # (over the drones: seen from the map's side the middle may lie behind one)
	if seen.is_empty():
		return
	if seen.centre != null:
		var c: Vector3 = seen.centre
		var m := _at(c.x, c.y, c.z)
		for d: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
			top.draw_line(m - d * 9.0, m + d * 9.0, Color(0, 0, 0, 0.6), 3.0, true)
			top.draw_line(m - d * 9.0, m + d * 9.0, SEEN, 1.5, true)
		var r: float = seen.range
		_label(m + Vector2(0, -14.0), "%s · %s" % [seen_name, ("%d m" % roundi(r)) if r < 1000.0 else "%.1f km" % (r / 1000.0)],
				SEEN, 11)


func _draw_top() -> void:
	if not ready_to_show:
		return
	if glider != null and scene != null:
		_draw_flight()
		if show_air:
			_draw_wind()
	var m := _mini_rect()
	top.draw_rect(m.grow(3.0), Color(0, 0, 0, 0.75))
	var k := m.size / detail.size
	var on_mini := func(p: Vector2) -> Vector2: return m.position + (p.clamp(detail.position, detail.end) - detail.position) * k
	if radar != null and radar.ok and radar.visible:   # (the radar's: what she has scanned, the rest black)
		var src := Rect2((detail.position - radar.seen_at.position) / radar.CELL, detail.size / radar.CELL)
		top.draw_rect(m, RadarLayer.NODATA)
		top.draw_texture_rect_region(radar.seen_tex, m, src, Color(0.5, 0.62, 0.7))
	else:
		for bl in blocks:
			if bl.small != null:
				var at: Rect2 = bl.at
				top.draw_texture_rect(bl.small, Rect2(on_mini.call(at.position), at.size * k), false)
	var a: Vector2 = on_mini.call(to_map(Vector2.ZERO))
	var b: Vector2 = on_mini.call(to_map(size))
	top.draw_rect(Rect2(a, b - a), Color.WHITE, false, 1.5)
	top.draw_rect(m.grow(3.0), Color(1, 1, 1, 0.3), false, 1.0)
	if target != null:
		top.draw_circle(on_mini.call(map_px(target.x, target.y, target.z)), 3.5, TARGET)
	if glider != null:
		var pp: Vector2 = on_mini.call(probe_px())
		top.draw_circle(pp, 4.5, Color(0, 0, 0, 0.7))
		top.draw_circle(pp, 3.0, PROBE)
	if caption.size() > 0:
		_draw_caption()
	if pace:
		var t := "%d fps  ·  frame %.1f ms  ·  processor (drawing) %.1f ms  ·  graphics card %.1f ms  ·  F9: off" % [
				roundi(1000.0 / maxf(_pace.x, 0.1)), _pace.x, _pace.y, _pace.z]
		_label(Vector2(size.x / 2.0, size.y - 18.0), t, Color(1.0, 0.9, 0.5), 13)
