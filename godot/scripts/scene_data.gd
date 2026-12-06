extends RefCounted
## A flight scene made by tools/export_flight.py (data/<name>/): one picture of painted-map and what is needed to fly
## in it in real metres: for every pixel how far what it shows is, the ground's heights, the camera that drew it, the
## sun, the airstrip, the air (thermals; the wind's rise on the slopes).
## Places are metres east (x) and north (y) of the area's centre, z above the sea.

const SKY := 65535                  # in the depth: nothing but sky
const TH_FOOT := 150.0              # m: a thermal gathers over its first 150 m
const TH_CAP := 300.0               # m: and fades over its last 300
const HIDE_M := 40.0                # m: the picture's ground this much nearer than a point hides it

var name := ""
var title := ""
var credit := ""
var W := 0.0                        # the picture, px
var H := 0.0
var texture: ImageTexture           # the picture
var depth_texture: ImageTexture     # the depth as the shader reads it (a uint16's two bytes in red and green)
# the camera: where it stands, its forward and right on the map, the tangent of its tilt, its focal length in px,
# the picture's vertical shift, the earth's radius with refraction
var cx := 0.0
var cy := 0.0
var cz := 0.0
var fwx := 0.0
var fwy := 0.0
var rx := 0.0
var ry := 0.0
var tan_t := 0.0
var f := 1.0
var shift := 0.0
var earth_r := 6371000.0
var from_deg := 315.0
# the depth: the ray's length to what every d_step-th pixel shows, uint16 of d_unit m
var depth: PackedByteArray
var d_step := 4.0
var d_nx := 0
var d_ny := 0
var d_unit := 2.0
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
var cover: PackedByteArray          # what covers the ground: a class number per cell (rows from the north)
var cover_names: Array = []         # the classes' names by their number ("beech", "meadow", "rock wall"...)
var c_x0 := 0.0
var c_y1 := 0.0
var c_cell := 60.0
var c_nx := 0
var c_ny := 0


## Reads the scene in a folder; "" when all went well, else what went wrong.
func open(dir: String) -> String:
	var text := FileAccess.get_file_as_string(dir.path_join("scene.json"))
	if text.is_empty():
		return "no scene.json in %s" % dir
	var s: Variant = JSON.parse_string(text)
	if typeof(s) != TYPE_DICTIONARY:
		return "scene.json in %s is not a scene" % dir
	name = s.name
	title = s.title
	credit = s.credit
	W = s.W
	H = s.H
	var c: Dictionary = s.cam
	cx = c.x; cy = c.y; cz = c.z
	fwx = c.fx; fwy = c.fy; rx = c.rx; ry = c.ry
	tan_t = c.tanT; f = c.f; shift = c.shift; earth_r = c.R
	from_deg = c.get("from_deg", 315.0)
	d_step = s.depth.step; d_nx = int(s.depth.nx); d_ny = int(s.depth.ny); d_unit = s.depth.unit
	depth = FileAccess.get_file_as_bytes(dir.path_join("depth.u16"))
	g_x0 = s.ground.x0; g_y1 = s.ground.y1; g_cell = s.ground.cell
	g_nx = int(s.ground.nx); g_ny = int(s.ground.ny); g_unit = s.ground.unit
	ground = FileAccess.get_file_as_bytes(dir.path_join("ground.u16"))
	if depth.size() != d_nx * d_ny * 2 or ground.size() != g_nx * g_ny * 2:
		return "depth.u16 or ground.u16 in %s is not the size scene.json says" % dir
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
	if s.has("cover"):
		var c2: Dictionary = s.cover
		var bytes := FileAccess.get_file_as_bytes(dir.path_join("cover.u8"))
		if bytes.size() == int(c2.nx) * int(c2.ny):
			cover = bytes
			cover_names = c2.names
			c_x0 = c2.x0; c_y1 = c2.y1; c_cell = c2.cell; c_nx = int(c2.nx); c_ny = int(c2.ny)
	# the picture (read as a file: nothing for the editor to import), its smaller copies for when it is shown small
	var img := Image.load_from_file(ProjectSettings.globalize_path(dir.path_join("scene.jpg")))
	if img == null or img.is_empty():
		return "no scene.jpg in %s" % dir
	img.generate_mipmaps()
	texture = ImageTexture.create_from_image(img)
	depth_texture = ImageTexture.create_from_image(Image.create_from_data(d_nx, d_ny, false, Image.FORMAT_RG8, depth))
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


## A place -> the picture's pixel (x, y) and how far from the camera it is (z, m): the camera that drew the picture.
func project(x: float, y: float, z: float) -> Vector3:
	var px := x - cx
	var py := y - cy
	var d := px * fwx + py * fwy
	var zc := z - (px * px + py * py) / (2.0 * earth_r)
	return Vector3(W / 2.0 + f * (px * rx + py * ry) / d, H * (0.5 + shift) + f * ((cz - zc) / d - tan_t),
			sqrt(px * px + py * py + (cz - zc) * (cz - zc)))


## How far what the picture shows at a pixel is; the sky: INF.
func scene_l(u: float, v: float) -> float:
	var j := floori(u / d_step)
	var i := floori(v / d_step)
	if j < 0 or i < 0 or j >= d_nx or i >= d_ny:
		return INF
	var q := depth.decode_u16((i * d_nx + j) * 2)
	return INF if q == SKY else q * d_unit


## Is a projected point (project's) behind the picture's own ground?
func hidden(p: Vector3, more := 0.0) -> bool:
	return p.z > scene_l(p.x, p.y) + HIDE_M + more


## The ground the picture shows at a pixel, or null (the sky).
func unproject(u: float, v: float) -> Variant:
	var l := scene_l(u, v)
	if is_inf(l):
		return null
	var a := (u - W / 2.0) / f
	var b := (v - H * (0.5 + shift)) / f + tan_t
	var d := l / sqrt(1.0 + a * a + b * b)
	var x := cx + d * (fwx + rx * a)
	var y := cy + d * (fwy + ry * a)
	return Vector3(x, y, ground_at(x, y))


## What covers the ground at a place ("beech", "meadow", "rock wall"...); "" when the scene does not say.
func cover_at(x: float, y: float) -> String:
	if cover.is_empty():
		return ""
	var j := clampi(roundi((x - c_x0) / c_cell), 0, c_nx - 1)
	var i := clampi(roundi((c_y1 - y) / c_cell), 0, c_ny - 1)
	var n := cover[i * c_nx + j]
	return cover_names[n] if n < cover_names.size() else ""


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
