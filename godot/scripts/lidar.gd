extends Node3D
## The cockpit view as the probe's sensors see it (a LiDAR): the world's shapes as points and lines on the dark, no
## sun, no shadows. The ground: points coloured by their height (shaders/lidar_ground.gdshader, laid on the cockpit's
## own surface instead of the land's picture); the trees: clouds of points on their crowns; the buildings: solid,
## their walls and roofs, the windows and the doors on them; the roads, tracks, paths and the railway drawn on the
## ground by its shader (their pieces listed per 40 m square, each fragment measuring its distance to them). Two styles: vivid (bright colours on the dark) and calm (muted greys, a relief map's shading, a haze far
## off: easier on the eyes for long). The trees and buildings are the painted-map diorama's own (tools/export_lidar.py: data/<name>/lidar.json
## and its files), kept on the graphics card as textures; the land is cut into chunks (CHUNK m squares), and only the
## chunks near the eye are drawn, each by a mesh shared by all chunks of its size that holds nothing but a count of
## vertices: the shaders read each vertex's tree or building from the textures (shaders/lidar_trees.gdshader,
## lidar_houses.gdshader). Far off, a chunk's trees are drawn fewer (its first ones: they are in a random order).
## Near the quadcopter, the trees it would hit drawn as white lines where they turn red (lidar_hulls.gdshader: each
## tree's own points joined, on its side towards the drone; its trunk as four lines up to its crown). Its data is read the first time the view is asked for: a flight may never ask
## (the trees' records are the scene's: trees.gd reads them as the scene opens, and they are not read again).

const LAYER := 4                                # its own layer (the third): drawn by the LiDAR's window alone
const TREE_POINTS := 24                         # points a tree, near
const TREES_REACH := Vector2(1100.0, 2000.0)    # m: the trees thin out and dim from here to there
const HOUSES_REACH := Vector2(800.0, 2600.0)    # m: the buildings dim from here to there
const TREE_STEP := 128                          # a chunk's trees drawn by a shared mesh for a multiple of so many
const HOUSE_STEP := 32
const HOUSE_CORNERS := 42                       # vertices a building (14 triangles: its walls and roof)
const WALKER_REACH := 130.0                    # m: BOT-1's trees' lines seen so far (fading from 70 %: the quad's reach
                                               # at a hover is some 64 m; Adrian, 18 Dec 2026: "farther than the quad's")
const QUAD_FAR := 160.0                        # m: the same for the quadcopter, nearer (Adrian, 20 Dec 2026: "it runs
                                               # rather jerkily... shall we bring the filled trees nearer?"); past it, points
const WALKER_FAR := 450.0                      # m: BOT-1's view: every tree so far round it drawn as lines and a solid
											   # crown (Adrian, 18 Dec 2026: "can we make the ones farther off look the
											   # same?"), by chunks as the points are; fading from 60 % (crowns), 70 % (lines)
const HULLS_MOST := 512                         # trees drawn as lines at most (the nearest)
const HULL_STEP := 32                           # (by a shared mesh for a multiple of so many)
const CROWN_VERTICES := 90                       # vertices a tree's filled crown (lidar_crowns.gdshader's PER)
const HULL_VERTICES := 108                      # vertices a tree's lines (lidar_hulls.gdshader's PER)
const HULL_EVERY := 4.0                         # m: the trees for them found again when the drone has moved so far
const HULL_SPARE := 10.0                        # m: and so much farther out than their lines reach
const EDGE := 100.0                             # m: a chunk's buildings and crowns reach this far past its sides
const Trees := preload("res://scripts/trees.gd")
const SKY := Color(0.012, 0.018, 0.03)         # vivid: the dark
const CALM_SKY := Color(0.07, 0.085, 0.11)      # calm: the sky over, paling to the haze at the horizon (linear light)
const CALM_HAZE := Color(0.16, 0.18, 0.21)

