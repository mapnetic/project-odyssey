extends RefCounted
## A flight scene made by tools/export_flight.py (data/<name>/): what is needed to fly over painted-map's land in
## real metres: the ground's heights, the sun, the airstrip, the air (thermals; the wind's rise on the slopes), the
## land's pictures from straight above (the cockpit view's), the trees (trees.gd: what flies among them meets
## them; the LiDAR's records, tools/export_lidar.py). The game is drawn on the map as a whole (rts_map.gd);
## the export's picture of the scene and its depths (scene.jpg, depth.u16) are no longer read.
## Places are metres east (x) and north (y) of the area's centre, z above the sea.

const Trees := preload("res://scripts/trees.gd")
const TH_FOOT := 150.0              # m: a thermal gathers over its first 150 m
const TH_CAP := 300.0               # m: and fades over its last 300

var name := ""
var title := ""                     # its code, all the game shows (DESIGN.md: no real names in the UI)
var place := ""                     # its real name (scene.json's title): not shown
var credit := ""
# the ground: its heights on a grid, rows from the north, uint16 of g_unit m
var ground: PackedByteArray
var g_x0 := 0.0
var g_y1 := 0.0
var g_cell := 30.0
var g_nx := 0
var g_ny := 0
var g_unit := 0.1
var sun := Vector3.UP               # towards the sun
var strip := {}                     # x, y, z, heading (degrees), length, width; empty: none
var people_at := Vector2.INF        # where the people walk round (the strip's middle, kept when the strip is not)
# the air
var has_air := false
var thermals: Array[Dictionary] = []   # x, y, z (the foot), w (the core's rise, m/s), r, top
var air_base := 3000.0
var air_sink := 0.0
var wind_from := 0.0                # degrees
var wind_speed := 0.0               # m/s
var ridge: PackedByteArray          # the wind's rise at the ground, uint16 of r_unit m/s about r_zero
var r_x0 := 0.0
var r_y1 := 0.0
var r_cell := 60.0
var r_nx := 0
var r_ny := 0
var r_unit := 0.01
var r_zero := 32768.0
var r_scale := 350.0                # m above the ground over which it fades (to 1/e)
var dir := ""                       # the folder it was read from
var land := {}                      # the land seen from straight above, as the engine paints it (the cockpit view
                                    # lays it on the ground): file, x0, y1 (its first pixel's middle), px (m per
                                    # pixel), nx, ny; empty: the scene has none
# the ground at 2 m where Blender drew it (fine/: tools/export_fine.py): a grid ten times finer than the ground's,
# its point (0, 0) the ground's first corner, in tiles read as they are needed
var fog := {}                       # fog.json (tools/fog_field.py): the sea of fog's top, varying; empty: level
var fog_tops := PackedFloat32Array()   # its heights (m) on its grid, rows from the north
var fine := {}                      # fine.json; empty: none
var fine_cell := 0.0                # m
var fine_tile := 250                # points a tile's side
var _fine_there := {}               # Vector2i(row, column) of each tile there
var _fine_read := {}                # the tiles read: Vector2i(row, column) -> their bytes (uint16 a point)
var _fine_order: Array[Vector2i] = []   # the order they were read in (the first let go past FINE_KEEP)
var _fine_asked := {}               # the tiles being read on other threads: Vector2i(row, column) -> its task
var _fine_got := {}                 # read there, not yet taken: Vector2i(row, column) -> their bytes (_fine_lock)
var _fine_lock := Mutex.new()
var trees := Trees.new()             # the trees, as what flies among them meets them (none: count 0)
const FINE_KEEP := 64
const FINE_PER := 10                # the ground's cell over the fine grid's (fine.gdshaderinc's FINE_PER)


