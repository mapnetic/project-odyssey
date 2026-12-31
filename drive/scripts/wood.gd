extends RefCounted
## The forest grown over the place in forty years (Adrian: "a forest over the whole zone", "can't we put the trees there after the render?", "I'll want us
## to deforest and arrive at the map as it is now"): tools/wood/'s trees, each one by itself, laid into a square's picture on another thread as it is read.
## Drawn it costs what the map costs. Where trees fall only that piece is laid anew, over the untouched map. The machine can wade through it, slowly
## (its battery does not run down yet: Adrian, "leave it infinite"); the round drones open the old roads (X) and the houses' yards (I).

const N := 768                           # dots a side of a square
const SIDE := 76.8
const DOT := 0.1
const ROW := 7                           # numbers a tree: sprite, x, y, u, v, height, does something stand before it
const STEP := 1.25                       # m between two sizes of a sprite
const SIZES := 12
const CELL := 6.0
const TREE := 3.4                        # m: lower ones are bushes, no hindrance
const SLOW := 0.24                       # how fast the machine goes in it, of its pace
const LANE := 5.5                        # m on each side of a road the drones clear
const PARCEL := 48.0                     # m a side of a parcel of the clearing plan (plan.gd)
const YARD := 25.0                       # m round a house

var wide: RefCounted                     # wide.gd
var dir := ""
var on := false                          # there is one here, and it stands
var count := 0
var t := PackedFloat32Array()
var up := PackedByteArray()              # 1: it stands
var squares := {}                        # Vector2i: {of: its trees, turn, pic, hide, shade; bare, stands: without trees}
var parcels := {}                        # Vector2i: how many trees of it still stand
var grid := {}                           # Vector2i, cells of CELL m: the trees in it
var sheet: Image
var sp := []
var forms := {}                          # sprite * SIZES + size: [picture, its shape for `hide`, its shade's, foot x, foot y]
var gate := Mutex.new()                  # (over `forms`; each square has one of its own)
var round_ := Vector3.ZERO               # its middle, how wide
var waits := PackedInt32Array()          # to be felled with the next piece
var ready_ := []                         # what a thread has laid: [square, turn, picture, hide, shade]
var falling := PackedInt32Array()
var job := -1
var warm := -1
var near_old := 0.0
var told := {"laid": 0, "ms": 0.0, "piece_ms": 0.0, "fell": 0, "pieces": 0}