var ready_to_show := false                      # its lidar.json read
var loaded := false                             # its textures made
var calm := true                                # the style: calm, or vivid
var info := {}
var ground_material: ShaderMaterial             # for the cockpit's surface
var fine_material: ShaderMaterial               # for its ground at 2 m round the eye (lidar_fine.gdshader)
var trees_shown := 0                            # (for the trials: the chunks drawn now, their trees and buildings)
var houses_shown := 0
var chunks_shown := 0
var road_pieces := 0                            # the roads' pieces read (0: the data has none)
var vertices_shown := 0                         # (their shared meshes' vertices: what the graphics card runs through)
var hulls_shown := 0                            # the trees drawn as lines now
var scene_trees: RefCounted                     # the scene's trees (trees.gd): the cockpit gives them
var _dir := ""
var _heights: ImageTexture
var _h: PackedFloat32Array                      # the cockpit's surface: its corners' heights, rows from the north
var _ranges := {}                               # chunk -> the surface's lowest and highest under it (and round it)
var _surface := Vector3.ZERO                    # the surface's first corner (x0, y1) and step
var _surface_n := Vector2i.ZERO
var _tree_material: ShaderMaterial
var _house_material: ShaderMaterial
var _meshes := {}                               # [points or lines, vertices] -> its shared mesh
var _vertices := {}                             # a shared mesh -> its vertices
var _chunks := {}                               # chunk -> {trees: MeshInstance3D, houses: MeshInstance3D}
var _size := 500.0
var _cnx := 0
var _cny := 0
var _was := Vector3(INF, INF, INF)              # where the eye was when the chunks were last chosen
var _kept := {}                                 # file -> its bytes (the roads': road_at reads them)
var _hulls: MeshInstance3D                      # the trees' lines
var _hull_material: ShaderMaterial
var _crowns: MeshInstance3D                     # BOT-1's: the same trees' crowns filled (lidar_crowns.gdshader)
var _crown_material: ShaderMaterial
var _crown_chunks: ShaderMaterial               # the same two by chunks (BOT-1's view: all the trees round it)
var _line_chunks: ShaderMaterial
var walker_far := WALKER_FAR                    # (BOT-1's, or the quadcopter's QUAD_FAR)
var walker_view := false                        # BOT-1 walked, its LiDAR on: its trees by chunks
var crowns_shown := 0                           # the trees drawn so (counted)
var _hull_ids: Image                            # their trees' records (RGBA8, a tree a texel), and its texture
var _hull_tex: ImageTexture
var _hulls_at := Vector3(INF, INF, INF)         # where the drone was when they were found


## The data's description (data/<name>/lidar.json) and the cockpit's surface (its corners' heights, rows from the
## north: nx x ny, step m apart from x0, y1). False when the scene has no LiDAR data.
func setup(dir: String, heights: PackedFloat32Array, nx: int, ny: int, x0: float, y1: float, step: float) -> bool:
	_dir = dir
	var text := FileAccess.get_file_as_string(dir.path_join("lidar.json"))
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if not (data is Dictionary) or not data.has("chunk"):
		return false
	info = data
	_size = info.chunk.size
	_cnx = int(info.chunk.nx)
	_cny = int(info.chunk.ny)
	_h = heights
	_heights = ImageTexture.create_from_image(Image.create_from_data(nx, ny, false, Image.FORMAT_RF, heights.to_byte_array()))
	_surface = Vector3(x0, y1, step)
	_surface_n = Vector2i(nx, ny)
	visible = false
	ready_to_show = true
	return true


func _texture(file: String, format: Image.Format, w: int, h: int, keep := false) -> ImageTexture:   # a gzip file as a
	var bytes := FileAccess.get_file_as_bytes(_dir.path_join(file)).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var per: int = {Image.FORMAT_RG8: 2, Image.FORMAT_RGBA8: 4, Image.FORMAT_RGBAF: 16}[format]   # texture
	if bytes.size() != w * h * per:
		push_error("%s is not the size lidar.json says" % file)
		return null
	if keep:
		_kept[file] = bytes
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, format, bytes))


