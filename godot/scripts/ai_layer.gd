extends Node2D
## The Corporation's AI and its products (Adrian, 13 Dec 2026: "the radar does a scan and we get a coarse picture;
## from the menu we can compute, with the help of the corporation's AI, different outputs that then stay in the
## game"): a menu on the map (CORPORATE AI · ANALYSIS) where products are ordered from the radar's picture. Each takes
## time to compute (more the more ground is scanned), then it is drawn as a layer of its own over the map, only over
## the ground scanned when it was computed (a copy of the radar's mask), and stays (between games too). Computed again
## later, it covers what has been scanned since. The data they are made of comes from the map tool
## (tools/harta/products.py, harta\products\: "Prepare the data").
## - Roads and railways ("da, fa drumurile si caile ferate ca strat AI"): Overture Maps' main roads and railways
##   (OpenStreetMap's). The AI is not perfect: it misses some (KINDS' miss: by class, the same ones every time), and
##   says how sure it is. Drawn here, on the screen's pixels (crisp at every zoom), clipped by ai_lines.gdshader.
## - Contours ("fa curbele de nivel ca produs AI"): every 50 m, the major ones every 250 m, from Copernicus GLO-30
##   (the heights a radar measures by interferometry, InSAR). Drawn on the map's own frame (a node in its world: one
##   list of lines a level, 1 px whatever the zoom), the minor ones only when near enough to read them; clipped by
##   ai_contours.gdshader.
## - Water ("fa apa ca produs AI"): the lakes and reservoirs (filled, on the map's frame), the rivers and the streams
##   (lines on the screen's pixels), from Overture Maps' water (OpenStreetMap's). Smooth water is black to a radar, so
##   the lakes and rivers are sure; the streams are worked out from the relief (DESIGN.md), and the AI misses more.
## - Forest ("fa padurea ca produs AI"): forest against open ground, the radar's own distinction (DESIGN.md), as the
##   map tool's forest tiles (harta\tiles\forest\: ESA WorldCover's tree cover laid on the fixed grid by the same
##   camera as the radar, the slopes hidden behind ridges hidden too), tinted green over the radar, on the map's frame.
## - Buildings ("fa cladirile ca produs AI"): their outlines, from Overture Maps' buildings (OpenStreetMap's, and the
##   ones Microsoft and others found by machine learning), filled on the map's frame (one mesh), each laid at its
##   ground's height; those behind a ridge from the radar left out. The AI misses the small ones more (BUILDING_MISS:
##   a radar pixel is 10 m; sheds and huts are a pixel or two), the same ones every time.
## - Settlements ("fa satele ca produs AI"): the built-up areas (the map tool's tiles, laid as the forest's: worked
##   out from the buildings, where they cover enough of the ground) as a faint fill with a fine edge on the map's
##   frame, and the towns', villages' and hamlets' names (OpenStreetMap's: the old registry the AI matches them to) on
##   the screen's pixels, the smaller ones only nearer, none over another.

const RadarLayer := preload("res://scripts/radar_layer.gd")

const KINDS := {                        # each road class: its colour, its width (screen px), the share the AI misses
	motorway = {c = Color(1.0, 0.72, 0.28), w = 3.2, miss = 0.0},
	trunk = {c = Color(1.0, 0.72, 0.28), w = 2.6, miss = 0.02},
	primary = {c = Color(1.0, 0.80, 0.42), w = 2.0, miss = 0.04},
	secondary = {c = Color(1.0, 0.86, 0.58), w = 1.4, miss = 0.10},
	rail = {c = Color(0.92, 0.95, 1.0), w = 1.8, miss = 0.03},
}
const CASING := Color(0.0, 0.0, 0.0, 0.65)
const WATERS := {                       # each kind of water line: its colour, its width (screen px), the AI's misses
	river = {c = Color(0.40, 0.70, 1.0), w = 2.2, miss = 0.03},
	stream = {c = Color(0.45, 0.72, 1.0, 0.85), w = 1.1, miss = 0.18},
}
const FOREST := Color(0.30, 0.78, 0.36, 0.42)   # the forest's tint over the radar
const BUILDING := Color(1.0, 0.36, 0.30, 0.92)   # a building's fill
const BUILDING_MISS := [[40.0, 0.65], [100.0, 0.25], [300.0, 0.08], [INF, 0.02]]   # (under m2: the share missed)
const PLACE := {                       # each class of place: its letters' size, from what zoom it is named, capitals
	city = {size = 19, at = 0.0, caps = true}, town = {size = 16, at = 0.0, caps = true},
	village = {size = 13, at = 0.0, caps = false}, hamlet = {size = 12, at = 0.12, caps = false}}
