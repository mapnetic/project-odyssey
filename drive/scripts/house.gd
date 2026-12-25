extends Node3D
## The inside of a real house of the place (data/<place>/stops.json, tools/stops.py: its walls and its door are those of the
## picture): two or three rooms made from its size, the same at each visit. Its own axes: x along it, y across, its door
## in the middle of the side at -y; its floor at 0. The walls toward the viewer are cut low.

const Shape := preload("res://scripts/shape.gd")
const T := 0.24                          # the walls
const TALL := 2.45
const GAP := 0.95                        # a door in a wall inside

const WOOD := Color(0.23, 0.115, 0.05)
const PALE := Color(0.42, 0.27, 0.14)
const CLOTH := [Color(0.40, 0.05, 0.04), Color(0.05, 0.12, 0.26), Color(0.06, 0.20, 0.10), Color(0.45, 0.30, 0.08)]
const LIME := [Color(0.62, 0.60, 0.54), Color(0.36, 0.50, 0.56), Color(0.42, 0.54, 0.40), Color(0.64, 0.52, 0.34)]

var d := {}
var a := 5.0                             # half its length, its width
var b := 3.0
var ang := 0.0
var mid := Vector2.ZERO
var solids: Array[Rect2] = []
var boxes := []                          # what can be searched: {name, at, reach, node, searched, loot}
var rng := RandomNumberGenerator.new()
var _seen: Material
var _scan: Material
var _spent: Material


func to_local2(p: Vector2) -> Vector2:
	return (p - mid).rotated(-ang)


func to_place(p: Vector2) -> Vector2:
	return p.rotated(ang) + mid


func open(house: Dictionary, seed_: int, seen: Material, scan: Material, spent: Material, loot: Callable) -> void:
	d = house
	_seen = seen; _scan = scan; _spent = spent
	rng.seed = seed_
	a = d.half[0]; b = d.half[1]
	mid = Vector2(d.at[0], d.at[1])
	ang = float(d.angle) + (PI if d.door[1] > 0 else 0.0)
	rotation.y = ang
	var s := Shape.new()
	var lime: Color = LIME[rng.randi_range(0, 3)]
	# the walls round it: tall behind, low before the viewer (to the LiDAR all of them tall)
	var x := a - 0.12
	var y := b - 0.12
	_wall(s, Vector2(-x, y), Vector2(x, y), Vector2(0, 1), lime, [])
	_wall(s, Vector2(-x, -y), Vector2(x, -y), Vector2(0, -1), lime, [[x, 0.5]])
	_wall(s, Vector2(-x, -y), Vector2(-x, y), Vector2(-1, 0), lime, [])
	_wall(s, Vector2(x, -y), Vector2(x, y), Vector2(1, 0), lime, [])
	s.flat(-x, x, -y, y, TALL - 0.012, Color.WHITE, 0, 2)
	# the floor: boards
	var n := int(2 * y / 0.22)
	for i in n:
		var c := PALE.darkened(0.12 + 0.16 * rng.randf())
		s.flat(-x, x, -y + i * 2 * y / n, -y + (i + 1) * 2 * y / n, 0.0, c, 4, 1)
	s.flat(-x, x, -y, y, 0.0, PALE, 5, 2)
	x -= T
	y -= T
	# its door, from inside (the LiDAR's); the windows
	_pane(s, Vector2(0, -y), Vector2(1, 0), 0.5, 0.0, 2.0, 3, Vector2(0, 1))
	var three := a > 4.3
	var w := 1.55                                             # half the hall
	var gap := -y * 0.30
	var cells := []
	if three:
		_wall(s, Vector2(-w, -y), Vector2(-w, y), Vector2.ZERO, lime, [[gap + y, GAP * 0.5]])
		_wall(s, Vector2(w, -y), Vector2(w, y), Vector2.ZERO, lime, [[gap + y, GAP * 0.5]])
		cells = [[-w + T * 0.5, w - T * 0.5, "hall"], [-x, -w - T * 0.5, "kitchen"], [w + T * 0.5, x, "bedroom"]]
		if rng.randf() < 0.5:
			cells[1][2] = "bedroom"; cells[2][2] = "kitchen"
	else:
		_wall(s, Vector2(0.9, -y), Vector2(0.9, y), Vector2.ZERO, lime, [[gap + y, GAP * 0.5]])
		cells = [[-x, 0.9 - T * 0.5, "kitchen"], [0.9 + T * 0.5, x, "bedroom"]]
	for c: Array in cells:
		if c[2] != "hall":
			_pane(s, Vector2((c[0] + c[1]) * 0.5, -y), Vector2(1, 0), 0.5, 0.9, 2.0, 2, Vector2(0, 1))
	for m: float in [-1.0, 1.0]:
		_pane(s, Vector2(x * m, 0.1), Vector2(0, 1), 0.45, 0.9, 2.0, 2, Vector2(-m, 0))
	for c: Array in cells:
		call("_" + c[2], s, c[0], c[1], -y, y, gap)
	add_child(s.node(_seen, _scan))
	for k: Dictionary in boxes:
		k["loot"] = loot.call(rng, k.name)