## Its textures made and its materials (the first time the view is asked for). False when its files are not right.
func load_data() -> bool:
	if loaded or not ready_to_show:
		return loaded
	var t := Time.get_ticks_msec()
	var trees := _scene_trees_texture()
	if trees == null:
		trees = _texture(info.trees.file, Image.FORMAT_RGBA8, int(info.trees.width), int(info.trees.rows))
	var houses := _texture(info.houses.file, Image.FORMAT_RGBA8, int(info.houses.width), int(info.houses.rows))
	var canopy := _texture(info.canopy.file, Image.FORMAT_RG8, int(info.canopy.nx), int(info.canopy.ny))
	if trees == null or houses == null or canopy == null:
		ready_to_show = false
		return false
	ground_material = ShaderMaterial.new()
	ground_material.shader = load("res://shaders/lidar_ground.gdshader")
	fine_material = ShaderMaterial.new()
	fine_material.shader = load("res://shaders/lidar_fine.gdshader")
	ground_param("canopy", canopy)
	ground_param("canopy_at", Vector4(_surface.x, _surface.y, 0.0, 0.0))
	ground_param("trees_reach", TREES_REACH)
	ground_param("sky", Vector3(SKY.r, SKY.g, SKY.b))
	ground_param("haze", Vector3(CALM_HAZE.r, CALM_HAZE.g, CALM_HAZE.b))
	ground_param("heights", _heights)
	ground_param("surface", _surface)
	ground_param("surface_n", _surface_n)
	_set_roads()
	_tree_material = _records_material("res://shaders/lidar_trees.gdshader", trees)
	_tree_material.set_shader_parameter("per_tree", TREE_POINTS)
	_tree_material.set_shader_parameter("reach", TREES_REACH)
	_house_material = _records_material("res://shaders/lidar_houses.gdshader", houses)
	_house_material.set_shader_parameter("reach", HOUSES_REACH)
	_hull_material = _records_material("res://shaders/lidar_hulls.gdshader", trees)
	_hull_ids = Image.create(HULLS_MOST, 1, false, Image.FORMAT_RGBA8)
	_hull_tex = ImageTexture.create_from_image(_hull_ids)
	_hull_material.set_shader_parameter("hull_ids", _hull_tex)
	_hulls = MeshInstance3D.new()
	_hulls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hulls.material_override = _hull_material
	_hulls.layers = LAYER
	_hulls.visible = false
	add_child(_hulls)
	_crown_material = _records_material("res://shaders/lidar_crowns.gdshader", trees)
	_crown_material.set_shader_parameter("hull_ids", _hull_tex)
	_crowns = MeshInstance3D.new()
	_crowns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crowns.material_override = _crown_material
	_crowns.layers = LAYER
	_crowns.visible = false
	add_child(_crowns)
	_crown_chunks = _crown_material.duplicate()
	_crown_chunks.set_shader_parameter("by_chunk", true)
	_line_chunks = _hull_material.duplicate()
	_line_chunks.set_shader_parameter("by_chunk", true)
	loaded = true
	set_calm(calm)
	print("the LiDAR view: %d trees, %d buildings, %d pieces of roads read (%d ms)" % [info.trees.count, info.houses.count,
			road_pieces, Time.get_ticks_msec() - t])
	return true


func _scene_trees_texture() -> ImageTexture:    # the trees' records the scene has read, as the texture (null: none)
	if scene_trees == null or scene_trees.count != int(info.trees.count):
		return null
	var w := int(info.trees.width)
	var h := int(info.trees.rows)
	var b: PackedByteArray = scene_trees.bytes()
	if b.size() != w * h * 4:
		return null
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b))