## Reads the scene in a folder; "" when all went well, else what went wrong.
func open(a_dir: String) -> String:
	dir = a_dir
	var text := FileAccess.get_file_as_string(dir.path_join("scene.json"))
	if text.is_empty():
		return "no scene.json in %s" % dir
	var s: Variant = JSON.parse_string(text)
	if typeof(s) != TYPE_DICTIONARY:
		return "scene.json in %s is not a scene" % dir
	name = s.name
	place = s.title
	title = s.get("code", "SECTOR 01")
	credit = s.credit
	var far_text := FileAccess.get_file_as_string(dir.path_join("far.json"))
	var far: Variant = JSON.parse_string(far_text) if far_text != "" else null
	if far is Dictionary and far.has("credit"):     # (the land beyond the scene, when it is there: its sources)
		credit += " " + str(far.credit) + "."
	g_x0 = s.ground.x0; g_y1 = s.ground.y1; g_cell = s.ground.cell
	g_nx = int(s.ground.nx); g_ny = int(s.ground.ny); g_unit = s.ground.unit
	ground = FileAccess.get_file_as_bytes(dir.path_join("ground.u16"))
	if ground.size() != g_nx * g_ny * 2:
		return "ground.u16 in %s is not the size scene.json says" % dir
	var az := deg_to_rad(s.sun.az)
	var alt := deg_to_rad(s.sun.alt)
	sun = Vector3(sin(az) * cos(alt), cos(az) * cos(alt), sin(alt))
	if s.has("strip"):
		strip = s.strip
		if not strip.has("width"):
			strip.width = 30.0
		people_at = Vector2(strip.x, strip.y)
	if s.has("air"):
		var a: Dictionary = s.air
		ridge = FileAccess.get_file_as_bytes(dir.path_join("ridge.u16"))
		var r: Dictionary = a.ridge
		r_x0 = r.x0; r_y1 = r.y1; r_cell = r.cell; r_nx = int(r.nx); r_ny = int(r.ny)
		r_unit = r.unit; r_zero = r.zero; r_scale = r.scale
		if ridge.size() != r_nx * r_ny * 2:
			return "ridge.u16 in %s is not the size scene.json says" % dir
		air_base = a.base; air_sink = a.sink
		wind_from = a.wind.frm; wind_speed = a.wind.speed
		for t: Array in a.thermals:
			thermals.append({x = t[0], y = t[1], z = t[2], w = t[3], r = t[4], top = t[5]})
		has_air = true
	if s.has("land"):
		land = s.land
	var fog_text := FileAccess.get_file_as_string(dir.path_join("fog.json"))
	var fg: Variant = JSON.parse_string(fog_text) if fog_text != "" else null
	if fg is Dictionary and fg.tops.size() == int(fg.nx) * int(fg.ny) and int(fg.nx) >= 2 and int(fg.ny) >= 2:
		fog = fg
		fog_tops = PackedFloat32Array(fg.tops)
	var fine_text := FileAccess.get_file_as_string(dir.path_join("fine/fine.json"))
	var f: Variant = JSON.parse_string(fine_text) if fine_text != "" else null
	if f is Dictionary and int(f.per) == FINE_PER and absf(float(f.cell) * FINE_PER - g_cell) < 1e-3:   # (on its grid)
		fine = f
		fine_cell = float(f.cell)
		fine_tile = int(f.tile)
		for t: Array in f.tiles:
			_fine_there[Vector2i(int(t[0]), int(t[1]))] = true
	var lidar_text := FileAccess.get_file_as_string(dir.path_join("lidar.json"))
	var lidar: Variant = JSON.parse_string(lidar_text) if lidar_text != "" else null
	if lidar is Dictionary and trees.open(dir, lidar):  # (read on another thread from now)
		trees.ground = surface_at
	return ""


