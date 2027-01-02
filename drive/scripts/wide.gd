extends "res://scripts/place.gd"
## A place too large to be held at once (Adrian, 29 Dec 2026: "make the game load the squares while driving"): tools/squares.py's. The squares of the
## picture round the screen, and those the car is coming to, are read on other threads and laid one a frame; those left behind are let go. The ground
## the same, in its own blocks. Where no square is rendered yet the whole is seen, from far, soft.

const ALL := ["sky_at", "car", "who", "xray", "open_k", "walk", "walk_t", "way_t", "way_box", "way_y", "flow", "water_time"]      # what every square is told each frame
const AHEAD := 2.6                       # s: what will be on the screen then is asked for now
const ROUND := 26.0                      # m more on each side
const BLOCKS := 160                      # of ground, kept
const Houses := preload("res://scripts/houses.gd")
const Wood := preload("res://scripts/wood.gd")
const Fell := preload("res://scripts/fell.gd")
const Water := preload("res://scripts/water.gd")
const NEAR := 2                          # squares a side of the small window the car's own shaders read

var side := 76.8
var low := 192
var hc := 128                            # cells of height a block, of surfaces
var fc := 256
var floor_ := 0.0
var middle := Vector2.ZERO
var land: PackedFloat32Array
var known := {}                          # Vector2i: the squares there are
var solid_ground := {}                   # Vector2i: the blocks there are
var ground := {}                         # Vector2i: [bytes, when last asked]
var laid := {}                           # Vector2i: {node, mat, hide, gy, light}, or null: asked for
var got := []
var gate := Mutex.new()
var jobs := []                           # the reading under way, on the other threads
var coarse := {}                         # Vector2i: the squares there are at 0.1 m a dot too (s10/: a trial, key X)
var at_ten := false                      # (those shown instead)
var lost := false                        # the roads are gone under the grass (tools/lost.py: s/i_j_lost.webp), but where they are mended:
var done := {}                           # Vector2i: a square's [picture of it: red mended, green cleared; its texture]
const DONE := 64                         # dots a side of it
var most := 1 << 14                       # dots a side of a square, no more: from afar they are read smaller
var water: RefCounted                    # water.gd, where a stream is reckoned
var coarser := false                     # a trial, key F7: 0.2 m a dot from near too (Adrian, 1 Jan 2027: "the ground at a lower resolution... so that we cover more of it")
var over := false                        # (the game closes: read no more)
var holder := Node3D.new()
var below := []                          # the materials of what lies under the squares: the place at 0.4 m a dot (tools/mid.py), and all the land
var fell: Fell                           # their woods, cut
var wood: Wood                           # the forest over it
var houses: Houses                       # those that are built again
var flat_quad := ArrayMesh.new()
var make: Callable                       # drive.gd's _mat, for a square's shader
var mid: MeshInstance3D
var near_at := Vector2i(1 << 20, 0)
var near_old := true
var win := Vector4(0, 0, 1, 1)           # what tex.hide, .ground_y, .light cover now
var none := {}                           # (in place of a square that is not there)
var tick := 0
var told := {"laid": 0, "most": 0, "late": 0, "ms": 0.0, "blocks": 0}      # (for the trials)


