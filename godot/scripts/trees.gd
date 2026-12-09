extends RefCounted
## The trees as what flies among them meets them: each a crown round its trunk, a cone for a conifer, a dome for a
## broadleaf, a ball for a bush, from its record (the LiDAR's: lidar.json's trees, tools/export_lidar.py): the shape
## its LiDAR points lie on (shaders/lidar_trees.gdshader: inside it or on it), which the white lines join where the
## trees turn red (lidar_hulls.gdshader), so what is seen is what is hit (Adrian, 9 Dec: the vegetation collidable).
## A trunk under the crown (a conifer's, a broadleaf's; a bush has none). The records read on another thread when
## the scene opens (some 21 MB); trees found near a place by a grid of CELL m squares, made for a chunk the first
## time a place in it is asked about. Places: the scene's (x east, y north, z up).

const CELL := 25.0                  # m: the grid's squares
const CROWN_MOST := 12.75           # m: the widest crown a record can hold (its byte: 0.05 m)
const TRUNK := 0.25                 # m: a trunk's radius
const RECORD := 8                   # bytes a record: x, y (uint16 of unit m, from x0 east, from y1 south), h (0.25 m),
                                    # r (0.05 m), kind (1 conifer, 2 bush, else broadleaf), species

var count := 0                      # the records (0: none, the scene has no LiDAR data)
var ground := Callable()            # the ground's height at a place (x, y): what the trees stand on
var _x0 := 0.0
var _y1 := 0.0
var _unit := 0.5
var _size := 500.0                  # m: a chunk's side
var _cnx := 0
var _cny := 0
var _per := 20                      # squares a chunk's side
var _chunks: Array = []             # per chunk: [its first record, its records]
var _path := ""
var _bytes: PackedByteArray         # the records, once read
var _got: PackedByteArray           # (read on the other thread, not yet taken)
var _task := -1
var _grids := {}                    # chunk -> [starts (a square's first in ids, and one past the last), ids]
var _feet := {}                     # record -> the ground under its trunk (as asked for: FEET_KEEP at most)
const FEET_KEEP := 50000


## The trees' records in a scene's folder (its lidar.json, read: data), read on another thread from now. False when
## the scene has none.
func open(dir: String, data: Dictionary) -> bool:
	if not data.has("trees") or not data.has("chunk"):
		return false
	var t: Dictionary = data.trees
	if int(t.width) * 4 != 2048 * RECORD or int(t.per) != 2:     # (a row of the texture: 2048 records, end to end)
		push_error("lidar.json's trees are not laid out as trees.gd reads them")
		return false
	count = int(t.count)
	_x0 = data.x0
	_y1 = data.y1
	_unit = data.unit
	_size = data.chunk.size
	_cnx = int(data.chunk.nx)
	_cny = int(data.chunk.ny)
	_per = maxi(1, roundi(_size / CELL))
	_chunks = data.chunk.trees
	_path = dir.path_join(t.file)
	_task = WorkerThreadPool.add_task(_load, false, "the trees' records")
	return true


func _load() -> void:                   # (on another thread)
	_got = FileAccess.get_file_as_bytes(_path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)


## The records read (not waited for: false while they are being read).
func ready() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_settle()
	return _task < 0 and count > 0


## The records' bytes (RECORD a record; as the LiDAR's texture holds them), waited for if they are being read.
func bytes() -> PackedByteArray:
	_settle()
	return _bytes


func _settle() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_bytes = _got
	_got = PackedByteArray()
	if _bytes.size() < count * RECORD:
		push_error("%s is not the size lidar.json says" % _path)
		count = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:    # (not let go while being read)
		WorkerThreadPool.wait_for_task_completion(_task)


## The ground under a tree's trunk (t: its record, tree(id)), kept once asked for.
func foot(id: int, t: PackedFloat32Array) -> float:
	if not _feet.has(id):
		if _feet.size() >= FEET_KEEP:
			_feet.clear()
		_feet[id] = ground.call(t[0], t[1])
	return _feet[id]


## A tree: x, y (its trunk), h (its height), r (its crown's radius), kind.
func tree(id: int) -> PackedFloat32Array:
	var o := id * RECORD
	return PackedFloat32Array([_x0 + _bytes.decode_u16(o) * _unit, _y1 - _bytes.decode_u16(o + 2) * _unit,
			_bytes[o + 4] * 0.25, _bytes[o + 5] * 0.05, _bytes[o + 6]])


## The trees whose crowns come within reach (m, across) of a place (x, y), as their records' indices. None while
## the records are being read.
func near(x: float, y: float, reach: float) -> PackedInt32Array:
	var found := PackedInt32Array()
	if not ready():
		return found
	var out := reach + CROWN_MOST
	var j0 := maxi(0, floori((x - out - _x0) / CELL))
	var j1 := mini(_cnx * _per - 1, floori((x + out - _x0) / CELL))
	var i0 := maxi(0, floori((_y1 - y - out) / CELL))
	var i1 := mini(_cny * _per - 1, floori((_y1 - y + out) / CELL))
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			@warning_ignore("integer_division")
			var g := _grid(i / _per * _cnx + j / _per)
			var s := (i % _per) * _per + j % _per
			var starts: PackedInt32Array = g[0]
			var ids: PackedInt32Array = g[1]
			for k in range(starts[s], starts[s + 1]):
				var o := ids[k] * RECORD
				var dx := _x0 + _bytes.decode_u16(o) * _unit - x
				var dy := _y1 - _bytes.decode_u16(o + 2) * _unit - y
				var most := reach + _bytes[o + 5] * 0.05
				if dx * dx + dy * dy < most * most:
					found.append(ids[k])
	return found


