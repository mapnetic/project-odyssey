extends RefCounted
## A flight scene made by tools/export_flight.py (data/<name>/): what is needed to fly over painted-map's land in
## real metres: the ground's heights, the sun, the airstrip, the air (thermals; the wind's rise on the slopes), the
## land's pictures from straight above (the cockpit view's). The game is drawn on the map as a whole (rts_map.gd);
## the export's picture of the scene and its depths (scene.jpg, depth.u16) are no longer read.
## Places are metres east (x) and north (y) of the area's centre, z above the sea.

const TH_FOOT := 150.0              # m: a thermal gathers over its first 150 m
const TH_CAP := 300.0               # m: and fades over its last 300

var name := ""
var title := ""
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
	title = s.title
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
