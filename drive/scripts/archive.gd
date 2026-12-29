extends Node
## The place as the archive has it, a drawn map (tools/paper.py), and the scanning that uncovers what is really there (Adrian, 29 Dec
## 2026: "a very simple render at first... then with the LiDAR the zone is scanned"). The car's LiDAR turns as it goes, the drone's too:
## rays over the ground, 0.5 m a cell; a house stops them, one of its walls seen gives all of it, the yard behind it is the drone's.
## The ground and the trees stop none (Adrian, 29 Dec 2026, on Magura's slopes, where all below the road's edge stayed paper: "I want the LiDAR to
## detect about the whole zone when the car passes"): a real one's pulses go between the leaves, and come from everywhere the car has been.
## A cell: 0 the paper .. 90 the LiDAR's points alone (too far) .. 255 as it is. shaders/place.gdshader paints it. P: the map away, back

const CAR := 62.0                        # m: how far they see
const DRONE := 45.0
const FACING := 2.6                      # x that, up a slope that lies thin in the picture (it rises toward the eye)
const SURE := 0.88                       # of it: seen well, not only as points
const POINTS := 90
const RAYS := 560                        # a turn
const TURNS := 1.5                       # a second
const STEP := 0.7
const TICK := 1.0 / 15.0
const RISE := 11                         # of 255, a tick

var g: Node
var on := true
var n := 0                               # cells a side, as the heights and tops.png
var wall: PackedByteArray                # m x 5: what stops a ray
var home: PackedInt32Array               # the house there, 0 none
var homes := {}                          # its cells
var bounds := {}                         # and where they lie, in cells
var hits := {}                           # how often a ray met it
var fine: PackedByteArray                # 0: past the road's rendered strip, only points (strip.png; empty: all is rendered)
var aim: PackedByteArray                 # what a cell will be
var got: PackedByteArray                 # what it is
var busy := PackedInt32Array()           # those still on their way
var pic: ImageTexture
var view := SubViewport.new()            # the same on the picture, small: place_scan.gdshader, a piece at a time
var part := ColorRect.new()
var area := Rect2()                      # (of the ground: where cells are changing; what the last seconds had, and these)
var was := Rect2()
var age := 0
var turn := 0.0
var tick := 0.0
var last := Vector3.INF                  # where the last full turn began, and how much of it is done
var done := 0


func open(game: Node, dir: String) -> bool:
	g = game
	if not FileAccess.file_exists(dir + "/scan.png"): return false
	var im := Image.new()
	im.load_png_from_buffer(FileAccess.get_file_as_bytes(dir + "/scan.png"))
	n = im.get_width()
	if n != g.place.hn or n != g.drone.tn: return false
	var b := im.get_data()
	if FileAccess.file_exists(dir + "/strip.png"): fine = g.place._image(dir + "/strip.png").get_data()
	wall.resize(n * n); home.resize(n * n); aim.resize(n * n); got.resize(n * n)
	for i in n * n:
		wall[i] = b[i * 3]
		var h := b[i * 3 + 1] + 256 * b[i * 3 + 2]
		home[i] = h
		if h > 0:
			if not homes.has(h): homes[h] = []
			homes[h].append(i)
	for h: int in homes:
		var r := Rect2(homes[h][0] % n, homes[h][0] / n, 1, 1)
		for i: int in homes[h]: r = r.expand(Vector2(i % n, i / n))
		bounds[h] = r
	pic = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_L8, got))
	var m: ShaderMaterial = g.back_mat
	m.set_shader_parameter("scan_t", pic)
	view.size = Vector2i(g.place.tex.hide.get_size() / 4.0)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	part.material = g._mat("place_scan", Vector3.UP)
	g.mats.erase(part.material)
	part.material.set_shader_parameter("scan_t", pic)
	part.material.set_shader_parameter("size", g.place.size)
	var hs := PackedByteArray()
	hs.resize(n * n)
	for h: int in homes:
		for i: int in homes[h]: hs[i] = 255
	var ht := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_L8, hs))
	for k: ShaderMaterial in [part.material, m]: k.set_shader_parameter("home_t", ht)
	part.size = Vector2(view.size)
	view.add_child(part)
	add_child(view)
	m.set_shader_parameter("seen_t", view.get_texture())
	m.set_shader_parameter("ink_t", ImageTexture.create_from_image(g.place._image(dir + "/paper_ink.png")))
	m.set_shader_parameter("paper_t", ImageTexture.create_from_image(g.place._image(dir + "/paper_tint.jpg")))
	show_it(true)
	return true


func show_it(yes: bool) -> void:
	on = yes
	g.back_mat.set_shader_parameter("paper", 1.0 if on else 0.0)


func cell(q: Vector2) -> int:
	return clampi(int((g.place.y0 + g.place.size - q.y) * n / g.place.size), 0, n - 1) * n + clampi(int((q.x - g.place.u0) * n / g.place.size), 0, n - 1)


func seen(q: Vector2) -> float:                              # 0..1: how much of it is there already
	return got[cell(q)] / 255.0 if on else 1.0