const PLACE_INK := Color(0.93, 0.86, 1.0, 1.0)     # (lilac: not the roads' amber, the contours' orange)
const LAKE := Color(0.20, 0.48, 0.95, 0.75)
const LAKE_EDGE := Color(0.55, 0.80, 1.0, 0.95)
const CONTOUR := Color(0.86, 0.52, 0.36, 0.5)        # a contour
const CONTOUR_MAJOR := Color(0.95, 0.62, 0.44, 0.95) # a major one (every 250 m)
const MINOR_AT := 0.12                  # screen px for one of the map's: the minor contours shown from here on
const BASE_S := 6.0                     # s: a product computed at least so long
const PER_SCANNED := 40.0               # s more for the whole land scanned
const PANEL_W := 260.0

var map: Control                        # rts_map.gd
var radar: RadarLayer
var products: Array[Dictionary] = []    # each: id, title, ok, why, state (none / computing / done), progress, total,
                                        # cover (its Image), cover_tex, shown, keep (its file), its menu's controls
var roads: Dictionary                   # (the products by name)
var contours: Dictionary
var water: Dictionary
var wlines: Array[Dictionary] = []      # the water's lines: each k (river, stream), pts, box, kept (as the roads')
var wareas: Array[PackedVector2Array] = []   # its lakes: each the outer ring (the map's px)
var wconfidence := {}                   # river / stream: the AI's % for them
var _water_lines: Node2D                # the rivers and streams, on the screen's pixels
var forest: Dictionary
var ftiles: Array[Dictionary] = []      # the forest's tiles: each tex, rect (the map's px)
var _forest: Node2D                     # drawn on the map's frame, under the water and the contours
var _water_areas: Node2D                # the lakes, on the map's frame
var buildings: Dictionary
var bcount := {found = 0, missed = 0, hidden = 0}   # the buildings over the scene: found, missed, behind ridges
var _buildings: MeshInstance2D          # all of them in one mesh, on the map's frame
var settlements: Dictionary
var stiles: Array[Dictionary] = []      # the built-up areas' tiles: each tex, rect (the map's px)
var places: Array[Dictionary] = []      # the named places: each c (class), n (name), at (the map's px), pop
var _settled: Node2D                    # the built-up areas, on the map's frame
var _names: Node2D                      # the places' names, on the screen's pixels
var lines: Array[Dictionary] = []       # the roads: each k (class), pts (the map's px), box (the map's px), kept
var confidence := {}                    # road / rail: the AI's own % for them
var levels: Array[Dictionary] = []      # the contours: each z, major, pts (the map's px: pairs, a segment each)
var _major: Node2D                      # the contours drawn on the map's frame: the major ones, the others
var _minor: Node2D
var _panel: PanelContainer
var _scene_dir := ""