func open(dir: String) -> bool:
	var js := FileAccess.get_file_as_string(dir + "/place.json")
	if js.is_empty(): return false
	d = JSON.parse_string(js)
	d.dir = dir
	side = d.side; hide_step = d.hide_step; low = int(d.low); hc = int(d.heights); fc = int(d.fine); floor_ = d.floor
	middle = Vector2(d.middle[0], d.middle[1])
	u0 = d.far[0]; v0 = d.far[1]; size = d.far[2]
	y0 = d.land[1] - d.land[2] * (d.land[4] - 1)
	d.px = [int(size / 0.05), int(d.far[3] / 0.05)]
	for k: String in d.squares:
		var a := k.split("_")
		known[Vector2i(int(a[0]), int(a[1]))] = d.squares[k]
	for f: String in DirAccess.get_files_at(dir + "/s10") if DirAccess.dir_exists_absolute(dir + "/s10") else PackedStringArray():
		var a := f.get_basename().split("_")
		if f.ends_with(".bin"): coarse[Vector2i(int(a[0]), int(a[1]))] = true
	for b: Array in d.blocks: solid_ground[Vector2i(int(b[0]), int(b[1]))] = b[2] if b.size() > 2 else floor_      # (each its own, where the place is joined of tiles)
	land = FileAccess.get_file_as_bytes(dir + "/land.bin").decompress(int(d.land[3] * d.land[4]) * 4, FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	height = land                                        # (drive.gd: is there a place at all?)
	zmin = z_at(middle)
	for p in d.loop: loop.append(Vector2(p[0], p[1]))
	houses = Houses.new(self, dir)
	fell = Fell.new(self, dir)
	wood = Wood.new(self, dir)
	var w := Water.new()
	if w.open(self, dir): water = w
	none.hide = Image.create_empty(768, 768, false, Image.FORMAT_R8)
	none.gy = Image.create_empty(low, low, false, Image.FORMAT_RF)
	none.light = Image.create_empty(low, low, false, Image.FORMAT_R8)
	none.light.fill(Color(1, 1, 1))
	tex.hide = ImageTexture.create_from_image(Image.create_empty(768 * NEAR, 768 * NEAR, false, Image.FORMAT_R8))
	tex.ground_y = ImageTexture.create_from_image(Image.create_empty(low * NEAR, low * NEAR, false, Image.FORMAT_RF))
	tex.light = ImageTexture.create_from_image(Image.create_empty(low * NEAR, low * NEAR, false, Image.FORMAT_R8))
	return true


## the pictures' own nodes, under the game's; every one on the view's plane, which goes with the car's depth
func show_in(game: Node3D, mat: Callable) -> void:
	make = mat
	game.add_child(holder)
	var up := Vector3(0, CP, -SP) * side
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(side, 0, 0), Vector3(side, 0, 0) + up, Vector3.ZERO, Vector3(side, 0, 0) + up, up])
	flat_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var im := _image(d.dir + "/far.webp")
	im.generate_mipmaps()
	var q := QuadMesh.new()
	q.size = Vector2(d.far[2], d.far[3])
	var m: ShaderMaterial = make.call("far")
	m.set_shader_parameter("map_t", ImageTexture.create_from_image(im))
	m.render_priority = 2                                    # (drawn after the squares: only where there is none)
	below.append(m)
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.rotation.x = deg_to_rad(-35)
	n.position = _on(Vector2(u0 + d.far[2] / 2.0, v0 + d.far[3] / 2.0)) + Vector3(0, -SP, -CP) * 5.0
	holder.add_child(n)
	_mid()


## the whole place at 0.4 m a dot, always there under its squares: what is seen while they are read (Adrian: "squares flicker when I zoom in and out")
func _mid() -> void:
	if not FileAccess.file_exists(d.dir + "/mid.webp"): return
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(d.dir + "/mid.json"))
	var n := int(t.across)
	var one := 1.0 / n
	var in_: float = 0.5 / (n * float(t.dots))               # (half a dot in: its neighbours in the picture are not its neighbours here)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in t.squares.size():
		var at := _on(Vector2(t.squares[i][0], t.squares[i][1]) * side)
		var c := Vector2(i % n, i / n) * one
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(at + Vector3(q.x, q.y * CP, -q.y * SP) * side)
			uv.append(c + Vector2(lerpf(in_, one - in_, q.x), lerpf(one - in_, in_, q.y)))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m: ShaderMaterial = make.call("far")
	var im := _image(d.dir + "/mid.webp")
	if wood.on:                                              # (the forest in it, whole)
		im.convert(Image.FORMAT_RGB8)
		var dots := int(t.dots)
		for i in t.squares.size():
			var f := "%s/w/mid_%d_%d.webp" % [d.dir, int(t.squares[i][0]), int(t.squares[i][1])]
			if not FileAccess.file_exists(f): continue
			var one_ := _image(f)
			one_.convert(Image.FORMAT_RGB8)
			if one_.get_width() != dots: one_.resize(dots, dots)
			im.blit_rect(one_, Rect2i(0, 0, dots, dots), Vector2i(i % n, i / n) * dots)
	m.set_shader_parameter("map_t", ImageTexture.create_from_image(im))
	m.render_priority = 1
	below.append(m)
	var q := MeshInstance3D.new()
	q.mesh = mesh
	q.material_override = m
	q.position = Vector3(0, -SP, -CP) * 2.5
	holder.add_child(q)
	mid = q


func org() -> Vector3:
	return Vector3(middle.x, middle.y, zmin)


func _on(uv: Vector2) -> Vector3:
	return Vector3(uv.x - middle.x, 0, 0) + Vector3(0, CP, -SP) * (uv.y - middle.y * SP - zmin * CP)


