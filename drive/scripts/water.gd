extends RefCounted
## A stream that rises and falls (Adrian, 1 Jan 2027: "if we put the physics of fluids into the map, the water to rise and fall, do we touch the FPS?").
## The physics was reckoned once (tools/flood.py: how high the water stands at each of four flows, and how it runs); the game only says which flow it is now.
## (A map made tile by tile has all its streams instead, reckoned by the height over their beds, in blocks: tools/life.py. They rise and fall all at once.)
## Drawn by the squares themselves (shaders/square.gdshader), where the water stands over the ground in the picture. The machine wades, and is pushed.

const FORD := 1.2                        # m of water it does not mind
const DEEP := 4.5                        # m: here it hardly moves
const RISE := 24.0                       # s from low water to the flood, at one place
const FRONT := 28.0                      # m/s: how fast the change goes down the valley
const AWAY := Vector4(0, 0, 0, 0)

var ford := FORD                         # (more with its knees sealed: parts.gd)
var deep := DEEP
var place: RefCounted
var box := AWAY                          # of the map: the west and north edge, its width and height (m)
var cell := 2.0
var size := Vector2i.ZERO
var floor_ := 0.0
var levels: Image                        # the height over `floor_` at the four flows; -100: none near
var runs: Image
var level_t: ImageTexture
var run_t: ImageTexture
var now := 0.0                           # which flow it is where it comes in, 0..3
var to := 0.0
var from := 0.0                          # what it was before it began to change
var since := 1e4                         # s since then
var gates := Vector2.INF                # the house the dam's gates are worked from (place.json), if it is a dam's
var linked := false                      # it was there once: from then on by radio
var long := 0.0                          # m of it
var wet := 0.0                           # m of water the machine stands in
var blocks := ""                         # the folder of the blocks, where the place has them; their cells across; the squares it is seen in: [the first block up, the last]
var n_ := 0
var seen := {}
var side := 76.8
var held := {}                           # Vector2i -> [levels, runs] or null, as read
var _l: Image                            # (what _find found: where to look, which cell)
var _r: Image
var _q := Vector2i.ZERO


func open(place_: RefCounted, dir: String) -> bool:
	place = place_
	if place.d.has("gates"): gates = Vector2(place.d.gates[0], place.d.gates[1])
	if FileAccess.file_exists(dir + "/f/blocks.json"):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/f/blocks.json"))
		blocks = dir + "/f/"
		n_ = int(d.n)
		cell = d.cell
		side = place.side
		for k: String in d.squares: seen[Vector2i(int(k.get_slice("_", 0)), int(k.get_slice("_", 1)))] = d.squares[k]
		return true
	for f: String in DirAccess.get_files_at(dir + "/f") if DirAccess.dir_exists_absolute(dir + "/f") else PackedStringArray():
		if not f.ends_with(".json"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/f/" + f))
		size = Vector2i(int(d.size[0]), int(d.size[1]))
		cell = d.cell
		floor_ = d.floor
		box = Vector4(d.at[0], d.at[1], size.x * cell, size.y * cell)
		var n := size.x * size.y
		var b := FileAccess.get_file_as_bytes(dir + "/f/" + f.get_basename() + ".bin").decompress(n * 16, FileAccess.COMPRESSION_DEFLATE)
		levels = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAH, b.slice(0, n * 8))
		runs = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAH, b.slice(n * 8))
		level_t = ImageTexture.create_from_image(levels)
		run_t = ImageTexture.create_from_image(runs)
		for i in range(0, n, 7): long = maxf(long, runs.get_pixel(i % size.x, i / size.x).b)
		return true
	return false


## to the flood, or back
func change() -> String:
	if gates != Vector2.INF and not linked: return "The gates do not answer: go to the house by the dam first"
	if busy(): return "The river is still changing below"
	from = to
	to = 0.0 if to > 1.5 else 3.0
	since = 0.0
	if gates != Vector2.INF: return "The gates open. The water goes down the valley" if to > 1.5 else "The gates close"
	return "The river is rising" if to > 1.5 else "The river is falling"


## the machine is at p: near the gates' house it joins them to the net. Anything to say?
func met(p: Vector2) -> String:
	if linked or gates.distance_to(p) > 45.0: return ""
	linked = true
	return "The gates answer. O: open them, close them"


## a line for the screen; f: the ford
func line(f: Vector2) -> String:
	var g := "Gates: no answer" if not linked else "Gates: " + ("opening" if to > 1.5 and now < 3.0 else "open" if to > 1.5 else "closing" if now > 0.0 else "shut")
	return g + "   ·   The ford: %.1f m of water" % across(f)


## at once, everywhere
func put(f: float) -> void:
	from = f
	to = f
	now = f
	since = 1e4


func busy() -> bool: return since < long / FRONT + RISE


func live(dt: float) -> void:
	since += dt
	now = at(0.0)


## which flow it is so far down it
func at(away: float) -> float: return move_toward(from, to, maxf(since - away / FRONT, 0.0) * 3.0 / RISE)


## for the shaders
func told() -> Vector4: return Vector4(from, to, since, FRONT)