## Reads the products' data and lays them on the map (map: rts_map.gd, its scene and frame set, the radar laid).
func setup(a_map: Control, dir: String, keep: bool) -> void:
	map = a_map
	radar = map.radar
	_scene_dir = dir
	var name := dir.trim_suffix("/").get_file()
	roads = _product("roads", "ROADS · RAILWAYS", "user://ai_roads_%s.png" % name if keep else "")
	contours = _product("contours", "CONTOURS (50 m)", "user://ai_contours_%s.png" % name if keep else "")
	water = _product("water", "WATER (lakes, rivers, streams)", "user://ai_water_%s.png" % name if keep else "")
	forest = _product("forest", "FOREST (from open ground)", "user://ai_forest_%s.png" % name if keep else "")
	buildings = _product("buildings", "BUILDINGS (outlines)", "user://ai_buildings_%s.png" % name if keep else "")
	settlements = _product("settlements", "SETTLEMENTS (built-up areas, names)",
			"user://ai_settlements_%s.png" % name if keep else "")
	material = _clip("res://shaders/ai_lines.gdshader", roads)
	_forest = Node2D.new()
	_forest.material = _clip("res://shaders/ai_forest.gdshader", forest)
	_forest.visible = false
	_forest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_forest.draw.connect(_draw_forest)
	map.world.add_child(_forest)
	_settled = Node2D.new()
	_settled.material = _clip("res://shaders/ai_settlements.gdshader", settlements)
	_settled.visible = false
	_settled.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_settled.draw.connect(func() -> void:
		for t in stiles:
			_settled.draw_texture_rect(t.tex, t.rect, false))
	map.world.add_child(_settled)
	_water_areas = Node2D.new()             # (in the map's world, under the contours)
	_water_areas.material = _clip("res://shaders/ai_contours.gdshader", water)
	_water_areas.visible = false
	_water_areas.draw.connect(_draw_lakes)
	map.world.add_child(_water_areas)
	_buildings = MeshInstance2D.new()       # (over the lakes, under the contours)
	_buildings.material = _clip("res://shaders/ai_contours.gdshader", buildings)
	_buildings.visible = false
	map.world.add_child(_buildings)
	_water_lines = Node2D.new()             # (on the screen, under the roads)
	_water_lines.material = _clip("res://shaders/ai_lines.gdshader", water)
	_water_lines.visible = false
	_water_lines.draw.connect(_draw_water_lines)
	map.add_child(_water_lines)
	map.move_child(_water_lines, get_index())
	_names = Node2D.new()                   # (on the screen, over the roads)
	_names.visible = false
	_names.draw.connect(_draw_names)
	map.add_child(_names)
	map.move_child(_names, get_index() + 1)
	_major = Node2D.new()
	_minor = Node2D.new()
	var cm := _clip("res://shaders/ai_contours.gdshader", contours)
	for n: Node2D in [_minor, _major]:
		n.material = cm
		n.visible = false
		map.world.add_child(n)          # (over the radar: in the map's own frame)
	_minor.draw.connect(_draw_contours.bind(false))
	_major.draw.connect(_draw_contours.bind(true))
	_make_panel()
	if radar == null or not radar.ok:
		for p in products:
			p.why = "no radar to compute from"
		_refresh_panel()
		return
	_read_roads()
	_read_contours()
	_read_water()
	_read_forest()
	_read_buildings()
	_read_settlements()
	for p in products:
		_start_cover(p)
	_refresh_panel()


func _product(id: String, title: String, keep: String) -> Dictionary:
	var p := {id = id, title = title, ok = false, why = "", state = "none", progress = 0.0, total = 0.0, cover = null,
			cover_tex = ImageTexture.new(), shown = true, keep = keep, ui = {}}
	products.append(p)
	return p


func _clip(shader: String, p: Dictionary) -> ShaderMaterial:   # a product's material: shown over its ground only
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("cover", p.cover_tex)
	return m


func _start_cover(p: Dictionary) -> void:   # what the product covers: nothing yet, or what it covered last time
	var img := Image.create(radar.seen.get_width(), radar.seen.get_height(), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	if p.ok and p.keep != "" and FileAccess.file_exists(p.keep):
		var old := Image.load_from_file(ProjectSettings.globalize_path(p.keep))
		if old != null and old.get_size() == img.get_size():
			old.convert(Image.FORMAT_RGBA8)
			img = old
			p.state = "done"
	p.cover = img
	(p.cover_tex as ImageTexture).set_image(img)
	var b: Rect2 = radar.seen_at
	var at := Vector4(b.position.x, b.position.y, b.size.x, b.size.y)
	for m: ShaderMaterial in [material, _major.material, _water_areas.material, _water_lines.material,
			_forest.material, _buildings.material, _settled.material]:
		m.set_shader_parameter("cover_at", at)


func _read_roads() -> void:
	var path := RadarLayer.harta_root().path_join("products/roads_rails.json")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var sj: Variant = JSON.parse_string(FileAccess.get_file_as_string(_scene_dir.path_join("scene.json")))
	if not (doc is Dictionary) or not doc.has("lines") or not (sj is Dictionary):
		roads.why = "no data: harta.bat, \"Prepare the data\""
		return
	var lat0 := float(sj.origin[0])
	var lon0 := float(sj.origin[1])
	var kx := RadarLayer.kx(lat0)
	var ky := RadarLayer.ky(lat0)
	var bounds: Rect2 = radar.seen_at
	var counts := {}
	var missed := {}
	var n := 0
	for l: Dictionary in doc.lines:
		var k: String = l.k
		if not KINDS.has(k):
			continue
		var p: Array = l.p
		var pts := PackedVector2Array()
		for i in range(0, p.size() - 1, 2):
			var x := (float(p[i]) - lon0) * kx
			var y := (float(p[i + 1]) - lat0) * ky
			pts.append(map.map_px(x, y, map.scene.ground_at(x, y)))
		if pts.size() < 2:
			continue
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		if not box.intersects(bounds):
			continue
		n += 1
		var group := "rail" if k == "rail" else "road"
		var kept := _hash(n) >= float(KINDS[k].miss)       # (the AI's misses: the same lines every time)
		counts[group] = int(counts.get(group, 0)) + 1
		if not kept:
			missed[group] = int(missed.get(group, 0)) + 1
		lines.append({k = k, pts = pts, box = box.grow(4.0), kept = kept})
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:   # (the larger drawn over the smaller)
		return float(KINDS[a.k].w) < float(KINDS[b.k].w))
	for g: String in counts:
		confidence[g] = roundi(100.0 * (1.0 - float(missed.get(g, 0)) / float(counts[g])) - 2.0)
	roads.ok = not lines.is_empty()
	if not roads.ok:
		roads.why = "no roads or railways over this scene"


