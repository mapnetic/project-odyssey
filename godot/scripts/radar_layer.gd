extends Node2D
## The Mother's radar on the map (Adrian, 13 Dec 2026: "put the radar tiles in the game"): the tiles harta.bat
## renders (tools/harta: the radar layer, on the game's fixed grid, rrr-ccc.jpg and their 1/8 copies rrr-ccc_s.jpg),
## laid on the map where the ground truly is, and shown only where the Mother has scanned, as she flies (DESIGN.md:
## the Mother maps the sector from zero with her radar). A synthetic-aperture radar looks to one side (Adrian, 14 Dec
## 2026: "draw the radar's swath on the map"): it scanned a swath beside her way, from LOOK_NEAR to LOOK_FAR degrees
## off straight down (FAR_MOST at most), so neither the ground under her (the nadir gap) nor the other side; O turned
## it to the other side. Since 18 Dec 2026 (CENTRED) the swath lies under her, LOOK_WIDE degrees either side: fly
## over a place and it is scanned. Only while she flies. What she has scanned
## stays: a mask over the land (white: scanned), kept between games (user://radar_<scene>.png). Where she has not
## scanned the land is black (Adrian, 13 Dec 2026: "yes, the unscanned zone black"): no data, the map from before
## hidden under it (H hides the radar: the map from before alone, to compare).
## The tiles are read from the map tool's folder beside the game's clone (harta\tiles\radar\v<N>\<T>km_<mpp>m\, the
## newest look; `-- --harta <folder>`: another), their small copies at first, the full ones in the background for
## the tiles in view when the view is near (at most FULL_MOST at once).
## The two frames: the grid's picture plane (tools/harta/geo.py: local metres round ORIGIN, a parallel camera from
## the south PITCH degrees down: u = x, v = y sin + z cos) and the map's (rts_map.gd: the scene's local metres round
## its own origin, the same camera). Both linear in latitude and longitude, so one goes to the other by a scale and
## a shift: x_grid = SX x + OX, and v_grid = v + OY sin (the scale in y differs by 1e-5: left out).

const ORIGIN := Vector2(45.5, 25.4)     # the grid's origin (lat, lon): geo.ORIGIN
const PITCH := 35.0                     # geo.PITCH
const OFF := 400000.0                   # geo.OFF
const ROW_4KM := 2294.0                 # geo.ROW_4KM
const LOOK_NEAR := 20.0                 # degrees off straight down: the swath's near edge (nearer: the nadir gap)
const LOOK_FAR := 60.0                  # and its far edge
const CENTRED := true                   # the swath under her, both sides at once (Adrian, 18 Dec 2026: "make the strip in
                                        # the middle... I want it to be fun, not to add more mechanics"; a radar with
                                        # antennas on both sides, the gap under her let go: SF's licence); false: one side
const LOOK_WIDE := 30.0                 # degrees off straight down, centred: the swath's edges either side (50 till
                                        # Adrian, 18 Dec 2026: "narrower", more passes: 3.5 km wide at 3000 m)
const FAR_MOST := 9000.0                # m: the far edge no farther than this over the ground (the radar's power)
const SOFT := 0.08                      # the swath's edges: this share of its width fades
const CELL := 20.0                      # the map's px in a cell of the scanned mask
const PAINT_EVERY := 100.0              # m flown between two paints of the mask
const SAVE_EVERY := 20.0                # s: the mask kept on disk so often (when it changed)
const FULL_AT := 1.5                    # a small copy's pixel this many screen px or more: the full tiles in view
const FULL_MOST := 12                   # full tiles held at once (each some 35 MB on the graphics card)
const LOADING_MOST := 2                 # read at once, in the background
const PIC_MOST := 8.0e6                 # px at most in the 3D view's mosaic (the small copies, scaled down beyond)
const NODATA := Color(0.015, 0.02, 0.025)   # the land not scanned yet

var ok := false                         # tiles found and laid
var folder := ""                        # the tiles' folder
var look := ""                          # its look's name (v<N>/<T>km_<mpp>m)
var tiles: Array[Dictionary] = []       # each: id, rect (the map's px), sprite, small, full, busy, used
var seen: Image                         # the scanned mask (RGBA8, the red: scanned)
var seen_tex: ImageTexture
var seen_at := Rect2()                  # where the mask lies on the map's frame (px)
var pic: ImageTexture                   # all the small copies in one picture (the Mother's 360 camera's ground,
var pic_at := Rect2()                   # cockpit.gd: radar_view.gdshaderinc), and where it lies on the map's frame
var why := ""                           # why there is no radar (no tiles found ...)
var sx := 1.0                           # the grid's metres from the scene's: x_grid = sx x + ox, y_grid = y + oy
var ox := 0.0
var oy := 0.0
var side := 1.0                         # the side she looks to: 1 her right, -1 her left (O)
var scanning := false                   # scanning now (in the air)
var _last := Vector2.INF                # where the mask was last painted (the scene's x, y)
var _dirty := false
var _save_in := SAVE_EVERY
var _keep := ""                         # the mask's file ("": not kept: a trial)
var _done := {}                         # tiles read in the background: id -> Image (under _lock)
var _lock := Mutex.new()
var _tasks: Array[int] = []             # the reads asked for (waited for on leaving)
var _map: Control                       # rts_map.gd