## The trees the quadcopter would hit drawn as lines where they turn red (on: it flies, among trees: at, the scene's
## x, y, z; speed, m/s): those whose crowns come as near it as obstacle() reaches 0.35 (the lines come in past 0.4)
## and a little more, and rise to 12 m under it or higher; the nearest HULLS_MOST of them. Found again when it has
## moved HULL_EVERY m (or its speed has changed: how far ahead the warning reaches), the lines' shader fading each
## line by itself.
func show_hulls(at: Vector3, speed: float, on: bool, walker := false) -> void:
	if _hulls == null:
		return
	_hull_material.set_shader_parameter("walker", Vector4(at.x, at.z + 1.0, -at.y, WALKER_REACH) if walker and on
			else Vector4.ZERO)
	_crown_material.set_shader_parameter("walker", Vector4(at.x, at.z + 1.0, -at.y, WALKER_REACH) if walker and on
			else Vector4.ZERO)
	if not on or scene_trees == null or not scene_trees.ready():
		_hulls.visible = false
		_crowns.visible = false
		hulls_shown = 0
		_hulls_at = Vector3(INF, INF, INF)
		return
	var reach := lerpf(maxf(25.0, 1.5 * speed), maxf(90.0, 5.0 * speed), 0.6)   # (lidar_common's OBSTACLE)
	if walker:                          # (BOT-1: all its trees round it, as far as it sees their lines)
		reach = WALKER_REACH - HULL_SPARE
	var key := Vector3(at.x, at.y, at.z + 10.0 * reach)     # (a change of speed: found again too)
	if key.distance_to(_hulls_at) < HULL_EVERY:
		return
	_hulls_at = key
	var found: Array[Vector2] = []      # their distances across and their records
	for id in scene_trees.near(at.x, at.y, reach + HULL_SPARE):
		var t: PackedFloat32Array = scene_trees.tree(id)
		if scene_trees.foot(id, t) + t[2] > at.z - 12.0:
			found.append(Vector2(Vector2(t[0] - at.x, t[1] - at.y).length() - t[3], id))
	if found.size() > HULLS_MOST:
		found.sort()
		found.resize(HULLS_MOST)
	var b := PackedByteArray()
	b.resize(HULLS_MOST * 4)
	for k in found.size():
		var id := int(found[k].y)
		b[k * 4] = id & 255
		b[k * 4 + 1] = (id >> 8) & 255
		b[k * 4 + 2] = (id >> 16) & 255
	_hull_ids.set_data(HULLS_MOST, 1, false, Image.FORMAT_RGBA8, b)
	_hull_tex.update(_hull_ids)
	hulls_shown = found.size()
	_hull_material.set_shader_parameter("hull_count", hulls_shown)
	_crown_material.set_shader_parameter("hull_count", hulls_shown)
	_hulls.visible = hulls_shown > 0
	_crowns.visible = walker and hulls_shown > 0      # (BOT-1's view only)
	if hulls_shown > 0:
		_hulls.mesh = _mesh(Mesh.PRIMITIVE_LINES, ceili(float(hulls_shown) / HULL_STEP) * HULL_STEP * HULL_VERTICES)
		var out := reach + HULL_SPARE + Trees.CROWN_MOST
		_hulls.custom_aabb = AABB(Vector3(at.x - out, at.z - 200.0, -at.y - out), Vector3(2.0 * out, 400.0, 2.0 * out))
		if walker:
			_crowns.mesh = _mesh(Mesh.PRIMITIVE_TRIANGLES, ceili(float(hulls_shown) / HULL_STEP) * HULL_STEP * CROWN_VERTICES)
			_crowns.custom_aabb = _hulls.custom_aabb


## BOT-1's view (on: walked, its LiDAR on; eye: its eye, the scene's): every tree round it as lines and a solid crown,
## by chunks; the chunks chosen again when it is turned on or off.
func set_walker(on: bool, eye: Vector3, far := WALKER_FAR) -> void:
	if not loaded:
		return
	if on != walker_view or far != walker_far:
		walker_view = on
		walker_far = far
		_was = Vector3(INF, INF, INF)
	if not on:
		return
	var w := Vector4(eye.x, eye.z, -eye.y, walker_far)
	_crown_chunks.set_shader_parameter("walker", w)
	_line_chunks.set_shader_parameter("walker", w)
	for c: Dictionary in _chunks.values():
		for key: String in ["crowns", "lines"]:
			if c[key] != null:
				(c[key].material_override as ShaderMaterial).set_shader_parameter("walker", w)