## The contours: the map tool's segments (the grid's local metres) to the map's frame, a level at a time (its
## height fixes where each lies: the camera's tilt), each level one list of points read straight from the file.
func _read_contours() -> void:
	var root := RadarLayer.harta_root().path_join("products")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("contours.json"))) \
			if FileAccess.file_exists(root.path_join("contours.json")) else null
	var data := FileAccess.get_file_as_bytes(root.path_join("contours.bin")) \
			if FileAccess.file_exists(root.path_join("contours.bin")) else PackedByteArray()
	if not (doc is Dictionary) or not doc.has("levels") or data.size() != int(doc.segments) * 16:
		contours.why = "no data: harta.bat, \"Prepare the data\""
		return
	var info: Dictionary = map.info
	var mpp := float(info.mpp)
	var sp := sin(deg_to_rad(float(info.pitch)))
	var cp := cos(deg_to_rad(float(info.pitch)))
	var top := float(info.v0) + float(info.size) * sp
	for lv: Dictionary in doc.levels:
		var z := float(lv.z)
		var count := int(lv.count) * 2              # (points: two a segment)
		var head := PackedByteArray()
		head.resize(8)
		head.encode_u32(0, TYPE_PACKED_VECTOR2_ARRAY)
		head.encode_u32(4, count)
		var pts: Variant = bytes_to_var(head + data.slice(int(lv.start) * 16, (int(lv.start) + int(lv.count)) * 16))
		if not (pts is PackedVector2Array):
			contours.why = "the contours' data could not be read"
			levels.clear()
			return
		var xf := Transform2D(Vector2(1.0 / (radar.sx * mpp), 0.0), Vector2(0.0, -sp / mpp),
				Vector2(-(radar.ox / radar.sx + float(info.u0)) / mpp, (top + radar.oy * sp - z * cp) / mpp))
		var on := xf * (pts as PackedVector2Array)
		levels.append({z = z, major = bool(lv.major), pts = on})
	contours.ok = not levels.is_empty()
	if not contours.ok:
		contours.why = "no contours over this scene"


## The water: its lines as the roads' (the scene's metres from longitude and latitude, laid on the ground), its lakes
## as their outer rings (the holes, islands, left out).
func _read_water() -> void:
	var path := RadarLayer.harta_root().path_join("products/water.json")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var sj: Variant = JSON.parse_string(FileAccess.get_file_as_string(_scene_dir.path_join("scene.json")))
	if not (doc is Dictionary) or not doc.has("lines") or not (sj is Dictionary):
		water.why = "no data: harta.bat, \"Prepare the data\""
		return
	var lat0 := float(sj.origin[0])
	var lon0 := float(sj.origin[1])
	var kx := RadarLayer.kx(lat0)
	var ky := RadarLayer.ky(lat0)
	var bounds: Rect2 = radar.seen_at
	var to_px := func(p: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, p.size() - 1, 2):
			var x := (float(p[i]) - lon0) * kx
			var y := (float(p[i + 1]) - lat0) * ky
			out.append(map.map_px(x, y, map.scene.ground_at(x, y)))
		return out
	var counts := {}
	var missed := {}
	var n := 0
	for l: Dictionary in doc.lines:
		var k: String = l.k
		if not WATERS.has(k):
			continue
		var pts: PackedVector2Array = to_px.call(l.p)
		if pts.size() < 2:
			continue
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			box = box.expand(q)
		if not box.intersects(bounds):
			continue
		n += 1
		var kept := _hash(n + 100000) >= float(WATERS[k].miss)
		counts[k] = int(counts.get(k, 0)) + 1
		if not kept:
			missed[k] = int(missed.get(k, 0)) + 1
		wlines.append({k = k, pts = pts, box = box.grow(4.0), kept = kept})
	wlines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(WATERS[a.k].w) < float(WATERS[b.k].w))
	for k: String in counts:
		wconfidence[k] = roundi(100.0 * (1.0 - float(missed.get(k, 0)) / float(counts[k])) - 2.0)
	for a: Dictionary in doc.get("areas", []):
		var ring: PackedVector2Array = to_px.call(a.r[0])
		if ring.size() >= 3 and Rect2(ring[0], Vector2.ZERO).grow(5000.0).intersects(bounds):
			wareas.append(ring)
	water.ok = not wlines.is_empty() or not wareas.is_empty()
	if not water.ok:
		water.why = "no water over this scene"