func give(m: ShaderMaterial, k := Vector2i.ZERO) -> void:
	if blocks != "":
		_sheet(m, k)
		return
	m.set_shader_parameter("water_t", level_t)
	m.set_shader_parameter("run_t", run_t)
	m.set_shader_parameter("water_box", box)
	m.set_shader_parameter("water_floor", floor_)


## does a piece of the picture have it: the square's corner and side (m)
func near(at: Vector2, side: float) -> bool:
	if blocks != "": return seen.has(Vector2i((at / side).round()))
	var q := Rect2(at, Vector2(side, side))
	var v0: float = (box.y - box.w) * 0.573576436 + (floor_ - 5.0) * 0.819152044
	var v1: float = box.y * 0.573576436 + (floor_ + 70.0) * 0.819152044
	return q.intersects(Rect2(box.x, v0, box.z, v1 - v0))


## a block of it, read when first asked for; null: none there
func _block(b: Vector2i) -> Variant:
	if not held.has(b):
		held[b] = null
		var f := "%s%d_%d.bin" % [blocks, b.x, b.y]
		if FileAccess.file_exists(f):
			var by := FileAccess.get_file_as_bytes(f).decompress(n_ * n_ * 32, FileAccess.COMPRESSION_DEFLATE)
			held[b] = [Image.create_from_data(n_, n_, false, Image.FORMAT_RGBAF, by.slice(0, n_ * n_ * 16)), Image.create_from_data(n_, n_, false, Image.FORMAT_RGBAF, by.slice(n_ * n_ * 16))]
	return held[b]


## the blocks one square of the picture shows, in one piece, a cell more to each side
func _sheet(m: ShaderMaterial, k: Vector2i) -> void:
	var from := int(seen[k][0])
	var to_ := int(seen[k][1])
	var tall := (to_ - from + 1) * n_
	var a := Image.create_empty(n_ + 2, tall, false, Image.FORMAT_RGBAF)
	a.fill(Color(-1000, -1000, -1000, -1000))
	var b := Image.create_empty(n_ + 2, tall, false, Image.FORMAT_RGBAF)
	for y in range(from, to_ + 1):
		for x: Array in [[-1, n_ - 1, 1, 0], [0, 0, n_, 1], [1, 0, 1, n_ + 1]]:
			var got: Variant = _block(Vector2i(k.x + x[0], y))
			if got == null: continue
			for i in 2: [a, b][i].blit_rect(got[i], Rect2i(x[1], 0, x[2], n_), Vector2i(x[3], (to_ - y) * n_))
	m.set_shader_parameter("water_t", ImageTexture.create_from_image(a))
	m.set_shader_parameter("run_t", ImageTexture.create_from_image(b))
	m.set_shader_parameter("water_box", Vector4(k.x * side - cell, (to_ + 1) * side, (n_ + 2) * cell, tall * cell))
	m.set_shader_parameter("water_floor", 0.0)


func _find(p: Vector2) -> bool:
	if blocks == "":
		_q = _cell(p)
		_l = levels
		_r = runs
		return _q.x >= 0
	var b := Vector2i((p / side).floor())
	var got: Variant = _block(b)
	if got == null: return false
	_l = got[0]
	_r = got[1]
	_q = Vector2i(clampi(int((p.x - b.x * side) / cell), 0, n_ - 1), clampi(int(((b.y + 1) * side - p.y) / cell), 0, n_ - 1))
	return true


func _cell(p: Vector2) -> Vector2i:
	var q := Vector2i(floori((p.x - box.x) / cell), floori((box.y - p.y) / cell))
	return q if q.x >= 0 and q.y >= 0 and q.x < size.x and q.y < size.y else Vector2i(-1, -1)


## m of water over the ground at p; 0: none
func depth(p: Vector2) -> float:
	if not _find(p): return 0.0
	var c := _l.get_pixelv(_q)
	var e := _r.get_pixelv(_q)
	var f := at(e.b)
	var i := clampi(int(f), 0, 2)
	var a: float = c[i]
	var b: float = c[i + 1]
	if b < -50.0: return e.a
	if a < -50.0: a = b - 2.0
	return maxf(floor_ + lerpf(a, b, f - i) - place.z_at(p), 0.0) + e.a


## how high the water stands there when it is highest (m over the sea), if it ever comes near; else far down
func most(p: Vector2) -> float:
	return -1e5 if not _find(p) else floor_ + _l.get_pixelv(_q).a


## how deep the bed lies under the water the picture itself shows (a lake, a river; m)
func bed(p: Vector2) -> float: return _r.get_pixelv(_q).a if _find(p) else 0.0


## the deepest within 16 m of f: what one has to wade there
func across(f: Vector2) -> float:
	var most := 0.0
	for i in 24: most = maxf(most, depth(f + Vector2.from_angle(i * TAU / 8.0) * (4.0 + 6.0 * (i / 8))))
	return most


## how it runs at p, m/s
func run(p: Vector2) -> Vector2:
	if not _find(p): return Vector2.ZERO
	var c := _r.get_pixelv(_q)
	return Vector2(c.r, c.g) * lerpf(0.5, 1.2, at(c.b) / 3.0)


## what it leaves of the machine's pace
func pace(d: float) -> float: return lerpf(1.0, 0.18, smoothstep(ford, deep, d))