## at: the screen's middle on the picture; half: half of what it shows; go: how fast it moves there; car: where the car is on it
func live(at: Vector2, half: Vector2, go: Vector2, car_uv: Vector2, pos: Vector2) -> void:
	tick += 1
	var t := Time.get_ticks_usec()
	var see := Rect2(at - half, half * 2.0)
	# (384 m across is 0.1 m a dot on a 4K screen, 768 a dot of 0.2; back to the finer ones a little sooner)
	var need := 1 << 14 if half.x < 150.0 else 768 if half.x < (370.0 if most < 768 else 400.0) else 384
	if coarser: need = mini(need, 384)
	if need != most:
		most = need
		_again()
	var want := see.merge(Rect2(see.position + go * AHEAD, see.size)).grow(ROUND)
	var keep := want.grow(side * 0.35)
	var a := Vector2i((want.position / side).floor())
	var b := Vector2i((want.end / side).floor())
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			var k := Vector2i(i, j)
			if known.has(k) and not laid.has(k):
				laid[k] = null
				jobs.append(WorkerThreadPool.add_task(_fetch.bind(k)))
	for j: int in jobs.duplicate():
		if WorkerThreadPool.is_task_completed(j):
			WorkerThreadPool.wait_for_task_completion(j)
			jobs.erase(j)
	for n in 4 if most < 768 else 1:                         # (the small ones are light: four a frame)
		gate.lock()
		var one: Dictionary = got.pop_front() if not got.is_empty() else {}
		gate.unlock()
		if not one.is_empty(): _lay(one)
	for k: Vector2i in laid.keys():
		if laid[k] == null:
			if see.intersects(Rect2(Vector2(k) * side, Vector2(side, side))): told.late += 1        # (seen before it is there)
		elif not keep.intersects(Rect2(Vector2(k) * side, Vector2(side, side))):
			laid[k].node.queue_free()
			laid.erase(k)
	told.most = maxi(told.most, laid.size())
	var c := Vector2i((car_uv / side).round())
	if c != near_at or near_old: _near(c)
	# the ground the car is coming to: a block a frame
	var here := Vector2i((pos / side).floor())
	var k2 := here + Vector2i(tick % 3 - 1, (tick / 3) % 3 - 1)
	if solid_ground.has(k2): _block(k2)
	if ground.size() > BLOCKS and tick % 60 == 0:
		var old := ground.keys()
		old.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return ground[x][1] < ground[y][1])
		for k: Vector2i in old.slice(0, BLOCKS / 4): ground.erase(k)
	told.ms = maxf(told.ms, (Time.get_ticks_usec() - t) / 1000.0)


## the same squares at 0.05 m a dot, or at 0.1 (Adrian, 30 Dec 2026: "make a trial at 10 cm"); each stays until the other is read
func change() -> void:
	at_ten = not at_ten
	_again()


func again() -> void: _again()


func _again() -> void:
	for k: Vector2i in laid:
		if laid[k] != null and (_wants(k) != laid[k].kind or laid[k].turn != houses.turned.get(k, 0) or wood.squares.has(k) and laid[k].wooded != wood.on): jobs.append(WorkerThreadPool.add_task(_fetch.bind(k)))


## before the game or the place ends: a thread still reading when all is taken down never came back, and the window stayed
func close() -> void:
	over = true
	for j: int in jobs: WorkerThreadPool.wait_for_task_completion(j)
	jobs.clear()
	wood.close()


## which of its pictures a square should show now
func _wants(k: Vector2i) -> Vector2i:
	return Vector2i(int(at_ten and coarse.has(k)), most)