func _init(w: RefCounted, d: String) -> void:
	wide = w
	dir = d + "/w"
	if not FileAccess.file_exists(dir + "/wood.json"): return
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/wood.json"))
	count = int(js.count)
	round_ = Vector3(js.round[0], js.round[1], js.round[2])
	t = FileAccess.get_file_as_bytes(dir + "/trees.bin").decompress(count * ROW * 4, FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	up.resize(count)
	up.fill(1)
	sheet = Image.new()
	sheet.load_webp_from_buffer(FileAccess.get_file_as_bytes(dir + "/sprites.webp"))
	sheet.convert(Image.FORMAT_RGBA8)
	sp = js.sprites
	for q: Array in js.squares: squares[Vector2i(int(q[0]), int(q[1]))] = {"of": PackedInt32Array(), "turn": -1, "one": Mutex.new()}
	var need := {}
	for i in count:
		var c := Vector2i((Vector2(t[i * ROW + 1], t[i * ROW + 2]) / CELL).floor())
		if not grid.has(c): grid[c] = PackedInt32Array()
		grid[c].append(i)
		var q := _parcel(i)
		parcels[q] = parcels.get(q, 0) + 1
		for k: Vector2i in _touched(i): squares[k].of.append(i)
		need[int(t[i * ROW]) * 32 + _size(t[i * ROW + 5])] = 1
	on = true
	if OS.get_cmdline_user_args().has("--bare"): return
	var keys := need.keys()                                  # (their pictures at once, on all the threads, while the rest of the game loads)
	warm = WorkerThreadPool.add_group_task(func(n: int) -> void: _form(keys[n] / 32, keys[n] % 32), keys.size(), -1, true)


func _parcel(i: int) -> Vector2i: return Vector2i((Vector2(t[i * ROW + 1], t[i * ROW + 2]) / PARCEL).floor())


func _touched(i: int) -> Array:              # the squares its picture lies on
	var r := _box(i)
	var a := Vector2i((r.position / SIDE).floor())
	var b := Vector2i((r.end / SIDE).floor())
	var got := []
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if squares.has(Vector2i(x, y)): got.append(Vector2i(x, y))
	return got


func _box(i: int) -> Rect2:                  # on the picture, m
	var o := i * ROW
	var q: Array = sp[int(t[o])]
	var s := (_size(t[o + 5]) * STEP) / 10.0 * DOT
	return Rect2(t[o + 3] - q[4] * s, t[o + 4] - (q[3] - q[5]) * s, q[2] * s, q[3] * s).grow(0.2)


func _size(high: float) -> int: return clampi(roundi(high / STEP), 1, SIZES)


func _form(n: int, size: int) -> Array:
	var key := n * 32 + size
	gate.lock()
	var had: Variant = forms.get(key)
	gate.unlock()
	if had != null: return had
	var q: Array = sp[n]
	var im := sheet.get_region(Rect2i(int(q[0]), int(q[1]), int(q[2]), int(q[3])))
	var s := size * STEP / 10.0
	im.resize(maxi(2, roundi(q[2] * s)), maxi(2, roundi(q[3] * s)), Image.INTERPOLATE_LANCZOS if s < 1.0 else Image.INTERPOLATE_CUBIC)
	# half as fine: how far south of the ground behind each dot it stands (wide.gd's hide), and its shade on the ground
	var small := im.duplicate() as Image
	small.resize(maxi(1, im.get_width() / 2), maxi(1, im.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	var w := small.get_width()
	var h := small.get_height()
	var by := small.get_data()
	var sb := PackedByteArray(); sb.resize(w * h * 2)
	var hb := PackedByteArray(); hb.resize(w * h * 2)
	var fb := PackedByteArray(); fb.resize(w * h)
	var db := PackedByteArray(); db.resize(w * h)
	for y in h:
		var high: float = maxf(q[5] * s * 0.5 - y, 0.0) * 0.2 / wide.SP
		var step := clampi(roundi(high / wide.hide_step), 0, 255)
		var o := y * w
		for n_ in range(o, o + w):
			var a := by[n_ * 4 + 3]
			if a < 64: continue
			if a > 114 and high > 0.2 and maxi(by[n_ * 4], by[n_ * 4 + 1]) > 21:
				sb[n_ * 2 + 1] = 255
				fb[n_] = step
			else:
				hb[n_ * 2 + 1] = 255
				db[n_] = mini(a * 3 / 2, 255)
	var shape := Image.create_from_data(w, h, false, Image.FORMAT_LA8, sb)
	var far := Image.create_from_data(w, h, false, Image.FORMAT_R8, fb)
	var shade := Image.create_from_data(w, h, false, Image.FORMAT_LA8, hb)
	var dark := Image.create_from_data(w, h, false, Image.FORMAT_R8, db)
	var got := [im, shape, far, shade, dark, q[4] * s, q[5] * s]
	gate.lock()
	forms[key] = got
	gate.unlock()
	return got


# --- laid into a square (on another thread)

## a square just read, its houses in it: the trees over it. Gives its picture back, with what stands in it and the shade
func lay(k: Vector2i, turn: int, im: Image, hide: Image, ground: Image) -> Array:
	if not on: return []
	var s: Dictionary = squares[k]
	s.one.lock()
	if s.turn != turn or not s.has("pic"):
		var t0 := Time.get_ticks_usec()
		if im.get_width() != N: im.resize(N, N, Image.INTERPOLATE_LANCZOS)
		s.bare = im
		s.stands = hide.duplicate()
		if s.stands.get_width() != N / 2: s.stands.resize(N / 2, N / 2, Image.INTERPOLATE_NEAREST)
		s.ground = ground
		s.pic = im.duplicate()
		s.hide = s.stands.duplicate()
		s.shade = Image.create_empty(N / 2, N / 2, false, Image.FORMAT_R8)
		s.turn = turn
		_lay(k, s, Rect2i(0, 0, N, N))
		told.laid += 1
		told.ms = maxf(told.ms, (Time.get_ticks_usec() - t0) / 1000.0)
	var got := [s.pic.duplicate(), s.hide.duplicate(), s.shade.duplicate(), s.get("ver", 0)]
	s.one.unlock()
	return got


## a piece of a square anew: the map, and every tree over it that stands, from the north to the south
func _lay(k: Vector2i, s: Dictionary, r: Rect2i) -> void:
	var r2 := Rect2i(r.position / 2, r.size / 2)
	s.pic.blit_rect(s.bare, r, r.position)
	s.hide.blit_rect(s.stands, r2, r2.position)
	s.shade.fill_rect(r2, Color(0, 0, 0))
	var u0 := k.x * SIDE
	var v1 := (k.y + 1) * SIDE
	for i: int in s.of:
		if up[i] == 0: continue
		var o := i * ROW
		var f := _form(int(t[o]), _size(t[o + 5]))
		var at := Vector2i(roundi((t[o + 3] - u0) / DOT - f[5]), roundi((v1 - t[o + 4]) / DOT - f[6]))
		var all := Rect2i(at, f[0].get_size())
		var cut := all.intersection(r)
		if cut.size.x <= 0 or cut.size.y <= 0: continue
		var im: Image = f[0] if t[o + 6] < 0.5 else _behind(f[0], at, t[o + 2], s)
		s.pic.blend_rect(im, Rect2i(cut.position - at, cut.size), cut.position)
		var at2 := Vector2i(floori(at.x / 2.0), floori(at.y / 2.0))
		var c2 := Rect2i(at2, f[1].get_size()).intersection(r2)
		if c2.size.x <= 0 or c2.size.y <= 0: continue
		var from := Rect2i(c2.position - at2, c2.size)
		s.shade.blit_rect_mask(f[4], f[3], from, c2.position)
		if t[o + 6] < 0.5: s.hide.blit_rect_mask(f[2], f[1], from, c2.position)


## one that has a house or an old tree before it: without what that hides
func _behind(im: Image, at: Vector2i, y: float, s: Dictionary) -> Image:
	var by := im.get_data()
	var w := im.get_width()
	var h := im.get_height()
	var st: PackedByteArray = s.stands.get_data()
	var gy: PackedFloat32Array = s.ground.get_data().to_float32_array()
	var low: int = s.ground.get_width()
	var step: float = wide.hide_step
	for b in range(0, h, 2):
		var py := (at.y + b) / 2
		if at.y + b < 0 or py >= N / 2: continue
		for a in range(0, w, 2):
			var px := (at.x + a) / 2
			if at.x + a < 0 or px >= N / 2: continue
			var far := st[py * (N / 2) + px] * step
			if far < 1.2 or gy[py * low / (N / 2) * low + px * low / (N / 2)] - far > y - 1.0: continue
			for e in range(b, mini(b + 2, h)):
				for c in range(a, mini(a + 2, w)): by[(e * w + c) * 4 + 3] = 0
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, by)


# --- what stands, what falls

## the trees that stand within r of p
func at(p: Vector2, r: float, high := TREE) -> PackedInt32Array:
	var got := PackedInt32Array()
	if not on or p.distance_to(Vector2(round_.x, round_.y)) > round_.z + r: return got
	var a := Vector2i(((p - Vector2(r, r)) / CELL).floor())
	var b := Vector2i(((p + Vector2(r, r)) / CELL).floor())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			for i: int in grid.get(Vector2i(x, y), PackedInt32Array()):
				if up[i] == 1 and t[i * ROW + 5] >= high and p.distance_squared_to(Vector2(t[i * ROW + 1], t[i * ROW + 2])) < r * r: got.append(i)
	return got


## how deep in it the machine stands, 0..1
func depth(p: Vector2) -> float: return smoothstep(1.0, 7.0, float(at(p, 7.0).size())) if on else 0.0


## a drone passes on a road, or round a house (its middle given): what it reaches falls
func open(p: Vector2, r := LANE) -> void:
	for i in at(p, r, 0.0): if not waits.has(i): waits.append(i)


func sweep(mid: Vector2, p: Vector2) -> void:
	var a := (p - mid).angle()
	for i in at(mid, YARD, 0.0):
		if not waits.has(i) and absf(wrapf((Vector2(t[i * ROW + 1], t[i * ROW + 2]) - mid).angle() - a, -PI, PI)) < 0.22: waits.append(i)


## where one comes to it by the roads' round (drive.gd's start): just before its edge
func edge(way: PackedVector2Array, from: int) -> int:
	if not on or way.is_empty(): return from
	for n in way.size():
		var i := posmod(from - n, way.size())
		if way[i].distance_to(Vector2(round_.x, round_.y)) < round_.z + 12.0: continue
		return i
	return from


## all of it there, or none
func stand(yes: bool) -> void:
	if count == 0: return
	for s: Dictionary in squares.values(): s.one.lock()
	on = yes
	up.fill(1)
	_count()
	waits.clear()
	for s: Dictionary in squares.values():
		s.turn = -1
		s.one.unlock()


## what the drones could not reach in a parcel (a tree against a wall)
func clear_(k: Vector2i) -> void:
	for i in count: if up[i] and _parcel(i) == k and not waits.has(i): waits.append(i)


func restore(was: PackedByteArray) -> void:                  # (plan.gd: a game kept)
	if was.size() != count: return
	close()
	falling.clear()
	stand(true)
	for s: Dictionary in squares.values(): s.one.lock()
	up = was
	_count()
	for s: Dictionary in squares.values(): s.one.unlock()


func _count() -> void:
	for k: Vector2i in parcels: parcels[k] = 0
	if on: for i in count: if up[i]: parcels[_parcel(i)] += 1


func live(dt: float) -> void:                # (each frame)
	near_old = maxf(0.0, near_old - dt)
	if job >= 0:
		if not WorkerThreadPool.is_task_completed(job): return
		WorkerThreadPool.wait_for_task_completion(job)
		job = -1
		for r: Array in ready_:
			var q: Variant = wide.laid.get(r[0])
			if q == null or q.turn != r[1]: continue
			var pic: Image = r[2]
			if pic.get_width() != q.pic.get_width(): continue        # (read again by now, for another width)
			(q.pic as ImageTexture).update(pic)
			q.hide = r[3]
			q.mat.set_shader_parameter("hide_t", ImageTexture.create_from_image(r[3]))
			q.mat.set_shader_parameter("wood_shade_t", ImageTexture.create_from_image(r[4]))
			if near_old <= 0.0:
				wide.near_old = true
				near_old = 1.5
		ready_.clear()
		for i: int in falling: wide.fell.one(mini(int(t[i * ROW]) / 24, 2) if int(t[i * ROW]) / 24 != 3 else 3, Vector2(t[i * ROW + 1], t[i * ROW + 2]), t[i * ROW + 5])
		told.fell += falling.size()
		falling.clear()
	if waits.is_empty() or not on: return
	falling = waits.slice(0, 60)                             # (so many at once)
	waits = waits.slice(falling.size())
	var pieces := {}
	for i: int in falling:
		if up[i]: parcels[_parcel(i)] -= 1
		up[i] = 0
		for k: Vector2i in _touched(i): pieces[k] = (pieces[k] as Rect2).merge(_box(i)) if pieces.has(k) else _box(i)
	var width := {}
	for k: Vector2i in pieces: width[k] = wide.laid[k].pic.get_width() if wide.laid.get(k) != null else 0
	job = WorkerThreadPool.add_task(_pieces.bind(pieces, width))


func _pieces(pieces: Dictionary, width: Dictionary) -> void:
	for k: Vector2i in pieces:
		var s: Dictionary = squares[k]
		s.one.lock()
		if s.has("pic") and s.turn >= 0: _piece(k, s, pieces[k], width[k])
		s.one.unlock()


func _piece(k: Vector2i, s: Dictionary, b: Rect2, wide_: int) -> void:
	var t0 := Time.get_ticks_usec()
	var x := floori((b.position.x - k.x * SIDE) / DOT / 2.0) * 2
	var y := floori(((k.y + 1) * SIDE - b.end.y) / DOT / 2.0) * 2
	var r := Rect2i(x, y, ceili(b.size.x / DOT / 2.0) * 2 + 2, ceili(b.size.y / DOT / 2.0) * 2 + 2).intersection(Rect2i(0, 0, N, N))
	if r.size.x <= 0 or r.size.y <= 0: return
	_lay(k, s, r)
	s.ver = s.get("ver", 0) + 1
	told.pieces += 1
	if wide_ > 0:
		var pic: Image = s.pic.duplicate()
		while pic.get_width() > wide_: pic.shrink_x2()
		pic.generate_mipmaps()
		ready_.append([k, s.turn, pic, s.hide.duplicate(), s.shade.duplicate()])
	told.piece_ms = maxf(told.piece_ms, (Time.get_ticks_usec() - t0) / 1000.0)


func close() -> void:
	if job >= 0: WorkerThreadPool.wait_for_task_completion(job)
	job = -1
	if warm >= 0: WorkerThreadPool.wait_for_group_task_completion(warm)
	warm = -1
