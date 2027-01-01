extends RefCounted
## A stream that rises and falls (Adrian, 1 Jan 2027: "if we put the physics of fluids into the map, the water to rise and fall, do we touch the FPS?").
## The physics was reckoned once (tools/flood.py: how high the water stands at each of four flows, and how it runs); the game only says which flow it is now.
## Drawn by the squares themselves (shaders/square.gdshader), where the water stands over the ground in the picture. The machine wades, and is pushed.

const FORD := 1.2                        # m of water it does not mind
const DEEP := 4.5                        # m: here it hardly moves
const RISE := 24.0                       # s from low water to the flood
const AWAY := Vector4(0, 0, 0, 0)

var place: RefCounted
var box := AWAY                          # of the map: the west and north edge, its width and height (m)
var cell := 2.0
var size := Vector2i.ZERO
var floor_ := 0.0
var levels: Image                        # the height over `floor_` at the four flows; -100: none near
var runs: Image
var level_t: ImageTexture
var run_t: ImageTexture
var now := 0.0                           # which flow it is, 0..3
var to := 0.0
var wet := 0.0                           # m of water the machine stands in


func open(place_: RefCounted, dir: String) -> bool:
	place = place_
	for f: String in DirAccess.get_files_at(dir + "/f") if DirAccess.dir_exists_absolute(dir + "/f") else PackedStringArray():
		if not f.ends_with(".json"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/f/" + f))
		size = Vector2i(int(d.size[0]), int(d.size[1]))
		cell = d.cell
		floor_ = d.floor
		box = Vector4(d.at[0], d.at[1], size.x * cell, size.y * cell)
		var n := size.x * size.y
		var b := FileAccess.get_file_as_bytes(dir + "/f/" + f.get_basename() + ".bin").decompress(n * 12, FileAccess.COMPRESSION_DEFLATE)
		levels = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAH, b.slice(0, n * 8))
		runs = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGH, b.slice(n * 8))
		level_t = ImageTexture.create_from_image(levels)
		run_t = ImageTexture.create_from_image(runs)
		return true
	return false


## to the flood, or back
func change() -> String:
	to = 0.0 if to > 1.5 else 3.0
	return "The river is rising" if to > 1.5 else "The river is falling"


func live(dt: float) -> void: now = move_toward(now, to, dt * 3.0 / RISE)


func give(m: ShaderMaterial) -> void:
	m.set_shader_parameter("water_t", level_t)
	m.set_shader_parameter("run_t", run_t)
	m.set_shader_parameter("water_box", box)
	m.set_shader_parameter("water_floor", floor_)


## does a piece of the picture have it: the square's corner and side (m)
func near(at: Vector2, side: float) -> bool:
	var q := Rect2(at, Vector2(side, side))
	var v0: float = (box.y - box.w) * 0.573576436 + (floor_ - 5.0) * 0.819152044
	var v1: float = box.y * 0.573576436 + (floor_ + 70.0) * 0.819152044
	return q.intersects(Rect2(box.x, v0, box.z, v1 - v0))


func _cell(p: Vector2) -> Vector2i:
	var q := Vector2i(floori((p.x - box.x) / cell), floori((box.y - p.y) / cell))
	return q if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y else Vector2i(-1, -1)


## m of water over the ground at p; 0: none
func depth(p: Vector2) -> float:
	var q := _cell(p)
	if q.x < 0: return 0.0
	var c := levels.get_pixelv(q)
	var i := clampi(int(now), 0, 2)
	var a: float = c[i]
	var b: float = c[i + 1]
	if b < -50.0: return 0.0
	if a < -50.0: a = b - 2.0
	return maxf(floor_ + lerpf(a, b, now - i) - place.z_at(p), 0.0)


## how it runs at p, m/s
func run(p: Vector2) -> Vector2:
	var q := _cell(p)
	if q.x < 0: return Vector2.ZERO
	var c := runs.get_pixelv(q)
	return Vector2(c.r, c.g) * lerpf(0.5, 1.2, now / 3.0)


## what it leaves of the machine's pace
func pace(d: float) -> float: return lerpf(1.0, 0.18, smoothstep(FORD, DEEP, d))