func _fetch(k: Vector2i) -> void:            # (on another thread)
	if over: return
	var kind := _wants(k)
	var f: String = "%s/%s/%d_%d" % [d.dir, "s10" if kind.x else "s", k.x, k.y]
	var r := {"k": k, "kind": kind, "turn": houses.turned.get(k, 0)}
	var woods: bool = wood.on and wood.squares.has(k)
	var near: bool = houses.patches.has(k) or woods
	for n: String in ["", "_under", "_lost"]:
		if n != "" and not FileAccess.file_exists(f + n + ".webp"): continue
		var im := _image(f + n + ".webp")
		im.convert(Image.FORMAT_RGBA8)
		if n == "" and near:
			if FileAccess.file_exists(f + ".png"):
				r.hide = _image(f + ".png")
				r.hide.convert(Image.FORMAT_R8)
			houses.lay(k, im, r.get("hide"))
			if woods:
				var gy_ := FileAccess.get_file_as_bytes(f + ".bin").decompress(low * low * 5, FileAccess.COMPRESSION_DEFLATE).slice(0, low * low * 4)
				var got_ := wood.lay(k, r.turn, im, r.hide, Image.create_from_data(low, low, false, Image.FORMAT_RF, gy_))
				if not got_.is_empty():
					im = got_[0]
					r.hide = got_[1]
					r.shade = got_[2]
					r.ver = got_[3]
		while im.get_width() > kind.y: im.shrink_x2()
		im.generate_mipmaps()
		r["pic" + n] = im
	if FileAccess.file_exists(f + ".bin"):
		var by := FileAccess.get_file_as_bytes(f + ".bin").decompress(low * low * 5, FileAccess.COMPRESSION_DEFLATE)
		r.gy = Image.create_from_data(low, low, false, Image.FORMAT_RF, _edges(by.slice(0, low * low * 4)))
		r.light = Image.create_from_data(low, low, false, Image.FORMAT_R8, by.slice(low * low * 4))
		if not r.has("hide"):
			r.hide = _image(f + ".png")
			r.hide.convert(Image.FORMAT_R8)
		if r.hide.get_width() > kind.y: r.hide.resize(kind.y, kind.y, Image.INTERPOLATE_NEAREST)
	gate.lock()
	got.append(r)
	gate.unlock()


## The ground of a square was smoothed by itself, which flattened it in the last two rows at its north and south edges (0.7 m from one square to the next: a step
## in the water's shore): there as the rows further in go on.
func _edges(by: PackedByteArray) -> PackedByteArray:
	for e: Array in [[0, 1], [low - 1, -1]]:
		for x in low:
			var a := by.decode_float(((e[0] + 2 * e[1]) * low + x) * 4)
			var d := clampf((a - by.decode_float(((e[0] + 6 * e[1]) * low + x) * 4)) / 4.0, -0.7, 0.7)
			by.encode_float(((e[0] + e[1]) * low + x) * 4, a + d)
			by.encode_float((e[0] * low + x) * 4, a + d * 2.0)
	return by


func _lay(r: Dictionary) -> void:
	var k: Vector2i = r.k
	if not laid.has(k): return
	if r.kind != _wants(k) or r.turn != houses.turned.get(k, 0) or wood.squares.has(k) and (r.has("shade") != wood.on or r.get("ver", 0) != wood.squares[k].get("ver", 0) and wood.on):              # (changed while it was read)
		jobs.append(WorkerThreadPool.add_task(_fetch.bind(k)))
		return
	var was: Texture2D = laid[k].pic if laid[k] != null and laid[k].turn != r.turn else null
	if laid[k] != null: laid[k].node.queue_free()
	var fine: bool = r.has("gy") and r.has("pic_under")
	if not fine: r.merge(none)
	var m: ShaderMaterial = make.call("square")
	for s_: Variant in laid.values():                        # (what all of them are told each frame it knows from the first: else the clouds and the machine's shadow blinked)
		if s_ == null: continue
		for p: String in ALL: m.set_shader_parameter(p, s_.mat.get_shader_parameter(p))
		break
	m.set_shader_parameter("win", Vector4(k.x * side, k.y * side, side, side))
	var pic := ImageTexture.create_from_image(r.pic)
	m.set_shader_parameter("map_t", pic)
	if fine: m.set_shader_parameter("under_t", ImageTexture.create_from_image(r.pic_under))
	for n: Array in [["hide_t", r.hide], ["ground_y_t", r.gy], ["light_t", r.light]]:
		m.set_shader_parameter(n[0], ImageTexture.create_from_image(n[1]) if fine else null)
	m.set_shader_parameter("fine", 1.0 if fine else 0.0)
	if water and fine and water.near(Vector2(k) * side, side): water.give(m, k)
	m.set_shader_parameter("wooded", 1.0 if r.has("shade") else 0.0)
	if r.has("shade"): m.set_shader_parameter("wood_shade_t", ImageTexture.create_from_image(r.shade))
	if fine and r.has("pic_lost"): m.set_shader_parameter("lost_t", ImageTexture.create_from_image(r.pic_lost))
	if done.has(k): m.set_shader_parameter("done_t", done[k][1])
	m.set_shader_parameter("lost", 1.0 if lost and fine and r.has("pic_lost") else 0.0)
	var q := MeshInstance3D.new()
	q.mesh = flat_quad
	q.material_override = m
	q.position = _on(Vector2(k) * side)
	holder.add_child(q)
	if fell.dress(k, m): pass
	elif was:                              # (a house was built on: bit by bit)
		m.set_shader_parameter("was_t", was)
		m.set_shader_parameter("born", 0.0)
		var tw := q.create_tween()
		tw.tween_property(m, "shader_parameter/born", 1.0, 1.6)
		tw.tween_callback(m.set_shader_parameter.bind("was_t", null))
	laid[k] = {"pic": pic, "node": q, "mat": m, "hide": r.hide, "gy": r.gy, "light": r.light, "fine": fine, "kind": r.kind, "turn": r.turn, "lost": r.has("pic_lost"), "wooded": r.has("shade")}
	told.laid += 1
	if absi(k.x - near_at.x) <= NEAR and absi(k.y - near_at.y) <= NEAR: near_old = true