## A parameter of the ground's, on the whole surface's material and on the fine ground's.
func ground_param(param: String, value: Variant) -> void:
	ground_material.set_shader_parameter(param, value)
	fine_material.set_shader_parameter(param, value)


func _set_roads() -> void:             # the roads' squares and pieces (when the data has them: else none drawn)
	var r: Dictionary = info.get("roads", {})
	var cells := _texture(r.cells, Image.FORMAT_RGBA8, int(r.nx), int(r.ny), true) if r.has("cells") else null
	var parts := _texture(r.parts, Image.FORMAT_RGBAF, int(r.width), int(r.rows), true) if r.has("parts") else null
	if cells == null or parts == null:
		ground_param("road_at", Vector4(0.0, 0.0, 40.0, 0.0))
		return
	ground_param("road_cells", cells)
	ground_param("road_parts", parts)
	ground_param("road_at", Vector4(r.x0, r.y1, r.cell, 1.0))
	ground_param("road_n", Vector2i(int(r.nx), int(r.ny)))
	ground_param("road_half", PackedFloat32Array(r.half))
	ground_param("road_margin", float(r.margin))
	road_pieces = int(r.count)


## The roads as read, for what walks them (people.gd): [lidar.json's roads, its squares' bytes, its pieces'];
## empty: the data has none.
func roads() -> Array:
	if road_pieces == 0:
		return []
	var r: Dictionary = info.roads
	return [r, _kept[r.cells], _kept[r.parts]]


## The road under a place (x east, y north), as the ground's shader finds it: its kind (lidar.json's roads.kinds'
## index, plus 8 when unpaved; the one the place is most inside of), or -1 where there is none.
func road_at(x: float, y: float) -> int:
	var r: Dictionary = info.get("roads", {})
	if road_pieces == 0:
		return -1
	var cells: PackedByteArray = _kept[r.cells]
	var parts: PackedByteArray = _kept[r.parts]
	var cell: float = r.cell
	var j := floori((x - r.x0) / cell)
	var i := floori((r.y1 - y) / cell)
	if j < 0 or i < 0 or j >= int(r.nx) or i >= int(r.ny):
		return -1
	var o := (i * int(r.nx) + j) * 4
	var first_part := cells[o] + cells[o + 1] * 256 + cells[o + 2] * 65536
	var p := Vector2(x - (r.x0 + j * cell) + 64.0, y - (r.y1 - (i + 1) * cell) + 64.0)
	var best := -1
	var most := 0.0
	for k in cells[o + 3]:
		var b := (first_part + k) * 16
		var e := Vector4(parts.decode_float(b), parts.decode_float(b + 4), parts.decode_float(b + 8), parts.decode_float(b + 12))
		var code := floorf(e.x / 256.0)
		var a := Vector2(e.x - 256.0 * code, e.y - 256.0 * floorf(e.y / 256.0))
		var d := Geometry2D.get_closest_point_to_segment(p, a, Vector2(e.z, e.w)).distance_to(p)
		var inside: float = float(r.half[int(code) & 7]) - d
		if inside >= 0.0 and inside > most or best < 0 and inside >= 0.0:
			best = int(code)
			most = inside
	return best


## The ground's material told where its canopy lies (the ground's grid) and the heights its colours span.
func set_ground(g_x0: float, g_y1: float, cell: float, low: float, high: float) -> void:
	ground_param("canopy_at", Vector4(g_x0, g_y1, cell, 0.0))
	ground_param("canopy_n", Vector2(info.canopy.nx, info.canopy.ny))
	ground_param("elevation", Vector2(low, high))