## one wall along p-q (its middle line inside the rectangle's edge), with door gaps [[along, half]]
func _wall(s: Shape, p: Vector2, q: Vector2, out: Vector2, col: Color, gaps: Array) -> void:
	var dir := (q - p).normalized()
	var ly := out.rotated(ang).y
	var across := absf(dir.rotated(ang).x)                     # (1: it runs across the view and hides what is behind)
	var h := TALL if out != Vector2.ZERO and ly > 0.35 else lerpf(1.05, 0.42, across)
	var at := 0.0
	var spans := []
	for k: Array in gaps:
		spans.append([at, k[0] - k[1]])
		at = k[0] + k[1]
	spans.append([at, p.distance_to(q)])
	for k: Array in spans:
		var m: Vector2 = p + dir * k[0]
		var o: Vector2 = p + dir * k[1]
		if out == Vector2.ZERO:
			m -= dir.orthogonal() * T * 0.5
			o += dir.orthogonal() * T * 0.5
		else:
			o -= out * T
		var r := Rect2(m, Vector2.ZERO).expand(o)
		s.box(r.position.x, r.end.x, r.position.y, r.end.y, 0.0, h, col, 0, 1)
		s.flat(r.position.x, r.end.x, r.position.y, r.end.y, h + 0.004, col.darkened(0.62), 0, 1)
		s.box(r.position.x, r.end.x, r.position.y, r.end.y, 0.0, TALL, col, 0, 2)
		solids.append(r)
	if out != Vector2.ZERO:                                    # (whole, for who walks: the door is passed with F)
		solids.append(Rect2(p, Vector2.ZERO).expand(q - out * T))
		for k: Array in gaps:
			var r := Rect2(p + dir * (k[0] - k[1]), Vector2.ZERO).expand(p + dir * (k[0] + k[1]) - out * T)
			s.flat(r.position.x, r.end.x, r.position.y, r.end.y, 0.01, WOOD, 4, 1)
			s.box(r.position.x, r.end.x, r.position.y, r.end.y, 0.0, TALL, col, 0, 2)
	else:
		for k: Array in gaps:                                  # (the lintel, to the LiDAR)
			var r := Rect2(p + dir * (k[0] - k[1]) - dir.orthogonal() * T * 0.5, Vector2.ZERO).expand(p + dir * (k[0] + k[1]) + dir.orthogonal() * T * 0.5)
			s.box(r.position.x, r.end.x, r.position.y, r.end.y, 2.02, TALL, col, 0, 2)
			s.flat(r.position.x, r.end.x, r.position.y, r.end.y, 2.02, col, 0, 2)


func _pane(s: Shape, at: Vector2, dir: Vector2, half: float, z0: float, z1: float, kind: int, inward: Vector2) -> void:
	var p := at + inward * 0.015 - dir * half
	var q := at + inward * 0.015 + dir * half
	s.quad(Vector3(p.x, p.y, z0), Vector3(q.x, q.y, z0), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1), Color.WHITE, kind, Vector3(at.x - inward.x, at.y - inward.y, 1), 2)