## The forest's tiles: the newest version's, those over the land.
func _read_forest() -> void:
	ftiles = _read_tiles("forest", true)
	forest.ok = not ftiles.is_empty()
	if not forest.ok:
		forest.why = "no data: harta.bat, \"Prepare the data\""


## A product's tiles (the map tool's tiles/<what>/: the newest version's, those over the land).
func _read_tiles(what: String, mipmaps: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var root := RadarLayer.harta_root().path_join("tiles").path_join(what)
	var best := -1
	if DirAccess.dir_exists_absolute(root):
		for v in DirAccess.get_directories_at(root):
			if v.begins_with("v") and v.substr(1).is_valid_int():
				best = maxi(best, int(v.substr(1)))
	if best < 0:
		return out
	var vdir := root.path_join("v%d" % best)
	for size_name in DirAccess.get_directories_at(vdir):
		var t_m := float(size_name.get_slice("km_", 0)) * 1000.0
		var dir := vdir.path_join(size_name)
		for f in DirAccess.get_files_at(dir):
			if f.length() != 11 or not f.ends_with(".png") or f[3] != "-":
				continue
			var rect := radar.tile_rect(int(f.substr(0, 3)), int(f.substr(4, 3)), t_m, map.info)
			if not rect.intersects(radar.seen_at):
				continue
			var img := Image.load_from_file(dir.path_join(f))
			if img == null or img.is_empty():
				continue
			if mipmaps:
				img.generate_mipmaps()
			out.append({tex = ImageTexture.create_from_image(img), rect = rect})
		break                               # (one size)
	return out


## The settlements: their tiles, and the places' names over the scene's land (laid at their ground's height; those
## behind a ridge from the radar left out).
func _read_settlements() -> void:
	stiles = _read_tiles("settlements", false)
	var path := RadarLayer.harta_root().path_join("products/settlements.json")
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var sj: Variant = JSON.parse_string(FileAccess.get_file_as_string(_scene_dir.path_join("scene.json")))
	if stiles.is_empty() or not (doc is Dictionary) or not doc.has("places") or not (sj is Dictionary):
		settlements.why = "no data: harta.bat, \"Prepare the data\""
		return
	var lat0 := float(sj.origin[0])
	var lon0 := float(sj.origin[1])
	var kx := RadarLayer.kx(lat0)
	var ky := RadarLayer.ky(lat0)
	var bounds: Rect2 = radar.seen_at
	for p: Dictionary in doc.places:
		if not PLACE.has(p.c) or float(p.hidden) > 0.0:
			continue
		var x := (float(p.p[0]) - lon0) * kx
		var y := (float(p.p[1]) - lat0) * ky
		var at: Vector2 = map.map_px(x, y, float(p.z))
		if bounds.has_point(at):
			places.append({c = p.c, n = p.n, at = at, pop = int(p.pop) if p.pop != null else 0})
	var order := PLACE.keys()
	places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return order.find(a.c) < order.find(b.c) or (a.c == b.c and a.pop > b.pop))
	settlements.ok = true