func _grid(c: int) -> Array:            # a chunk's trees by the squares their trunks are in
	if _grids.has(c):
		return _grids[c]
	var first: int = _chunks[c][0]
	var n: int = _chunks[c][1]
	var cx0 := _x0 + (c % _cnx) * _size
	@warning_ignore("integer_division")
	var cy1 := _y1 - (c / _cnx) * _size
	var square := PackedInt32Array()
	square.resize(n)
	var starts := PackedInt32Array()
	starts.resize(_per * _per + 1)
	for t in n:
		var o := (first + t) * RECORD
		var j := clampi(floori((_x0 + _bytes.decode_u16(o) * _unit - cx0) / CELL), 0, _per - 1)
		var i := clampi(floori((cy1 - (_y1 - _bytes.decode_u16(o + 2) * _unit)) / CELL), 0, _per - 1)
		square[t] = i * _per + j
		starts[square[t] + 1] += 1
	for s in _per * _per:
		starts[s + 1] += starts[s]
	var ids := PackedInt32Array()
	ids.resize(n)
	var fill := starts.duplicate()
	for t in n:
		ids[fill[square[t]]] = first + t
		fill[square[t]] += 1
	_grids[c] = [starts, ids]
	return _grids[c]


## How far a place is outside a tree (m; below 0: inside it), and the way out of it there (east, north, up): its
## crown (a cone from its top down to a quarter of its height; a ball; a dome over the crown's top, cut a little under
## its middle: the shapes lidar_trees.gdshader lays the points on, its points inside them or on them), or its trunk
## under the crown. foot: the ground under the trunk.
func outside(t: PackedFloat32Array, foot: float, p: Vector3) -> Vector4:
	var across := Vector2(p.x - t[0], p.y - t[1])
	var rho := across.length()
	var way := across / rho if rho > 1e-4 else Vector2(1.0, 0.0)
	var h := t[2]
	var r := maxf(t[3], 0.1)
	var u := p.z - foot                 # its height over the foot
	var best: Vector4
	var under := 0.0                    # the crown's lowest, over the foot (the trunk's top)
	if int(t[4]) == 1:                  # a cone: its top at h, its rim (r) at a quarter of h
		var side := Vector2(0.75 * h, r).normalized()    # the side's normal (out, up)
		var down := Vector2(r, -0.75 * h).normalized()   # along it, down from the top (out, up)
		var q := Vector2(rho, u - h)    # from the top
		under = 0.25 * h
		if q.dot(down) < 0.0 and q.dot(side) > 0.0:      # over the top, outside: to the top itself
			var n := q.normalized()
			best = Vector4(way.x * n.x, way.y * n.x, n.y, q.length())
		else:
			best = Vector4(way.x * side.x, way.y * side.x, side.y, q.dot(side))
			if under - u > best.w:      # under its rim: its base
				best = Vector4(0.0, 0.0, -1.0, under - u)
	else:
		var a := 0.5 * h if int(t[4]) == 2 else minf(0.38 * h, 1.2 * r)   # half its height, its middle's height
		var mid := 0.5 * h if int(t[4]) == 2 else h - a
		var q := Vector2(rho, u - mid)
		var f := Vector2(rho / r, (u - mid) / a).length()
		if f < 1e-4:
			best = Vector4(0.0, 0.0, 1.0, -minf(r, a))
		else:
			var n := Vector2(rho / (r * r), (u - mid) / (a * a)).normalized()
			best = Vector4(way.x * n.x, way.y * n.x, n.y, q.length() * (f - 1.0) / f)
		if int(t[4]) != 2:              # a dome: cut 0.6 of the way down from its middle
			under = mid - 0.6 * a
			if under - u > best.w:
				best = Vector4(0.0, 0.0, -1.0, under - u)
	if u > -1.0 and u < under and rho - TRUNK < best.w:  # its trunk, under the crown
		best = Vector4(way.x, way.y, 0.0, rho - TRUNK)
	return best


## Where a ball (a place p, so wide: radius) is in trees: the way out of each it is in, and how deep (east, north,
## up; the depth), the deepest first. None while the records are being read.
func touching(p: Vector3, radius: float) -> Array[Vector4]:
	var found: Array[Vector4] = []
	for id in near(p.x, p.y, radius):
		var t := tree(id)
		var under := foot(id, t)
		if p.z > under + t[2] + radius or p.z < under - radius:
			continue
		var o := outside(t, under, p)
		if o.w < radius:
			found.append(Vector4(o.x, o.y, o.z, radius - o.w))
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	return found