## a piece of furniture: its shade on the floor, its body, whether it stops one, whether it can be searched
func _put(s: Shape, r: Rect2, h: float, col: Color, name_ := "", z0 := 0.0) -> void:
	var o := s
	if name_ != "":
		o = Shape.new()
	s.flat(r.position.x - 0.10, r.end.x + 0.10, r.position.y - 0.10, r.end.y + 0.10, 0.006, PALE.darkened(0.62), 4, 1)
	o.box(r.position.x, r.end.x, r.position.y, r.end.y, z0, h, col, 7 if name_ != "" else 4)
	solids.append(r)
	if name_ == "":
		return
	# (its doors or drawers, on the side toward the room's middle: the long side that is farther from the walls)
	var c := r.get_center()
	var dark := col.darkened(0.45)
	if r.size.x > r.size.y:
		var y := r.position.y if c.y > 0.0 else r.end.y
		var e := -0.012 if c.y > 0.0 else 0.012
		for k in 3:
			var x := r.position.x + r.size.x * (k + 0.0) / 2.0
			o.quad(Vector3(x - 0.015, y + e, 0.08), Vector3(x + 0.015, y + e, 0.08), Vector3(x + 0.015, y + e, h - 0.06), Vector3(x - 0.015, y + e, h - 0.06), dark, 4, Vector3(c.x, c.y, h * 0.5), 1)
	o.flat(r.position.x + 0.05, r.end.x - 0.05, r.position.y + 0.05, r.end.y - 0.05, h + 0.006, col.lightened(0.10), 4, 1)
	var n := o.node(_seen, _scan)
	add_child(n)
	boxes.append({"name": name_, "at": c, "rect": r, "node": n, "searched": false})


func spend(i: int) -> void:
	boxes[i].searched = true
	(boxes[i].node.get_node("scan") as MeshInstance3D).material_override = _spent


func _rug(s: Shape, r: Rect2) -> void:
	var c: Color = CLOTH[rng.randi_range(0, 3)]
	var along := r.size.x > r.size.y
	for i in 9:
		var k := c if i % 2 == 0 else [Color(0.55, 0.50, 0.40), c.darkened(0.5), Color(0.5, 0.33, 0.06), Color(0.55, 0.50, 0.40)][(i / 2) % 4] as Color
		var q := Rect2(r.position + Vector2(r.size.x * i / 9.0, 0), Vector2(r.size.x / 9.0, r.size.y)) if along \
			else Rect2(r.position + Vector2(0, r.size.y * i / 9.0), Vector2(r.size.x, r.size.y / 9.0))
		s.flat(q.position.x, q.end.x, q.position.y, q.end.y, 0.012, k, 4, 1)
	s.flat(r.position.x, r.end.x, r.position.y, r.end.y, 0.012, c, 4, 2)


func _chair(s: Shape, p: Vector2, back: Vector2) -> void:
	s.flat(p.x - 0.26, p.x + 0.26, p.y - 0.26, p.y + 0.26, 0.006, PALE.darkened(0.6), 4, 1)
	s.box(p.x - 0.21, p.x + 0.21, p.y - 0.21, p.y + 0.21, 0.38, 0.44, WOOD.lightened(0.1))
	for i: float in [-1.0, 1.0]:
		for j: float in [-1.0, 1.0]:
			s.box(p.x + i * 0.17 - 0.025, p.x + i * 0.17 + 0.025, p.y + j * 0.17 - 0.025, p.y + j * 0.17 + 0.025, 0.0, 0.38, WOOD)
	var q := p + back * 0.19
	var o := back.orthogonal().abs() * 0.21 + back.abs() * 0.02
	s.box(q.x - o.x, q.x + o.x, q.y - o.y, q.y + o.y, 0.44, 0.92, WOOD.lightened(0.05))