## The buildings: those over the scene's land, laid at their ground's height (the map tool's: the radar's own
## heights), filled; those behind a ridge left out, and those the AI misses (BUILDING_MISS).
func _read_buildings() -> void:
	var root := RadarLayer.harta_root().path_join("products")
	var t0 := Time.get_ticks_msec()
	var data := FileAccess.get_file_as_bytes(root.path_join("buildings.bin")) \
			if FileAccess.file_exists(root.path_join("buildings.bin")) else PackedByteArray()
	if data.size() < 8:
		buildings.why = "no data: harta.bat, \"Prepare the data\""
		return
	var nb := data.decode_s32(0)
	var npts := data.decode_s32(4)
	if data.size() != 8 + nb * 16 + npts * 8:
		buildings.why = "the buildings' data could not be read"
		return
	var counts := data.slice(8, 8 + nb * 4).to_int32_array()
	var area := data.slice(8 + nb * 4, 8 + nb * 8).to_float32_array()
	var ground := data.slice(8 + nb * 8, 8 + nb * 12).to_float32_array()
	var hidden := data.slice(8 + nb * 12, 8 + nb * 16).to_float32_array()
	var head := PackedByteArray()
	head.resize(8)
	head.encode_u32(0, TYPE_PACKED_VECTOR2_ARRAY)
	head.encode_u32(4, npts)
	var pts: Variant = bytes_to_var(head + data.slice(8 + nb * 16))
	if not (pts is PackedVector2Array):
		buildings.why = "the buildings' data could not be read"
		return
	var info: Dictionary = map.info
	var mpp := float(info.mpp)
	var sp := sin(deg_to_rad(float(info.pitch)))
	var cp := cos(deg_to_rad(float(info.pitch)))
	var top := float(info.v0) + float(info.size) * sp
	var xf := Transform2D(Vector2(1.0 / (radar.sx * mpp), 0.0), Vector2(0.0, -sp / mpp),
			Vector2(-(radar.ox / radar.sx + float(info.u0)) / mpp, (top + radar.oy * sp) / mpp))
	var bounds: Rect2 = radar.seen_at
	var verts := PackedVector2Array()
	var idx := PackedInt32Array()
	var at := 0
	for b in nb:
		var n := counts[b]
		var p0: Vector2 = xf * (pts as PackedVector2Array)[at]
		var dz := Vector2(0.0, -ground[b] * cp / mpp)
		if not bounds.has_point(p0 + dz):
			at += n
			continue
		if hidden[b] > 0.0:
			bcount.hidden += 1
			at += n
			continue
		var miss := 0.0
		for m: Array in BUILDING_MISS:
			if area[b] < float(m[0]):
				miss = float(m[1])
				break
		if _hash(b * 7 + 3) < miss:
			bcount.missed += 1
			at += n
			continue
		var ring: PackedVector2Array = xf * (pts as PackedVector2Array).slice(at, at + n)
		at += n
		for i in n:
			ring[i] += dz
		var tri := Geometry2D.triangulate_polygon(ring)
		if tri.is_empty():
			continue
		var base := verts.size()
		verts.append_array(ring)
		for t in tri:
			idx.append(base + t)
		bcount.found += 1
	buildings.ok = bcount.found > 0
	if not buildings.ok:
		buildings.why = "no buildings over this scene"
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(BUILDING)
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_buildings.mesh = mesh
	print("the AI's buildings: %d over the scene, %d missed, %d behind ridges (%d ms)" % [bcount.found, bcount.missed,
			bcount.hidden, Time.get_ticks_msec() - t0])


static func _hash(n: int) -> float:     # 0 to 1, fixed for a line
	var h := (n * 2654435761) & 0xffffffff
	h = ((h ^ (h >> 15)) * 2246822519) & 0xffffffff
	return float(h ^ (h >> 13)) / 4294967296.0


