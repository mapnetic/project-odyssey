extends RefCounted
## The road ahead of the car, opened through the woods that hide it (Adrian, 29 Dec 2026: the woods stay whole, and what hides the road "becomes transparent
## where the car goes"): a point every 5 m along the place's roads, those before the car opened one by one, as far as its speed asks, closed again behind it.

const STEP := 5.0
const MOST := 14                 # (place.gdshader's way[])
const BACK := 3
const CELL := 9.0

var place: RefCounted
var at := PackedVector2Array()   # the roads' points
var next := []                   # of each, those it goes on to
var open := PackedFloat32Array() # how far each is open
var hid := PackedByteArray()     # is it behind something? 0: not asked yet, 1 no, 2 yes
var cells := {}                  # Vector2i (of CELL m): which of them are there
var path := []                   # the points round the car, from behind it to the farthest ahead
var out: Array[Vector4] = []
var box := Vector4.ZERO
var mid := 0.0                   # the y their picture's green is told from
var view := SubViewport.new()    # their picture (way_mask.gdshader)
var mask := ShaderMaterial.new()


func _init(p: RefCounted, host: Node) -> void:
	place = p
	view.size = Vector2i(96, 96)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mask.shader = preload("res://shaders/way_mask.gdshader")
	var all := ColorRect.new()
	all.size = Vector2(view.size)
	all.material = mask
	view.add_child(all)
	host.add_child(view)
	var ends := []
	for r: Array in p.d.roads:
		var line := PackedVector2Array()
		for q: Array in r: line.append(Vector2(q[0], q[1]))
		var len_ := 0.0
		for i in line.size() - 1: len_ += line[i].distance_to(line[i + 1])
		if len_ < 0.5: continue
		var k := maxi(1, roundi(len_ / STEP))
		var first := at.size()
		var i := 0
		var gone := 0.0
		for j in k + 1:
			var want := len_ * j / k
			while i < line.size() - 2 and gone + line[i].distance_to(line[i + 1]) < want:
				gone += line[i].distance_to(line[i + 1])
				i += 1
			at.append(line[i].move_toward(line[i + 1], want - gone))
			next.append([])
			if j > 0:
				next[first + j].append(first + j - 1)
				next[first + j - 1].append(first + j)
		ends.append(first)
		ends.append(first + k)
	for i in at.size():
		var c := Vector2i((at[i] / CELL).floor())
		if not cells.has(c): cells[c] = PackedInt32Array()
		cells[c].append(i)
	for e: int in ends:                                      # (where a road ends, the one that goes on from there)
		for j in _round(at[e]):
			if j != e and not j in next[e] and at[j].distance_to(at[e]) < 3.0:
				next[e].append(j)
				next[j].append(e)
	open.resize(at.size())
	hid.resize(at.size())


func _round(p: Vector2) -> PackedInt32Array:                 # those within CELL m, and some more
	var c := Vector2i((p / CELL).floor())
	var got := PackedInt32Array()
	for y in range(-1, 2):
		for x in range(-1, 2):
			if cells.has(c + Vector2i(x, y)): got.append_array(cells[c + Vector2i(x, y)])
	return got


func _hidden(i: int) -> bool:
	if hid[i] == 0 and not place.known_at(at[i]): return false
	if hid[i] == 0: hid[i] = 2 if place.hidden(at[i], 0.4) else 1
	return hid[i] == 2


## on: is one at the wheel?
func live(pos: Vector2, dir: Vector2, speed: float, on: bool, dt: float) -> void:
	var near := -1
	var best := 81.0
	for i in _round(pos):
		var d := at[i].distance_squared_to(pos)
		if d < best:
			best = d
			near = i
	if near >= 0 and (path.is_empty() or path.find(near) != BACK or (path.size() > BACK + 1 and (at[path[BACK + 1]] - at[near]).dot(dir) < 0.0)):
		path = _walk(near, -dir, BACK)
		path.reverse()
		path.append(near)
		while path.size() < BACK + 1: path.push_front(path[0])
		path.append_array(_walk(near, dir, MOST - BACK - 1))
	var reach := clampf(18.0 + speed * 2.0, 20.0, 45.0) if on and near >= 0 else 0.0
	out.clear()
	var any := false
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for k in path.size():
		var i: int = path[k]
		var want := 0.0
		if k >= BACK - 1 and _hidden(i): want = clampf((reach - (k - BACK) * STEP) / 8.0, 0.0, 1.0)
		open[i] = lerpf(open[i], want, 1.0 - exp(-dt * (4.0 if want > open[i] else 3.0)))
		if open[i] < 0.004: open[i] = 0.0
		var q := Vector2(at[i].x, at[i].y * 0.573576436 + place.z_at(at[i]) * 0.819152044)
		out.append(Vector4(q.x, q.y, at[i].y, open[i]))
		if open[i] > 0.0:
			any = true
			lo = lo.min(q)
			hi = hi.max(q)
	mid = pos.y
	box = Vector4(lo.x - 11.0, lo.y - 11.0, hi.x + 11.0, hi.y + 11.0) if any else Vector4(1, 1, 0, 0)


## the points one comes to from i, going along dir
func _walk(i: int, dir: Vector2, most: int) -> Array:
	var got := []
	var was := -1
	while got.size() < most:
		var to := -1
		var best := -0.35 if was < 0 else -0.9
		for j: int in next[i]:
			if j == was or j in got: continue
			var c := (at[j] - at[i]).normalized().dot(dir) if at[j].distance_to(at[i]) > 0.3 else 1.0
			if c > best:
				best = c
				to = j
		if to < 0: break
		if at[to].distance_to(at[i]) > 0.3: dir = (at[to] - at[i]).normalized()
		was = i
		i = to
		got.append(i)
	return got


func give(m: ShaderMaterial) -> void:
	var a := out.duplicate()
	while a.size() < MOST: a.append(a[-1] if a.size() else Vector4.ZERO)
	var any := box.z > box.x
	if any:
		mask.set_shader_parameter("way", a)
		mask.set_shader_parameter("way_box", box)
		mask.set_shader_parameter("way_y", mid)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	m.set_shader_parameter("way_t", view.get_texture())
	m.set_shader_parameter("way_box", box)
	m.set_shader_parameter("way_y", mid)