func _hall(s: Shape, x0: float, x1: float, _y0: float, y1: float, _gap: float) -> void:
	_rug(s, Rect2(-0.45, _y0 + 0.5, 0.9, y1 - _y0 - 1.6))
	_put(s, Rect2(x0 + 0.25, y1 - 0.58, 1.15, 0.5), 0.55, WOOD, "chest")
	_put(s, Rect2(x1 - 0.95, y1 - 0.45, 0.8, 0.38), 1.55, PALE.darkened(0.2), "cupboard")
	for i in 3:                                               # (boots by the door)
		var p := Vector2(x1 - 0.22, _y0 + 0.35 + i * 0.22)
		s.box(p.x - 0.14, p.x + 0.12, p.y - 0.05, p.y + 0.05, 0.0, 0.11, Color(0.05, 0.04, 0.035))


func _kitchen(s: Shape, x0: float, x1: float, y0: float, y1: float, gap: float) -> void:
	var left := x0 < 0.0 and x1 < 0.95                          # (its door is on its right side)
	var far := x0 if left else x1                              # the outer end
	var e := 1.0 if left else -1.0
	# the stove, tiled, its pipe up; the woodpile
	var st0 := far + e * 0.08
	var r := Rect2(minf(st0, st0 + e * 0.75), y1 - 1.35, 0.75, 1.27)
	_put(s, r, 0.85, Color(0.50, 0.46, 0.38))
	s.box(r.position.x + 0.10, r.end.x - 0.10, r.position.y + 0.15, r.position.y + 0.75, 0.85, 0.875, Color(0.03, 0.03, 0.035))
	s.box(r.position.x + 0.28, r.position.x + 0.44, r.end.y - 0.28, r.end.y - 0.12, 0.85, 2.3, Color(0.06, 0.06, 0.065))
	s.box(r.position.x + 0.22, r.position.x + 0.48, r.position.y + 0.3, r.position.y + 0.56, 0.875, 1.05, Color(0.07, 0.16, 0.28))
	for i in 5:
		s.box(far + e * 0.12 if e > 0 else far - 0.5, far + 0.5 if e > 0 else far - 0.12, r.position.y - 0.55 + i * 0.09, r.position.y - 0.47 + i * 0.09, 0.0, 0.16 + 0.07 * (i % 2), Color(0.30, 0.19, 0.10).darkened(0.1 * (i % 3)))
	# the sideboard behind, the table in the middle with what was left on it
	var sx := far + e * 1.35
	_put(s, Rect2(minf(sx, sx + e * 1.3), y1 - 0.52, 1.3, 0.45), 0.92, Color(0.36, 0.42, 0.36), "sideboard")
	var c := Vector2((x0 + x1) * 0.5 - e * 0.25, lerpf(y0, y1, 0.36))
	c.x = clampf(c.x, x0 + 1.0, x1 - 1.0) if x1 - x0 > 2.0 else c.x
	s.flat(c.x - 0.72, c.x + 0.72, c.y - 0.50, c.y + 0.50, 0.007, PALE.darkened(0.6), 4, 1)
	s.box(c.x - 0.6, c.x + 0.6, c.y - 0.38, c.y + 0.38, 0.70, 0.75, Color(0.60, 0.57, 0.50))
	for i: float in [-1.0, 1.0]:
		for j: float in [-1.0, 1.0]:
			s.box(c.x + i * 0.52 - 0.03, c.x + i * 0.52 + 0.03, c.y + j * 0.30 - 0.03, c.y + j * 0.30 + 0.03, 0.0, 0.70, WOOD)
	solids.append(Rect2(c - Vector2(0.6, 0.38), Vector2(1.2, 0.76)))
	s.box(c.x - 0.18, c.x + 0.10, c.y - 0.05, c.y + 0.07, 0.75, 0.85, Color(0.50, 0.28, 0.10))          # bread
	s.box(c.x + 0.28, c.x + 0.36, c.y + 0.08, c.y + 0.16, 0.75, 0.86, Color(0.10, 0.25, 0.45))           # a mug
	_chair(s, c + Vector2(0.15, 0.62), Vector2(0, 1))
	_chair(s, c + Vector2(-0.25, -0.64), Vector2(0, -1))