func scanned_share() -> float:          # how much of the land the radar has scanned (0 to 1)
	var small := radar.seen.duplicate() as Image
	small.resize(64, 64, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for j in 64:
		for i in 64:
			sum += small.get_pixel(i, j).r
	return sum / 4096.0


## A product ordered: it computes for a while, then covers the ground scanned now.
func compute(p: Dictionary) -> void:
	if not p.ok or p.state == "computing":
		return
	p.total = BASE_S + PER_SCANNED * scanned_share()
	p.progress = 0.0
	p.state = "computing"
	_refresh_panel()


func _process(delta: float) -> void:
	var busy := false
	for p in products:
		if p.state != "computing":
			continue
		busy = true
		p.progress = minf(1.0, p.progress + delta / p.total)
		if p.progress >= 1.0:
			p.cover = radar.seen.duplicate() as Image
			(p.cover_tex as ImageTexture).set_image(p.cover)
			p.state = "done"
			if p.keep != "":
				(p.cover as Image).save_png(p.keep)
			_major.queue_redraw()
			_minor.queue_redraw()
			_water_areas.queue_redraw()
			_forest.queue_redraw()
			_settled.queue_redraw()
	if busy:
		_refresh_panel()
	var on: bool = map.radar_on()
	_panel.visible = on
	visible = on and roads.shown and roads.state == "done"
	var c_on: bool = on and contours.shown and contours.state == "done"
	_major.visible = c_on
	_minor.visible = c_on and map.view_s >= MINOR_AT
	_forest.visible = on and forest.shown and forest.state == "done"
	_buildings.visible = on and buildings.shown and buildings.state == "done"
	var s_on: bool = on and settlements.shown and settlements.state == "done"
	_settled.visible = s_on
	_names.visible = s_on
	if s_on:
		_names.queue_redraw()
	var w_on: bool = on and water.shown and water.state == "done"
	_water_areas.visible = w_on
	_water_lines.visible = w_on
	if w_on:
		var wm: ShaderMaterial = _water_lines.material
		wm.set_shader_parameter("view_o", map.view_o)
		wm.set_shader_parameter("view_s", map.view_s)
		_water_lines.queue_redraw()
	if visible:
		material.set_shader_parameter("view_o", map.view_o)
		material.set_shader_parameter("view_s", map.view_s)
		queue_redraw()                  # (the view moves: the roads on the screen's pixels with it)


func _draw() -> void:                   # the roads and railways, on the screen's pixels
	if not roads.ok:
		return
	var view := Rect2(map.to_map(Vector2.ZERO), map.size / map.view_s)
	var xf := Transform2D(0.0, Vector2(map.view_s, map.view_s), 0.0, map.view_o)
	var k := clampf(map.view_s * 6.0, 0.7, 1.5)          # (a little thinner far, a little thicker near)
	for pass_n in 2:
		for l: Dictionary in lines:
			if not l.kept or not (l.box as Rect2).intersects(view):
				continue
			var kind: Dictionary = KINDS[l.k]
			var pts: PackedVector2Array = xf * (l.pts as PackedVector2Array)
			if pass_n == 0:
				draw_polyline(pts, CASING, (float(kind.w) + 2.0) * k, true)
			else:
				draw_polyline(pts, kind.c, float(kind.w) * k, true)
				if l.k == "rail" and map.view_s > 0.15:      # (a railway, near: dark dashes on it)
					for i in pts.size() - 1:
						draw_dashed_line(pts[i], pts[i + 1], CASING, float(kind.w) * k * 0.6, 6.0)


func _draw_water_lines() -> void:       # the rivers and streams, on the screen's pixels
	var view := Rect2(map.to_map(Vector2.ZERO), map.size / map.view_s)
	var xf := Transform2D(0.0, Vector2(map.view_s, map.view_s), 0.0, map.view_o)
	var k := clampf(map.view_s * 6.0, 0.7, 1.5)
	for l: Dictionary in wlines:
		if l.kept and (l.box as Rect2).intersects(view):
			var kind: Dictionary = WATERS[l.k]
			_water_lines.draw_polyline(xf * (l.pts as PackedVector2Array), kind.c, float(kind.w) * k, true)


func _draw_names() -> void:             # the places' names, on the screen's pixels, where computed; none over another
	var font := ThemeDB.fallback_font
	var cover: Image = settlements.cover
	var at: Rect2 = radar.seen_at
	var taken: Array[Rect2] = []
	for p in places:
		var kind: Dictionary = PLACE[p.c]
		if map.view_s < float(kind.at):
			continue
		var q := ((p.at as Vector2) - at.position) / at.size * Vector2(cover.get_size())
		if q.x < 0 or q.y < 0 or q.x >= cover.get_width() or q.y >= cover.get_height() \
				or cover.get_pixelv(Vector2i(q)).r < 0.5:
			continue
		var text: String = (p.n as String).to_upper() if kind.caps else p.n
		var fs := int(kind.size)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var s: Vector2 = map.view_o + (p.at as Vector2) * map.view_s
		var box := Rect2(s.x - w / 2.0 - 3.0, s.y - fs - 4.0, w + 6.0, fs + 8.0)
		if not Rect2(Vector2.ZERO, map.size).encloses(box) or taken.any(func(b: Rect2) -> bool: return b.intersects(box)):
			continue
		taken.append(box)
		_names.draw_circle(s, 2.5, PLACE_INK)
		var o := Vector2(s.x - w / 2.0, s.y - 6.0)
		_names.draw_string_outline(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, CASING)
		_names.draw_string(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PLACE_INK)


func _draw_forest() -> void:            # its tiles on the map's frame (drawn once; the world moves them)
	for t in ftiles:
		_forest.draw_texture_rect(t.tex, t.rect, false)


func _draw_lakes() -> void:             # the lakes, filled, on the map's frame (drawn once; the world moves them)
	for ring in wareas:
		if not Geometry2D.triangulate_polygon(ring).is_empty():
			_water_areas.draw_colored_polygon(ring, LAKE)
		var closed := ring.duplicate()
		closed.append(ring[0])
		_water_areas.draw_polyline(closed, LAKE_EDGE, -1.0)


func _draw_contours(major: bool) -> void:   # on the map's frame, 1 px lines (drawn once; the world moves them)
	var n: Node2D = _major if major else _minor
	for lv: Dictionary in levels:
		if lv.major == major and (lv.pts as PackedVector2Array).size() >= 2:
			n.draw_multiline(lv.pts, CONTOUR_MAJOR if major else CONTOUR, -1.0)


# --- the menu ------------------------------------------------------------------------------------------------------

func _make_panel() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.04, 0.82)
	sb.border_color = Color(0.6, 0.85, 1.0, 0.35)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)
	var head := Label.new()
	head.text = "CORPORATE AI  ·  ANALYSIS  (from the radar)"
	head.add_theme_font_size_override("font_size", 12)
	head.add_theme_color_override("font_color", Color("9ad8ff"))
	box.add_child(head)
	for p in products:
		box.add_child(HSeparator.new())
		var name_l := Label.new()
		name_l.text = p.title
		name_l.add_theme_font_size_override("font_size", 12)
		box.add_child(name_l)
		var state := Label.new()
		state.add_theme_font_size_override("font_size", 11)
		state.add_theme_color_override("font_color", Color("9fb0b8"))
		state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		state.custom_minimum_size.x = PANEL_W - 20.0
		box.add_child(state)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 6
		box.add_child(bar)
		var row := HBoxContainer.new()
		box.add_child(row)
		var do := Button.new()
		do.focus_mode = Control.FOCUS_NONE
		do.add_theme_font_size_override("font_size", 13)
		do.pressed.connect(compute.bind(p))
		row.add_child(do)
		var show := CheckBox.new()
		show.text = "shown"
		show.button_pressed = true
		show.focus_mode = Control.FOCUS_NONE
		show.add_theme_font_size_override("font_size", 13)
		show.toggled.connect(func(on: bool) -> void: p.shown = on)
		row.add_child(show)
		p.ui = {state = state, bar = bar, do = do, show = show}
	map.add_child(_panel)
	_panel.custom_minimum_size.x = PANEL_W
	var place := func() -> void: _panel.position = Vector2(map.size.x - PANEL_W - 14.0, 100.0)
	place.call()
	map.resized.connect(place)