## the squares round the car in one small window, for what is drawn on them: the car, its tracks, the dust
func _near(c: Vector2i) -> void:
	near_at = c
	near_old = false
	var from := c - Vector2i(1, 1)
	win = Vector4(from.x * side, from.y * side, side * NEAR, side * NEAR)
	for n: Array in [["hide", "hide", 768], ["ground_y", "gy", low], ["light", "light", low]]:
		var px: int = n[2]
		var all := Image.create_empty(px * NEAR, px * NEAR, false, none[n[1]].get_format())
		for j in NEAR:
			for i in NEAR:
				var s: Variant = laid.get(from + Vector2i(i, j))
				var im: Image = (s if s != null else none)[n[1]]
				if im.get_width() != px:                      # (a square of 0.07 m a dot)
					im = im.duplicate()
					im.resize(px, px, Image.INTERPOLATE_NEAREST)
				all.blit_rect(im, Rect2i(0, 0, px, px), Vector2i(i * px, (NEAR - 1 - j) * px))
		(tex[n[0]] as ImageTexture).update(all)


func _block(k: Vector2i) -> PackedByteArray:
	if ground.has(k):
		ground[k][1] = tick
		return ground[k][0]
	var w := hc + 2
	var s := fc + 2
	var b := FileAccess.get_file_as_bytes("%s/g/%d_%d.bin" % [d.dir, k.x, k.y]).decompress(w * w * 2 + s * s * 2, FileAccess.COMPRESSION_DEFLATE)
	ground[k] = [b, tick]
	told.blocks += 1
	return b


func z_at(p: Vector2) -> float:
	var k := Vector2i((p / side).floor())
	if not solid_ground.has(k):
		var a := clampf((p.x - d.land[0]) / d.land[2], 0.0, d.land[3] - 1.001)
		var b := clampf((d.land[1] - p.y) / d.land[2], 0.0, d.land[4] - 1.001)
		var i := int(a) + int(b) * int(d.land[3])
		var w := int(d.land[3])
		return lerpf(lerpf(land[i], land[i + 1], a - int(a)), lerpf(land[i + w], land[i + w + 1], a - int(a)), b - int(b))
	var g := _block(k)
	var n := hc + 2
	var q := (p / side - Vector2(k)) * hc + Vector2(0.5, 0.5)            # (one cell more on each side)
	var x := int(q.x)
	var y := int(q.y)
	var o := (y * n + x) * 2
	return solid_ground[k] + lerpf(lerpf(g.decode_u16(o), g.decode_u16(o + 2), q.x - x), lerpf(g.decode_u16(o + n * 2), g.decode_u16(o + n * 2 + 2), q.x - x), q.y - y) * 0.01


func surface_at(p: Vector2) -> int:
	var s := road_at(p)
	if s == 0 or not lost: return s
	var c := _done(p)
	return s if c.r > 0.5 else 2 if c.g > 0.5 else 0


## of a road at p: 0 there is none, 1 lost, 2 cleared, 3 as it should be
func state_at(p: Vector2) -> int:
	if road_at(p) == 0: return 0
	if not lost: return 3
	var c := _done(p)
	return 3 if c.r > 0.5 else 2 if c.g > 0.5 else 1


## the roads gone or there, as they are in the picture
func lose(on: bool) -> void:
	lost = on
	for k: Vector2i in laid:
		if laid[k] != null: laid[k].mat.set_shader_parameter("lost", 1.0 if on and laid[k].lost else 0.0)


func mended_at(p: Vector2) -> bool: return _done(p).r > 0.5