func _records_material(path: String, records: ImageTexture) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("records", records)
	m.set_shader_parameter("frame", Vector3(info.x0, info.y1, info.unit))
	m.set_shader_parameter("heights", _heights)
	m.set_shader_parameter("surface", _surface)
	m.set_shader_parameter("surface_n", _surface_n)
	return m


## The style: calm (muted, easy on the eyes) or vivid.
func set_calm(on: bool) -> void:
	calm = on
	if not loaded:
		return
	var materials: Array[ShaderMaterial] = [ground_material, fine_material, _tree_material, _house_material,
			_hull_material]
	for c: Dictionary in _chunks.values():
		for m: Variant in c.values():
			if m != null:
				materials.append(m.material_override)
	for m in materials:
		m.set_shader_parameter("calm", 1.0 if on else 0.0)


## The view's resolution: its points a little larger in a larger view (h: its height in pixels).
func set_resolution(h: float) -> void:
	if loaded:
		_tree_material.set_shader_parameter("point_px", clampf(h / 420.0, 1.0, 3.0))
		for c: Dictionary in _chunks.values():
			if c.trees != null:
				c.trees.material_override.set_shader_parameter("point_px", clampf(h / 420.0, 1.0, 3.0))


func _mesh(kind: Mesh.PrimitiveType, vertices: int) -> ArrayMesh:   # a mesh of so many vertices, nothing in them
	var key := [kind, vertices]
	if not _meshes.has(key):
		var v := PackedVector3Array()
		v.resize(vertices)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(kind, arrays)
		_meshes[key] = m
		_vertices[m] = vertices
	return _meshes[key]


func _share(d: float) -> float:         # the share of a chunk's trees drawn this far off (as the shader thins them)
	return 1.0 - 0.8 * smoothstep(0.5 * TREES_REACH.x, TREES_REACH.y, d)


## The surface's lowest and highest corners under a chunk and EDGE round it: the shaders stand every tree and
## building on that surface.
func _surface_range(c: int, i: int, j: int) -> Vector2:
	if _ranges.has(c):
		return _ranges[c]
	var x0: float = info.x0 + j * _size - EDGE
	var top: float = info.y1 - i * _size + EDGE
	var step := _surface.z
	var ca := clampi(floori((x0 - _surface.x) / step), 0, _surface_n.x - 1)
	var cb := clampi(ceili((x0 + _size + 2.0 * EDGE - _surface.x) / step), 0, _surface_n.x - 1)
	var ra := clampi(floori((_surface.y - top) / step), 0, _surface_n.y - 1)
	var rb := clampi(ceili((_surface.y - top + _size + 2.0 * EDGE) / step), 0, _surface_n.y - 1)
	var lo := INF
	var hi := -INF
	for r in range(ra, rb + 1):
		for col in range(ca, cb + 1):
			var z := _h[r * _surface_n.x + col]
			lo = minf(lo, z)
			hi = maxf(hi, z)
	_ranges[c] = Vector2(lo, hi)
	return _ranges[c]