func _refresh_panel() -> void:
	for p in products:
		var ui: Dictionary = p.ui
		if ui.is_empty():
			continue
		(ui.bar as ProgressBar).visible = p.state == "computing"
		(ui.bar as ProgressBar).value = p.progress * 100.0
		(ui.show as CheckBox).visible = p.state == "done"
		(ui.do as Button).visible = p.ok
		(ui.do as Button).disabled = p.state == "computing"
		var text := ""
		match p.state:
			"none":
				text = p.why if not p.ok else "not computed: the AI works it out from what the radar has scanned."
				(ui.do as Button).text = "Compute"
			"computing":
				text = "computing...  %d%%" % roundi(p.progress * 100.0)
				(ui.do as Button).text = "Computing"
			"done":
				(ui.do as Button).text = "Compute again"
				if p.id == "roads":
					text = "ROADS %d%% CONFIDENCE  ·  RAILWAYS %d%%" % [int(confidence.get("road", 0)),
							int(confidence.get("rail", 0))]
				elif p.id == "buildings":
					text = "BUILDINGS %d%% FOUND (%d)  ·  sheds and huts (a radar pixel or two) missed" % [
							roundi(100.0 * bcount.found / maxi(1, bcount.found + bcount.missed)), bcount.found]
				elif p.id == "settlements":
					text = "BUILT-UP AREAS 95%% CONFIDENCE  ·  %d names (the old registry)" % places.size()
				elif p.id == "forest":
					text = "FOREST 90% CONFIDENCE  ·  10 m (tree cover against open ground)"
				elif p.id == "water":
					text = "LAKES 99%%  ·  RIVERS %d%%  ·  STREAMS %d%% CONFIDENCE" % [
							int(wconfidence.get("river", 0)), int(wconfidence.get("stream", 0))]
				else:
					text = "HEIGHTS ±4 m (InSAR)  ·  every 50 m, bold every 250 m"
		(ui.state as Label).text = text