func _bedroom(s: Shape, x0: float, x1: float, y0: float, y1: float, _gap: float) -> void:
	var left := x0 < 0.0 and x1 < 0.95
	var far := x0 if left else x1
	var e := 1.0 if left else -1.0
	_rug(s, Rect2((x0 + x1) * 0.5 - 0.55, y0 + 0.55, 1.1, minf(2.2, y1 - y0 - 1.6)))
	# the bed along the outer end, its cover half thrown aside
	var bx := far + e * 0.08
	var r := Rect2(minf(bx, bx + e * 1.25), y1 - 2.15, 1.25, 2.05)
	_put(s, r, 0.40, WOOD)
	var c: Color = CLOTH[rng.randi_range(0, 3)]
	s.box(r.position.x + 0.05, r.end.x - 0.05, r.position.y + 0.06, r.end.y - 0.06, 0.40, 0.56, Color(0.62, 0.60, 0.55))
	s.box(r.position.x + 0.03, r.end.x - 0.03, r.position.y + 0.04, r.position.y + 1.25, 0.50, 0.61, c)
	s.quad(Vector3(r.position.x + 0.03, r.position.y + 1.25, 0.615), Vector3(r.end.x - 0.03, r.position.y + 0.85, 0.615), Vector3(r.end.x - 0.03, r.position.y + 1.25, 0.615), Vector3(r.position.x + 0.03, r.position.y + 1.26, 0.615), c.lightened(0.25), 4, Vector3(0, 0, -9), 1)
	s.box(r.position.x + 0.2, r.end.x - 0.2, r.end.y - 0.50, r.end.y - 0.12, 0.56, 0.68, Color(0.70, 0.68, 0.64))
	s.box(r.position.x, r.end.x, r.end.y - 0.05, r.end.y, 0.0, 0.95, WOOD.darkened(0.15))
	# the wardrobe, a night table, the television under its cloth
	var wx := far + e * 1.55
	var room := absf((x1 if left else x0) - wx)
	var wide := clampf(room - 0.1, 0.7, 1.25)
	_put(s, Rect2(minf(wx, wx + e * wide), y1 - 0.62, wide, 0.55), 1.95, WOOD.lightened(0.08), "wardrobe")
	var tx := far + e * 0.1
	_put(s, Rect2(minf(tx, tx + e * 0.45), y0 + 0.25, 0.45, 0.8), 0.62, PALE.darkened(0.3), "chest of drawers")
	s.box(minf(tx, tx + e * 0.38), maxf(tx, tx + e * 0.38), y0 + 0.40, y0 + 0.88, 0.63, 1.02, Color(0.05, 0.05, 0.055))


## where one may stand: out of the walls and the furniture
func hold(p: Vector2, r := 0.24) -> Vector2:
	var q := to_local2(p)
	for i in 3:
		for s: Rect2 in solids:
			var n := q.clamp(s.position, s.end)
			var away := q - n
			var k := away.length()
			if k >= r:
				continue
			if k > 1e-4:
				q = n + away / k * r
			else:                                             # (inside it: out by the nearest side)
				var w := [q.x - s.position.x, s.end.x - q.x, q.y - s.position.y, s.end.y - q.y]
				match w.find(w.min()):
					0: q.x = s.position.x - r
					1: q.x = s.end.x + r
					2: q.y = s.position.y - r
					3: q.y = s.end.y + r
	return to_place(q)


func by_door() -> Vector2:
	return to_place(Vector2(0, -b + 0.12 + T + 0.45))


func near(p: Vector2) -> int:
	var q := to_local2(p)
	var best := -1
	var least := 0.95
	for i in boxes.size():
		var k: float = q.distance_to(q.clamp(boxes[i].rect.position, boxes[i].rect.end))
		if k < least:
			least = k
			best = i
	return best