## The chunks near the eye (the scene's x east, y north, z up) drawn, the far ones dropped (when it has moved).
## A chunk's box (what the engine culls by) spans the surface under it up to as far as its things rise: the data's
## own heights are the diorama's, on another level (some 330 m under the scene's), so only their spread is taken.
func update(eye: Vector3) -> void:
	if not visible or not loaded or eye.distance_to(_was) < 40.0:
		return
	_was = eye
	var want := {}
	var reach := HOUSES_REACH.y + _size
	var j0 := maxi(0, floori((eye.x - reach - info.x0) / _size))
	var j1 := mini(_cnx - 1, floori((eye.x + reach - info.x0) / _size))
	var i0 := maxi(0, floori((info.y1 - eye.y - reach) / _size))
	var i1 := mini(_cny - 1, floori((info.y1 - eye.y + reach) / _size))
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var c := i * _cnx + j
			var z: Array = info.chunk.z[c]
			if z[0] == z[1]:
				continue                # nothing in it
			var x0: float = info.x0 + j * _size
			var y1: float = info.y1 - i * _size
			var dx := maxf(0.0, maxf(x0 - eye.x, eye.x - x0 - _size))
			var dy := maxf(0.0, maxf(eye.y - y1, y1 - _size - eye.y))
			var s := _surface_range(c, i, j)
			var low := s.x - 5.0
			var high := s.y + float(z[1] - z[0])     # (the spread: the tallest thing and the ground under it, and more)
			var dz := maxf(0.0, maxf(low - eye.z, eye.z - high))
			var d := sqrt(dx * dx + dy * dy + dz * dz)   # the chunk's nearest point
			var t: Array = info.chunk.trees[c]
			var h: Array = info.chunk.houses[c]
			var trees := mini(t[1], ceili(t[1] * _share(d)) + 1) if d < TREES_REACH.y and t[1] > 0 else 0
			var houses: int = h[1] if d < HOUSES_REACH.y and h[1] > 0 else 0
			var whole: int = t[1] if walker_view and d < walker_far and t[1] > 0 else 0
			if trees > 0 or houses > 0 or whole > 0:
				want[c] = [trees, houses, x0, y1, Vector2(low, high), whole]
	for c: int in _chunks.keys():
		if not want.has(c):
			for m: Variant in _chunks[c].values():
				if m != null:
					m.queue_free()
			_chunks.erase(c)
	trees_shown = 0
	houses_shown = 0
	crowns_shown = 0
	vertices_shown = 0
	for c: int in want:
		var w: Array = want[c]
		if not _chunks.has(c):
			_chunks[c] = {trees = null, houses = null, crowns = null, lines = null}
		var box := AABB(Vector3(w[2] - EDGE, w[4].x, -w[3] - EDGE), Vector3(_size + 2.0 * EDGE, w[4].y - w[4].x, _size + 2.0 * EDGE))
		_chunks[c].trees = _drawn(_chunks[c].trees, w[0], TREE_STEP, TREE_POINTS, Mesh.PRIMITIVE_POINTS,
				_tree_material, info.chunk.trees[c], box)
		_chunks[c].houses = _drawn(_chunks[c].houses, w[1], HOUSE_STEP, HOUSE_CORNERS, Mesh.PRIMITIVE_TRIANGLES,
				_house_material, info.chunk.houses[c], box)
		_chunks[c].crowns = _drawn(_chunks[c].crowns, w[5], TREE_STEP, CROWN_VERTICES, Mesh.PRIMITIVE_TRIANGLES,
				_crown_chunks, info.chunk.trees[c], box)
		_chunks[c].lines = _drawn(_chunks[c].lines, w[5], TREE_STEP, HULL_VERTICES, Mesh.PRIMITIVE_LINES,
				_line_chunks, info.chunk.trees[c], box)
		crowns_shown += w[5]
		trees_shown += w[0]
		houses_shown += w[1]
		for m: Variant in _chunks[c].values():
			if m != null:
				vertices_shown += _vertices[m.mesh]
	chunks_shown = _chunks.size()


## A chunk's trees or buildings: n of them drawn (0: none), by the shared mesh for the multiple of step over n.
func _drawn(m: MeshInstance3D, n: int, step: int, per: int, kind: Mesh.PrimitiveType, template: ShaderMaterial,
		part: Array, box: AABB) -> MeshInstance3D:
	if n == 0:
		if m != null:
			m.queue_free()
		return null
	var mesh := _mesh(kind, ceili(float(n) / step) * step * per)
	if m == null:
		m = MeshInstance3D.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = box
		m.layers = LAYER
		var mat: ShaderMaterial = template.duplicate()
		mat.set_shader_parameter("first", int(part[0]))
		mat.set_shader_parameter("count", int(part[1]))
		m.material_override = mat
		add_child(m)
	if m.mesh != mesh:
		m.mesh = mesh
	return m