func live(dt: float) -> void:
	var d: Node = g.drone
	var out_: bool = d.out()
	var from: Vector2 = d.p if out_ else g.pos
	var up: float = d.alt if out_ else g.place.z_at(from) + 2.3
	var at := Vector3(from.x, from.y, up)
	if at.distance_to(last) > 1.0:
		last = at
		for j in range(-9, 10):                              # (right round it: too near for the rays)
			for i in range(-9, 10):
				var q := cell(from + Vector2(i, j) * 0.5)
				if i * i + j * j < 84 and aim[q] < 255: _mark(q, 255)
		done = 0
	if done < RAYS * 2:
		var a := Rect2((from.x - g.place.u0) / g.place.size * n, (g.place.y0 + g.place.size - from.y) / g.place.size * n, 0, 0).grow(CAR / g.place.size * n + 3.0)
		a.size.y += CAR * (FACING - 1.0) / g.place.size * n
		a = a.intersection(Rect2(0, 0, n, n))
		area = a if area.size.x == 0.0 else area.merge(a)
	if done < RAYS * 2:                                      # (it stands and has seen all there is: nothing to do)
		var k := clampi(roundi(RAYS * TURNS * dt), 1, 40)
		for i in k:
			_ray(from, up, turn, DRONE if out_ else CAR)
			turn = fposmod(turn + TAU / RAYS, TAU)
		done += k
	tick += dt
	if tick >= TICK:
		tick = fmod(tick, TICK)
		if busy.size(): _grow()


func _ray(from: Vector2, up: float, a: float, reach: float) -> void:
	var c: float = n / g.place.size
	var x: float = (from.x - g.place.u0) * c
	var y: float = (g.place.y0 + g.place.size - from.y) * c
	var dx := cos(a) * STEP * c
	var dy := -sin(a) * STEP * c
	var high: PackedFloat32Array = g.place.height
	var tops: PackedByteArray = g.drone.tops
	var edge := -INF                                         # the steepest line over a wall met so far: what is under it is hidden
	var steps := int(reach / STEP)
	var sure := int(steps * SURE)
	var south := maxf(0.0, -sin(a))
	var over: float = up - g.place.z_at(from)
	for s_ in range(1, int(steps * (FACING if south > 0.2 else 1.0)) + 1):
		x += dx; y += dy
		var i := int(x)
		var j := int(y)
		if i < 0 or j < 0 or i >= n - 1 or j >= n - 1: return
		var q := j * n + i
		var z := high[q] - up
		var r := s_ * STEP
		var s := s_
		if s_ > sure:                                        # (how far off it is in the picture, there)
			var up_: float = south * r - (z + over) * g.Place.CP / g.Place.SP
			s = mini(s_, int(sqrt(r * r * (1.0 - south * south) + up_ * up_) / STEP) + 1)
			if s > steps: break
		if (z + tops[q] * 0.2) / r >= edge - 0.01:
			var k := 255 if s <= sure else POINTS + (255 - POINTS) * (steps - s) / (steps - sure) / 3
			if aim[q] < k: _mark(q, k)
			if aim[q + 1] < k: _mark(q + 1, k)               # (the rays part: their neighbours)
			if aim[q + n] < k: _mark(q + n, k)
			if s_ > steps:
				for o: int in [2, 3]:
					if i + o < n and aim[q + o] < k: _mark(q + o, k)
			var h := home[q]
			if h > 0 and s <= sure and hits.get(h, 0) < 4:
				hits[h] = hits.get(h, 0) + 1
				if hits[h] == 4:
					area = area.merge(bounds[h])
					for w: int in homes[h]:
						if aim[w] < 255: _mark(w, 255)
		if wall[q] > 0: edge = maxf(edge, (z + wall[q] * 0.2) / r)


func _mark(q: int, k: int) -> void:
	if fine.size() and fine[q] == 0:
		k = mini(k, POINTS)
		if aim[q] >= k: return
	if aim[q] == got[q]: busy.append(q)
	aim[q] = k


func _grow() -> void:
	var left := PackedInt32Array()
	for q in busy:
		var v := mini(got[q] + RISE, aim[q])
		got[q] = v
		if v < aim[q]: left.append(q)
	busy = left
	_redraw()
	age += 1
	if busy.is_empty():
		area = Rect2(); was = Rect2()
	elif age > 30:                                           # (a cell is done in 24: older ones are)
		age = 0
		was = area; area = Rect2()
	pic.update(Image.create_from_data(n, n, false, Image.FORMAT_L8, got))


## the piece of the picture over the ground where something changes, with what stands there
func _redraw() -> void:
	var a := area if was.size.x == 0.0 else was if area.size.x == 0.0 else area.merge(was)
	var k: float = g.place.size / n
	var high: float = g.place.size * g.Place.SP
	var most := -INF
	var least := INF
	for j in 13:                                             # (on a slope it lies far up or down the picture)
		for i in 13:
			var q := Vector2(g.place.u0 + (a.position.x + a.size.x * i / 12.0) * k, g.place.y0 + g.place.size - (a.position.y + a.size.y * j / 12.0) * k)
			var v: float = q.y * g.Place.SP + g.place.z_at(q) * g.Place.CP - g.place.v0
			most = maxf(most, v); least = minf(least, v)
	var top: float = 1.0 - (most + 34.0 * g.Place.CP) / high
	var low: float = 1.0 - (least - 8.0) / high
	var s := Vector2(view.size)
	var r := Rect2(Vector2(a.position.x / n, top) * s, Vector2(a.size.x / n, low - top) * s).intersection(Rect2(Vector2.ZERO, s))
	r = Rect2(r.position.floor(), r.size.ceil())
	if r.size.x < 1.0 or r.size.y < 1.0: return
	part.position = r.position
	part.size = r.size
	part.material.set_shader_parameter("part", Vector4(r.position.x / s.x, r.position.y / s.y, r.size.x / s.x, r.size.y / s.y))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