func _done(p: Vector2) -> Color:
	var q := Vector2(p.x, p.y * SP + z_at(p) * CP) / side
	var k := Vector2i(q.floor())
	if not done.has(k): return Color.BLACK
	return done[k][0].get_pixel(clampi(int((q.x - k.x) * DONE), 0, DONE - 1), clampi(int((1.0 - q.y + k.y) * DONE), 0, DONE - 1))


## the road mended (0) or cleared (1) round a point of the ground, r m far
func mark(p: Vector2, r: float, what: int) -> void:
	var at := Vector2(p.x, p.y * SP + z_at(p) * CP)
	var cell := side / DONE
	var far := Vector2(r, r * SP) + Vector2(cell, cell) * 2.0
	var a := Vector2i(((at - far) / side).floor())
	var b := Vector2i(((at + far) / side).floor())
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			var k := Vector2i(i, j)
			if not known.has(k): continue
			var new := not done.has(k)
			if new:
				var im := Image.create_empty(DONE, DONE, false, Image.FORMAT_RG8)
				done[k] = [im, ImageTexture.create_from_image(im)]
			var c := Vector2(at.x / cell - i * DONE, (j + 1) * DONE - at.y / cell)
			var f := far / cell
			for y in range(maxi(0, int(c.y - f.y)), mini(DONE, int(c.y + f.y) + 1)):
				for x in range(maxi(0, int(c.x - f.x)), mini(DONE, int(c.x + f.x) + 1)):
					var e := ((Vector2(x, y) + Vector2(0.5, 0.5) - c) * cell / Vector2(1.0, SP)).length()
					var v := clampf(0.5 + (r - e) / 4.0, 0.0, 1.0)            # (soft over 4 m: the grass goes bit by bit)
					var c0: Color = done[k][0].get_pixel(x, y)
					if v > c0[what]:
						c0[what] = v
						done[k][0].set_pixel(x, y, c0)
			done[k][1].update(done[k][0])
			if new and laid.get(k) != null: laid[k].mat.set_shader_parameter("done_t", done[k][1])


func road_at(p: Vector2) -> int:
	var k := Vector2i((p / side).floor())
	if not solid_ground.has(k): return 0
	var q := (p / side - Vector2(k)) * fc
	return _block(k)[(hc + 2) * (hc + 2) * 2 + (int(q.y) + 1) * (fc + 2) + int(q.x) + 1]


func free_at(p: Vector2) -> float:
	var s := 6.0
	var k := Vector2i((p / side).floor())
	if solid_ground.has(k):
		var g := _block(k)
		var n := fc + 2
		var q := (p / side - Vector2(k)) * fc + Vector2(0.5, 0.5)
		var x := int(q.x)
		var y := int(q.y)
		var o := (hc + 2) * (hc + 2) * 2 + n * n + y * n + x
		s = lerpf(lerpf(g[o], g[o + 1], q.x - x), lerpf(g[o + n], g[o + n + 1], q.x - x), q.y - y) / 20.0 - 6.4
	for e: Array in extra:
		var q := ((p - e[0]) as Vector2).rotated(-e[2]).abs() - (e[1] as Vector2)
		s = minf(s, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0))
	var l: Array = d.land                                    # (the end of the map)
	return minf(s, minf(minf(p.x - l[0], l[0] + l[2] * l[3] - p.x), minf(p.y - y0, l[1] - p.y)) - 12.0)


func hidden(p: Vector2, over: float) -> bool:
	var uv := Vector2(p.x, p.y * SP + (z_at(p) + over) * CP) / side
	var k := Vector2i(uv.floor())
	var s: Variant = laid.get(k)
	if s == null or not s.fine: return false
	var q := Vector2(uv.x - k.x, 1.0 - (uv.y - k.y))
	var w: int = s.hide.get_width()
	var h: float = s.hide.get_pixel(clampi(int(q.x * w), 0, w - 1), clampi(int(q.y * w), 0, w - 1)).r * 255.0 * hide_step
	if h <= 0.3: return false
	return s.gy.get_pixel(clampi(int(q.x * low), 0, low - 1), clampi(int(q.y * low), 0, low - 1)).r - h < p.y - 0.4


## is the picture there? (one asked too early is asked again: way.gd)
func known_at(p: Vector2) -> bool:
	var k := Vector2i((Vector2(p.x, p.y * SP + z_at(p) * CP) / side).floor())
	return not known.has(k) or laid.get(k) != null