## Lays the tiles over the map's frame (info: its first block's map.json) within bounds (the map's px), the mask
## over bounds; dir: the scene's folder (its scene.json: the origin), name: the scene's (the mask's file).
func setup(map: Control, dir: String, info: Dictionary, bounds: Rect2, keep: bool) -> void:
	_map = map
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sj: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("scene.json")))
	if not (sj is Dictionary) or not sj.has("origin"):
		why = "the scene has no origin"
		return
	folder = _find_folder()
	if folder == "":
		return
	var parts := folder.trim_suffix("/").split("/")
	var size_name := parts[parts.size() - 1]              # <T>km_<mpp>m
	look = parts[parts.size() - 2] + "/" + size_name
	var t_m := float(size_name.get_slice("km_", 0)) * 1000.0
	var sp := sin(deg_to_rad(PITCH))
	var R := ROW_4KM * t_m / 4000.0
	var lat0 := float(sj.origin[0])
	var lon0 := float(sj.origin[1])
	sx = kx(ORIGIN.x) / kx(lat0)
	ox = (lon0 - ORIGIN.y) * kx(ORIGIN.x)
	oy = (lat0 - ORIGIN.x) * ky(ORIGIN.x)
	var mpp := float(info.mpp)
	var top_v := float(info.v0) + float(info.size) * sp
	var shader := load("res://shaders/radar_tile.gdshader")
	# the mask: the whole land, CELL px a cell
	seen_at = bounds
	var w := ceili(bounds.size.x / CELL)
	var h := ceili(bounds.size.y / CELL)
	seen_at.size = Vector2(w, h) * CELL
	_keep = "user://radar_%s.png" % dir.trim_suffix("/").get_file() if keep else ""
	seen = null
	if _keep != "" and FileAccess.file_exists(_keep):
		var old := Image.load_from_file(ProjectSettings.globalize_path(_keep))
		if old != null and old.get_width() == w and old.get_height() == h:
			old.convert(Image.FORMAT_RGBA8)
			seen = old
	if seen == null:
		seen = Image.create(w, h, false, Image.FORMAT_RGBA8)
		seen.fill(Color(0, 0, 0, 1))
	seen_tex = ImageTexture.create_from_image(seen)
	var names := DirAccess.get_files_at(folder)
	var smalls: Array[Dictionary] = []     # (for the one picture: each img, rect)
	for f in names:
		if f.length() != 11 or not f.ends_with(".jpg") or f[3] != "-":
			continue
		var id := f.get_basename()
		var r := int(id.substr(0, 3))
		var c := int(id.substr(4, 3))
		var rect := tile_rect(r, c, t_m, info)
		if not rect.intersects(bounds):
			continue
		var small_path := folder.path_join(id + "_s.jpg")
		var img := Image.load_from_file(small_path) if FileAccess.file_exists(small_path) else null
		if img == null or img.is_empty():
			continue
		smalls.append({img = img.duplicate(), rect = rect})
		img.generate_mipmaps()
		var s := Sprite2D.new()
		s.centered = false
		s.position = rect.position
		var small := ImageTexture.create_from_image(img)
		_show(s, small, rect)
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("seen", seen_tex)
		m.set_shader_parameter("at", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
		m.set_shader_parameter("seen_at", Vector4(seen_at.position.x, seen_at.position.y, seen_at.size.x, seen_at.size.y))
		s.material = m
		add_child(s)
		tiles.append({id = id, rect = rect, sprite = s, small = small, full = null, busy = false, used = 0})
	ok = not tiles.is_empty()
	if ok:
		_make_pic(smalls)
	queue_redraw()
	if not ok:
		why = "no radar tiles over this scene in " + folder


## The small copies in one picture (as finely as they are: their pixels on the map's frame), the land between them
## black.
func _make_pic(smalls: Array[Dictionary]) -> void:
	var b: Rect2 = smalls[0].rect
	for s in smalls:
		b = b.merge(s.rect)
	var k: float = float((smalls[0].img as Image).get_width()) / (smalls[0].rect as Rect2).size.x   # (px a map's px)
	k *= minf(1.0, sqrt(PIC_MOST / (b.size.x * b.size.y * k * k)))   # (a laptop's graphics card: not too big)
	var w := ceili(b.size.x * k)
	var h := ceili(b.size.y * k)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(NODATA)
	for s in smalls:
		var im: Image = s.img
		im.convert(Image.FORMAT_RGB8)
		var r: Rect2 = s.rect
		var size := Vector2i(roundi(r.size.x * k), roundi(r.size.y * k))
		if im.get_size() != size:
			im.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		img.blit_rect(im, Rect2i(Vector2i.ZERO, size), Vector2i(roundi((r.position.x - b.position.x) * k),
				roundi((r.position.y - b.position.y) * k)))
	img.generate_mipmaps()
	pic = ImageTexture.create_from_image(img)
	pic_at = Rect2(b.position, Vector2(w, h) / k)


## A tile of the fixed grid (row, column; t_m: its size) on the map's frame (info: its first block's map.json): px.
func tile_rect(r: int, c: int, t_m: float, info: Dictionary) -> Rect2:
	var sp := sin(deg_to_rad(PITCH))
	var R := ROW_4KM * t_m / 4000.0
	var mpp := float(info.mpp)
	var top_v := float(info.v0) + float(info.size) * sp
	var u_left := c * t_m - OFF
	var v_top := (r + 1) * R - OFF * sp
	return Rect2(((u_left - ox) / sx - float(info.u0)) / mpp, (top_v - (v_top - oy * sp)) / mpp, t_m / sx / mpp,
			R / mpp)


## The newest look's folder of tiles (the 4 km at 1 m ones if there are several sizes), or "" (why says why).
func _find_folder() -> String:
	var radar := harta_root().path_join("tiles/radar")
	if not DirAccess.dir_exists_absolute(radar):
		why = "no radar yet: harta.bat renders it (%s)" % radar
		return ""
	var best := -1
	for v in DirAccess.get_directories_at(radar):
		if v.begins_with("v") and v.substr(1).is_valid_int():
			best = maxi(best, int(v.substr(1)))
	if best < 0:
		why = "no radar yet: harta.bat renders it (%s)" % radar
		return ""
	var vdir := radar.path_join("v%d" % best)
	var sizes := Array(DirAccess.get_directories_at(vdir))
	if sizes.is_empty():
		why = "no radar tiles in " + vdir
		return ""
	var pick: String = "4km_1m" if sizes.has("4km_1m") else sizes[0]
	return vdir.path_join(pick)


## The map tool's data folder: beside the game's clone (harta\), or `-- --harta <folder>`.
static func harta_root() -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--harta")
	if at >= 0 and at + 1 < args.size():
		return args[at + 1]
	return ProjectSettings.globalize_path("res://").path_join("../../harta").simplify_path()


static func kx(lat: float) -> float:   # m in a degree of longitude (painted-map's panorama.Local)
	var p := deg_to_rad(lat)
	return 111412.84 * cos(p) - 93.5 * cos(3.0 * p)


static func ky(lat: float) -> float:   # m in a degree of latitude
	var p := deg_to_rad(lat)
	return 111132.954 - 559.822 * cos(2.0 * p) + 1.175 * cos(4.0 * p)


func _show(s: Sprite2D, tex: Texture2D, rect: Rect2) -> void:   # a texture on the tile's place, whatever its size
	s.texture = tex
	s.scale = rect.size / Vector2(tex.get_width(), tex.get_height())


## The swath at a height over the ground (m): its near and far edges' distances, sideways from under her (m);
## none (0, 0) too low. Centred: (0, its reach either side).
func swath(agl: float) -> Vector2:
	if agl < 50.0:
		return Vector2.ZERO
	if CENTRED:                         # (from under her out to each edge)
		return Vector2(0.0, minf(agl * tan(deg_to_rad(LOOK_WIDE)), FAR_MOST))
	return Vector2(agl * tan(deg_to_rad(LOOK_NEAR)), minf(agl * tan(deg_to_rad(LOOK_FAR)), FAR_MOST))


## Sideways from her way (the scene's x, y), on the side she looks to: hdg her heading (radians from the north).
func aside(hdg: float) -> Vector2:
	return Vector2(cos(hdg), -sin(hdg)) * side


## The Mother at the scene's (x, y, z), heading hdg, flying or not: the ground in her swath scanned, a stretch of it
## each PAINT_EVERY m she flies (as long as that, a little more, so the stretches meet).
func scan(x: float, y: float, z: float, hdg: float, flying: bool) -> void:
	scanning = ok and flying
	if not scanning or (_last != Vector2.INF and Vector2(x, y).distance_to(_last) < PAINT_EVERY):
		return
	var from := Vector2(x, y) if _last == Vector2.INF or Vector2(x, y).distance_to(_last) > 4.0 * PAINT_EVERY else _last
	_last = Vector2(x, y)
	var r := swath(z - _map.scene.ground_at(x, y))
	if r.y <= r.x:
		return
	var ahead := Vector2(sin(hdg), cos(hdg))
	var across := aside(hdg)
	var mpp: float = float(_map.info.mpp)
	var step := CELL * mpp * 0.5        # m: half a cell of the mask
	var back := from.distance_to(Vector2(x, y)) + PAINT_EVERY * 0.25
	var soft := (r.y - r.x) * SOFT
	var w := seen.get_width()
	var h := seen.get_height()
	var a := -back
	if CENTRED:
		soft = r.y * SOFT
	while a <= PAINT_EVERY * 0.25:
		var d := -r.y if CENTRED else r.x
		while d <= r.y:
			var p := Vector2(x, y) + ahead * a + across * d
			var at: Vector2 = _map.map_px(p.x, p.y, _map.scene.ground_at(p.x, p.y))
			var c := Vector2i(((at - seen_at.position) / CELL).floor())
			if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h:
				var v := 1.0 - smoothstep(r.y - soft, r.y, absf(d)) if CENTRED else \
						minf(smoothstep(r.x, r.x + soft, d), 1.0 - smoothstep(r.y - soft, r.y, d))
				var old := seen.get_pixelv(c)
				if v > old.r:
					seen.set_pixelv(c, Color(v, v, v, 1.0))
			d += step
		a += step
	seen_tex.update(seen)
	_dirty = true


func forget() -> void:                  # nothing scanned (a new sector)
	if not ok:
		return
	seen.fill(Color(0, 0, 0, 1))
	seen_tex.update(seen)
	_last = Vector2.INF
	_dirty = true


func keep() -> void:                    # the mask on disk, if it changed
	if _dirty and _keep != "" and seen != null:
		seen.save_png(_keep)
	_dirty = false


func _draw() -> void:                   # under the tiles: the land, black where not scanned
	if ok:
		draw_rect(seen_at, NODATA)


func _exit_tree() -> void:
	for task in _tasks:                 # (no tile left being read for a layer let go)
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()
	keep()


## The full tiles: read in the background for the tiles in view when a small copy's pixel is large on the screen,
## given back (to the small copies) when out of view, at most FULL_MOST held.
func _process(delta: float) -> void:
	if not ok:
		return
	_save_in -= delta
	if _save_in <= 0.0:
		_save_in = SAVE_EVERY
		keep()
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_lock.lock()
	var got := _done.duplicate()
	_done.clear()
	_lock.unlock()
	var frame := Engine.get_process_frames()
	for t: Dictionary in tiles:
		if got.has(t.id):
			t.busy = false
			var img: Image = got[t.id]
			if img != null and not img.is_empty():
				t.full = ImageTexture.create_from_image(img)
				_show(t.sprite, t.full, t.rect)
				t.used = frame
	if not is_visible_in_tree():
		return
	var view := Rect2(_map.to_map(Vector2.ZERO), _map.size / _map.view_s)
	var near := false
	if not tiles.is_empty():
		var t0: Dictionary = tiles[0]
		var small_px: float = t0.rect.size.x / (t0.small as Texture2D).get_width()   # the map's px in a small pixel
		near = small_px * _map.view_s >= FULL_AT
	var held := 0
	var loading := 0
	for t: Dictionary in tiles:
		if t.full != null:
			held += 1
		if t.busy:
			loading += 1
	for t: Dictionary in tiles:
		var want: bool = near and (t.rect as Rect2).intersects(view)
		if want:
			t.used = frame
			if t.full == null and not t.busy and loading < LOADING_MOST and held + loading < FULL_MOST:
				t.busy = true
				loading += 1
				_tasks.append(WorkerThreadPool.add_task(_read.bind(t.id, folder.path_join(t.id + ".jpg"))))
		elif t.full != null and (not near or not (t.rect as Rect2).grow(t.rect.size.x).intersects(view)):
			_show(t.sprite, t.small, t.rect)
			t.full = null
			held -= 1


func _read(id: String, path: String) -> void:   # (in the background)
	var img := Image.load_from_file(path)
	if img != null and not img.is_empty():
		img.generate_mipmaps()
	_lock.lock()
	_done[id] = img
	_lock.unlock()