## The ground's height (m) at a place, between the grid's points.
func ground_at(x: float, y: float) -> float:
	var gj := clampf((x - g_x0) / g_cell, 0.0, g_nx - 1.001)
	var gi := clampf((g_y1 - y) / g_cell, 0.0, g_ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := (i * g_nx + j) * 2
	var row := g_nx * 2
	return ((ground.decode_u16(k) * (1.0 - fx) + ground.decode_u16(k + 2) * fx) * (1.0 - fy)
			+ (ground.decode_u16(k + row) * (1.0 - fx) + ground.decode_u16(k + row + 2) * fx) * fy) * g_unit


## The ground where it is finest: at 2 m where Blender drew it (between its points), else the ground's own. What
## touches the ground (the glider's wheels, the quad's feet) touches this.
func surface_at(x: float, y: float) -> float:
	var f := fine_at(x, y)
	return f if f >= 0.0 else ground_at(x, y)


## The ground at 2 m at a place, between its points; below 0 where there is none.
func fine_at(x: float, y: float) -> float:
	if fine.is_empty():
		return -1.0
	var gj := (x - g_x0) / fine_cell
	var gi := (g_y1 - y) / fine_cell
	var j := floori(gj)
	var i := floori(gi)
	var a := fine_point(j, i)
	var b := fine_point(j + 1, i)
	var c := fine_point(j, i + 1)
	var d := fine_point(j + 1, i + 1)
	if a < 0.0 or b < 0.0 or c < 0.0 or d < 0.0:
		return -1.0
	var fx := gj - j
	var fy := gi - i
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## The fine height at a point of its grid (column, row); below 0: none there.
func fine_point(j: int, i: int) -> float:
	if j < 0 or i < 0:
		return -1.0
	var bytes := fine_bytes(i / fine_tile, j / fine_tile)
	if bytes.is_empty():
		return -1.0
	var v := bytes.decode_u16(((i % fine_tile) * fine_tile + j % fine_tile) * 2)
	return v * g_unit if v > 0 else -1.0


## A tile of the fine heights (row, column), as its bytes: uint16 a point, rows from the north (RG8 as it is);
## empty where there is none. Read now if it is not yet (waited for if it is being read: fine_ask); the first
## read let go past FINE_KEEP.
func fine_bytes(r: int, c: int) -> PackedByteArray:
	var key := Vector2i(r, c)
	if not _fine_read.has(key) and _fine_there.has(key):
		if _fine_asked.has(key):
			_fine_collect(key)
		else:
			_fine_keep(key, _fine_file(key))
	return _fine_read.get(key, PackedByteArray())


## Starts reading a tile of the fine heights (row, column) on another thread, if it is there and is neither read
## nor being read: the cockpit asks for those round the eye before it needs them (a tile read here and now holds
## the frame up some 1.5 ms).
func fine_ask(r: int, c: int) -> void:
	var key := Vector2i(r, c)
	if _fine_read.has(key) or _fine_asked.has(key) or not _fine_there.has(key):
		return
	_fine_asked[key] = WorkerThreadPool.add_task(_fine_load.bind(key), false, "a tile of the fine heights")


## Is a tile of the fine heights (row, column) at hand: read, or not there?
func fine_ready(r: int, c: int) -> bool:
	var key := Vector2i(r, c)
	if _fine_asked.has(key):
		_fine_take()
	return _fine_read.has(key) or not _fine_there.has(key)


func _fine_take() -> void:              # the tiles read on the other threads, kept
	for key: Vector2i in _fine_asked.keys():
		if WorkerThreadPool.is_task_completed(_fine_asked[key]):
			_fine_collect(key)


func _fine_collect(key: Vector2i) -> void:     # a tile asked for, kept once read (waited for if it is not yet)
	WorkerThreadPool.wait_for_task_completion(_fine_asked[key])
	_fine_asked.erase(key)
	_fine_lock.lock()
	var bytes: PackedByteArray = _fine_got.get(key, PackedByteArray())
	_fine_got.erase(key)
	_fine_lock.unlock()
	_fine_keep(key, bytes)


func _fine_load(key: Vector2i) -> void: # (on another thread)
	var bytes := _fine_file(key)
	_fine_lock.lock()
	_fine_got[key] = bytes
	_fine_lock.unlock()


func _fine_file(key: Vector2i) -> PackedByteArray:     # a tile read from its file (row, column)
	var img := Image.load_from_file(ProjectSettings.globalize_path(dir.path_join("fine/r_%d_c%d.webp" % [key.x, key.y])))
	if img == null or img.get_width() != fine_tile or img.get_height() != fine_tile:
		return PackedByteArray()
	img.convert(Image.FORMAT_RG8)
	return img.get_data()


func _fine_keep(key: Vector2i, bytes: PackedByteArray) -> void:
	_fine_read[key] = bytes
	_fine_order.append(key)
	if _fine_order.size() > FINE_KEEP:
		_fine_read.erase(_fine_order.pop_front())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:  # (no tile left being read for a scene let go)
		for task: int in _fine_asked.values():
			WorkerThreadPool.wait_for_task_completion(task)


## The ground's gradient to the east (x) and to the north (y), and its slope in degrees (z).
func slope_at(x: float, y: float) -> Vector3:
	var e := 15.0
	var gx := (ground_at(x + e, y) - ground_at(x - e, y)) / (2.0 * e)
	var gy := (ground_at(x, y + e) - ground_at(x, y - e)) / (2.0 * e)
	return Vector3(gx, gy, rad_to_deg(atan(sqrt(gx * gx + gy * gy))))


## Is a place on the airstrip (pad: this much round it too)?
func on_strip(x: float, y: float, pad := 0.0) -> bool:
	if strip.is_empty():
		return false
	var h := deg_to_rad(strip.heading)
	var dx: float = x - strip.x
	var dy: float = y - strip.y
	return (absf(dx * sin(h) + dy * cos(h)) <= strip.length / 2.0 + pad
			and absf(dx * cos(h) - dy * sin(h)) <= strip.width / 2.0 + pad)


## The wind's rise at the ground (m/s): up the slope it meets, down in its lee.
func ridge_at(x: float, y: float) -> float:
	var gj := clampf((x - r_x0) / r_cell, 0.0, r_nx - 1.001)
	var gi := clampf((r_y1 - y) / r_cell, 0.0, r_ny - 1.001)
	var j := int(gj)
	var i := int(gi)
	var fx := gj - j
	var fy := gi - i
	var k := (i * r_nx + j) * 2
	var row := r_nx * 2
	return ((ridge.decode_u16(k) * (1.0 - fx) + ridge.decode_u16(k + 2) * fx) * (1.0 - fy)
			+ (ridge.decode_u16(k + row) * (1.0 - fx) + ridge.decode_u16(k + row + 2) * fx) * fy - r_zero) * r_unit


## The air's own rise at a place (m/s): the thermals' share (x), the wind's on the slopes (y), the sinking air's
## between the thermals (z). Their sum is what lifts the glider.
func air_at(x: float, y: float, z: float) -> Vector3:
	if not has_air:
		return Vector3.ZERO
	var agl := maxf(0.0, z - ground_at(x, y))
	var low := clampf(agl / TH_FOOT, 0.0, 1.0)
	var thermal := 0.0
	for t in thermals:
		var dx: float = x - t.x
		var dy: float = y - t.y
		var d2 := dx * dx + dy * dy
		var r2: float = t.r * t.r
		if d2 < 9.0 * r2 and z < t.top:
			thermal += t.w * exp(-d2 / r2) * low * clampf((t.top - z) / TH_CAP, 0.0, 1.0)
	var slope_wind := ridge_at(x, y) * exp(-agl / r_scale)
	var sink := 0.0
	if z < air_base:
		sink = -air_sink * low * clampf(1.0 - thermal / (2.0 * air_sink), 0.0, 1.0)   # (none inside a thermal)
	return Vector3(thermal, slope_wind, sink)


## One of a picture's smaller copies, made already with its mipmaps: level n, its sides halved n times (a mean over
## 2^n pixels each way: nothing computed). Without mipmaps, or none that small, the picture halved n times here.
static func mip(img: Image, level: int) -> Image:
	if img.has_mipmaps() and level >= 1 and level < img.get_mipmap_count():
		var w := img.get_width()
		var h := img.get_height()
		for n in level:
			w = maxi(1, w >> 1)
			h = maxi(1, h >> 1)
		var at := img.get_mipmap_offset(level)
		var size := img.get_mipmap_offset(level + 1) - at
		var per := img.get_mipmap_offset(1) / (img.get_width() * img.get_height())   # (bytes a pixel)
		if size == w * h * per:
			return Image.create_from_data(w, h, false, img.get_format(), img.get_data().slice(at, at + size))
	var out := img.duplicate() as Image
	out.clear_mipmaps()
	for n in level:
		out.shrink_x2()
	return out


## A picture's colour between its pixels (x, y in its pixels: a pixel's middle at +0.5), its edge held beyond it.
static func sample(img: Image, x: float, y: float) -> Color:
	var fx := clampf(x - 0.5, 0.0, img.get_width() - 1.001)
	var fy := clampf(y - 0.5, 0.0, img.get_height() - 1.001)
	var i := int(fx)
	var j := int(fy)
	var a := fx - i
	return img.get_pixel(i, j).lerp(img.get_pixel(i + 1, j), a).lerp(
			img.get_pixel(i, j + 1).lerp(img.get_pixel(i + 1, j + 1), a), fy - j)
