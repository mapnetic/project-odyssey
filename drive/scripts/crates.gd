extends RefCounted
## What the walking machine carries: four containers on its back (Adrian, 1 Jan 2027: "the materials in containers... and we leave one at a time and it
## empties bit by bit?"). B: the hindmost slides off behind it and is let down on two cables; V: one that stands near is taken up again. What is in one
## on the ground the two round drones build the houses near it with (balls.gd, houses.gd); the old roads are mended from the nearest, or from those on
## board. Each that is set down makes the machine lighter: its weight is what g.tons says. They are used once (Adrian: "for good, of a single use... and
## they disappear after they are emptied"): one that is begun stays where it is, and emptied it folds up and is gone; V takes up only a full one.

const MOST := 4
const FULL := 3.0                        # t of materials in one
const BARE := 0.5                        # t: itself
const LONG := 1.112                      # its length and the gap to the next, in the machine's own measure (a third of a metre)
const FRONT := 0.915                     # where the first one begins, there; how high they stand
const UP := 0.56
const AFT := -4.35                       # where it hangs when it is let down
const SLIDES := 1.3                      # s along the bed; down to the ground:
const DOWN := 2.4
const FOLDS := 2.6                       # s: an empty one, until it is gone
const NEAR := 30.0                       # m from the machine to one it can take up
const SERVES := 70.0                     # m from one to a house built out of it
const ROADS := 120.0                     # m from one to a road mended out of it
const ROAD := 0.02                       # t for a point of a road (5 m)
const HALF := Vector2(1.7, 3.6)          # m: half its length, its width

var s: RefCounted                        # spider.gd
var g: Node
var all := []                            # {has (t), slot (-1: on the ground, -2: gone), fold (s since it was emptied), pos, yaw, look, nodes..}
var moves := {}                          # {box, down, t}
var root := Node3D.new()
var cables := []
var clock := 0
var told := {"down": 0, "up": 0, "built": 0.0, "roads": 0.0}


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	g.add_child(root)
	for k in MOST: _new(k)
	var wire := BoxMesh.new()
	wire.size = Vector3(0.10, 0.10, 1.0)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.05, 0.05, 0.05)
	for i in 2: cables.append(_put(wire, dark))
	if OS.get_cmdline_user_args().has("--tons"):
		var t: float = g.tons
		fill(ceili(t / (FULL + BARE)))
		g.tons = t
	else: fill(MOST)


func _new(k: int) -> Dictionary:
	var b := {"has": FULL, "slot": k, "fold": 0.0, "pos": Vector2.ZERO, "yaw": 0.0, "look": k, "on": [], "mats": []}
	var mesh: Mesh = s.skin.mesh.get("box%d" % (k % MOST)) if s.skin.on else null
	for i in 2:                                          # on board: itself, what throws its shadow
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = s.shade if i else s.skin.cover_mat
		n.layers = s.LAYER if i else 1
		n.extra_cull_margin = 60.0
		s.hull.add_child(n)
		b.on.append(n)
	if s.skin.on:                                        # on the ground, and on its way there
		b.mats = [s.skin.dress(s.balls._own("machine"), "cover"), s.balls._own("mark")]
		b.node = _put(mesh, b.mats[0])
		b.shadow = _put(ArrayMesh.new(), b.mats[1])
	all.append(b)
	return b


func _put(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.visible = false
	n.extra_cull_margin = 20.0
	root.add_child(n)
	return n


## so many on board, full, the others nowhere (the beginning of a game; a trial)
func fill(n: int) -> void:
	moves = {}
	for k in all.size():
		all[k].has = FULL
		all[k].fold = 0.0
		all[k].slot = k if k < n else -2
	_weigh()
	_show()


## one more, found full on the way (finds.gd); none but the first four (a new game)
func add(p: Vector2, yaw: float) -> Dictionary:
	var b := _new(all.size())
	b.slot = -1
	b.pos = p
	b.yaw = yaw
	_shadow(b)
	_show()
	return b


func only() -> void:
	while all.size() > MOST:
		var b: Dictionary = all.pop_back()
		for n: Node in b.on: n.queue_free()
		if b.has("node"):
			b.node.queue_free()
			b.shadow.queue_free()


func aboard() -> Array: return all.filter(func(b: Dictionary) -> bool: return b.slot >= 0)
func standing() -> Array: return all.filter(func(b: Dictionary) -> bool: return b.slot == -1)


func _weigh() -> void:
	g.tons = 0.0
	for b in aboard(): g.tons += BARE + b.has


# --- set down, taken up

func down() -> void:                                         # (B)
	if not moves.is_empty() or s.glide.now != 0: return
	var on := aboard()
	if on.is_empty():
		s.rolls.tell("No container on board" + ("" if standing().is_empty() else ". V: take one up again"))
		return
	var at: Variant = _spot()
	if at is String:
		s.rolls.tell(at)
		return
	on.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.slot > b.slot)
	moves = {"box": on[0], "down": true, "t": 0.0}      # (where: reckoned anew once it stands still)


func up() -> void:                                           # (V)
	if not moves.is_empty() or s.glide.now != 0: return
	var on := aboard()
	var best := {}
	var begun := false
	for b in standing(): if b.pos.distance_to(g.pos) < NEAR and b.has < FULL - 0.001: begun = true
	for b in standing(): if b.pos.distance_to(g.pos) < NEAR and b.has >= FULL - 0.001 and (best.is_empty() or b.pos.distance_to(_behind()) < best.pos.distance_to(_behind())): best = b
	if best.is_empty():
		s.rolls.tell("It is begun: it stays here" if begun else "No container within %d m" % NEAR)
		return
	if s.balls.job.has("build") and is_same(s.balls.job.box, best):
		s.rolls.tell("The drones are building out of it")
		return
	if on.size() >= MOST:
		s.rolls.tell("It carries four already: set one down first (B)")
		return
	var free := 0
	while on.any(func(b: Dictionary) -> bool: return b.slot == free): free += 1
	moves = {"box": best, "down": false, "t": SLIDES + DOWN, "slot": free}


func _behind() -> Vector2: return g.pos + Vector2(AFT * s.K, 0).rotated(g.yaw)


func _why(p: Vector2, yaw: float) -> String:                 # (what keeps one from standing at p)
	if s.place.water and s.place.water.depth(p) > 0.3: return "Not into the water"
	if (s.place.slope_at(p) as Vector2).length() > 0.65: return "Too steep for a container here"
	var in_ := func(q: Vector2, more: float) -> bool:
		var d: Vector2 = (q - p).rotated(-yaw).abs() - HALF
		return maxf(d.x, d.y) < more
	for h: int in s.round_[0]:
		for q: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(0, 1), Vector2(0, -1)]:
			if (s._wall(h, p + (q * HALF).rotated(yaw))[0] as float) < 0.8: return "No room for a container here: houses"
	for i: int in s.round_[1]: if in_.call(Vector2(s.trees[i * 3], s.trees[i * 3 + 1]), 0.9): return "No room for a container here: trees"
	if s.place.wood: for i: int in s.place.wood.at(p, 5.0): if in_.call(Vector2(s.place.wood.t[i * 7 + 1], s.place.wood.t[i * 7 + 2]), 0.9): return "No room for a container here: trees"
	for b: Dictionary in standing(): if b.pos.distance_to(p) < 8.5: return "One stands there already"
	for l: Dictionary in s.legs: if in_.call(Vector2(l.foot.x, l.foot.y), 1.0) and s.rolls.t <= 0.0: return "A foot stands there: a step on"
	return ""


## the free place nearest to where it hangs: behind the machine or under it, as it lies or across; [pos, yaw], or what is in the way
func _spot() -> Variant:
	s._look()
	var c := _behind()
	var no := ""
	for r: float in [0.0, 1.5, 3.0, 4.5, 6.0, 8.0, 10.0, 12.0]:
		for k in (1 if r == 0.0 else 12):
			var p := c + Vector2.from_angle(g.yaw + PI + (k >> 1) * (TAU / 12.0) * (1 if k % 2 else -1) + (TAU / 24.0 if k == 11 else 0.0)) * r
			for a: float in [0.0, PI / 2, PI / 4, -PI / 4]:
				var w := _why(p, g.yaw + a)
				if w == "": return [p, g.yaw + a]
				if no == "": no = w
	return no


func _fold(dt: float) -> void:                               # (an empty one: its roof and its walls laid down, then gone)
	for b: Dictionary in all:
		if b.has > 0.0 or b.slot < -1: continue
		b.fold += dt
		if b.fold >= FOLDS:
			b.slot = -2
			_weigh()
			_show()
			continue
		var k := 1.0 - 0.97 * smoothstep(0.0, 0.8, b.fold / FOLDS)
		if b.slot >= 0: for n: MeshInstance3D in b.on: n.scale.y = k
		elif b.has("node"):
			b.node.transform = _stands(b).scaled_local(Vector3(1, k, 1))
			b.shadow.visible = b.fold < FOLDS * 0.3
			if s.since > 0.25 and b.fold < FOLDS * 0.8:
				s.since = 0.0
				g.dust.position = g._w(b.pos, s.place.z_at(b.pos) + 0.3)


func step(dt: float) -> void:
	_fold(dt)
	if moves.is_empty() or absf(s.speed) > 0.25: return      # (the machine stops first)
	var b: Dictionary = moves.box
	if b.slot != -3:                                         # (on its way: neither on board nor on the ground)
		if moves.down:
			var at: Variant = _spot()
			if at is String:
				moves = {}
				s.rolls.tell(at)
				return
			b.pos = at[0]
			b.yaw = at[1]
			moves.slot = b.slot
			b.slot = -3
		else: b.slot = -3
		_weigh()
		if moves.down: g.tons += BARE + b.has
		_show()
	moves.t += dt if moves.down else -dt
	if moves.down and moves.t >= SLIDES + DOWN:
		b.slot = -1
		told.down += 1
		_shadow(b)
		s.since = 0.0
		g.dust.position = g._w(b.pos, s.place.z_at(b.pos) + 0.3)
		s.rolls.tell("Set down: %.1f t of materials. I: the drones build the house near it" % b.has)
	elif not moves.down and moves.t <= 0.0:
		b.slot = moves.slot
		told.up += 1
	else:
		if not moves.down and moves.t < SLIDES + DOWN * 0.9 and g.tons < _with(b): g.tons = _with(b)      # (it hangs on the machine now)
		return
	moves = {}
	_weigh()
	_show()


func _with(b: Dictionary) -> float:
	var t: float = BARE + b.has
	for o in aboard(): t += BARE + o.has
	return t


func busy() -> bool: return not moves.is_empty()


## does one stand at p, or within `more` of it?
func touches(p: Vector2, more := 0.0) -> bool:
	for b: Dictionary in all:
		if b.slot != -1 and (b.slot != -3 or not moves.get("down", false)): continue
		var q: Vector2 = (p - b.pos).rotated(-b.yaw).abs() - HALF
		if maxf(q.x, q.y) < more: return true
	return false


# --- what is in them

## the nearest to p that has something left, on the ground, within `far`; {}: none
func near(p: Vector2, far: float) -> Dictionary:
	var best := {}
	for b in standing():
		if b.has <= 0.001 or b.pos.distance_to(p) > far: continue
		if best.is_empty() or b.pos.distance_to(p) < best.pos.distance_to(p): best = b
	return best


func take(b: Dictionary, t: float) -> float:
	var got: float = minf(t, b.has)
	b.has -= got
	if b.has < 0.001: b.has = 0.0
	if b.slot >= 0: _weigh()
	return got


## for the old roads: the nearest on the ground, or the hindmost on board; {}: nothing left
func for_roads() -> Dictionary:
	var b := near(g.pos, ROADS)
	if not b.is_empty(): return b
	for o in aboard(): if o.has > 0.001 and (b.is_empty() or o.slot > b.slot): b = o
	return b


func road() -> void:
	var b := for_roads()
	if not b.is_empty(): told.roads += take(b, ROAD)


## where a round drone stops by it, coming from p
func beside(b: Dictionary, p: Vector2) -> Vector2:
	return b.pos + (p - b.pos).normalized() * 5.2


# --- kept with the game

func kept() -> Array: return all.map(func(b: Dictionary) -> Array: return [b.has, (moves.slot if moves.down else -1) if b.slot == -3 else b.slot, b.pos, b.yaw])


func again(a: Variant) -> void:
	only()
	fill(MOST)
	if not a is Array or a.size() < MOST: return
	for k in a.size():
		if k >= all.size(): _new(k)
		all[k].has = a[k][0]
		all[k].slot = a[k][1] if a[k][0] > 0.0 else -2
		all[k].pos = a[k][2]
		all[k].yaw = a[k][3]
		if all[k].slot == -1: _shadow(all[k])
	_weigh()
	_show()


# --- how they are drawn

func _slot(k: int) -> Vector3: return Vector3(FRONT - LONG * (k + 0.5), UP, 0)


func _show() -> void:
	for b in all:
		for n: MeshInstance3D in b.on:
			n.visible = b.slot >= 0 and s.skin.on
			n.scale = Vector3.ONE
			if b.slot >= 0: n.position = _slot(b.slot)
		if b.has("node"):
			b.node.visible = b.slot in [-1, -3]
			b.shadow.visible = b.slot == -1
			if b.slot == -1: b.node.transform = _stands(b)
	clock = 0


func _stands(b: Dictionary) -> Transform3D:                  # on the ground, as it lies there
	var z := func(x: float, y: float) -> Vector3:
		var p: Vector2 = b.pos + Vector2(x, y).rotated(b.yaw)
		return g._w(p, s.place.z_at(p))
	var x: Vector3 = (z.call(1.5, 0.0) - z.call(-1.5, 0.0)).normalized()
	var side: Vector3 = (z.call(0.0, -3.0) - z.call(0.0, 3.0)).normalized()
	var y := side.cross(x).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3.ONE * s.K), g._w(b.pos, s.place.z_at(b.pos) - 0.1))


func _shadow(b: Dictionary) -> void:                         # its outline laid along the sun on the ground
	var at := _stands(b)
	var sun: Vector3 = g.sun_dir
	var pts := PackedVector2Array()
	for x: float in [-0.541, 0.541]:
		for q: Vector2 in [Vector2(1.15, 0), Vector2(1.15, 0.54), Vector2(0.80, 0.96), Vector2(-0.80, 0.96), Vector2(-1.15, 0.54), Vector2(-1.15, 0)]:
			var w := at * Vector3(x, q.y, q.x)
			var p := Vector2(w.x + g.org.x, -w.z + g.org.y)
			pts.append(p - Vector2(sun.x, sun.y) / sun.z * maxf(w.y + g.org.z - s.place.z_at(p), 0.0))
	var hull := Geometry2D.convex_hull(pts)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i in range(1, hull.size() - 2):
		for p: Vector2 in [hull[0], hull[i], hull[i + 1]]:
			v.append(g._w(p, s.place.z_at(p) + 0.05))
			uv.append(Vector2(0.5, 0.5))
			col.append(Color(0.03, 0.04, 0.05, 0.62))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	b.shadow.mesh = m


func draw() -> void:
	clock -= 1
	var often := clock < 0                                   # (what hides them: their squares' pictures, asked for now and then)
	if often: clock = 12
	var hangs: bool = not moves.is_empty() and moves.box.slot == -3 and s.skin.on
	for c: MeshInstance3D in cables: c.visible = false
	for b: Dictionary in all:
		if not b.has("node") or not b.node.visible: continue
		if b.slot == -1:
			if often: s.balls._paint({"pos": b.pos, "z": s.place.z_at(b.pos), "mats": b.mats})
			continue
		if not hangs: continue
		var h: Transform3D = s.hull.transform
		var a := _slot(moves.slot)
		var aft := Vector3(AFT, UP, 0)
		var t: float = moves.t
		if t < SLIDES:
			b.node.transform = h * Transform3D(Basis.IDENTITY, a.lerp(aft, smoothstep(0.0, 1.0, t / SLIDES)))
		else:
			var k := smoothstep(0.0, 1.0, (t - SLIDES) / DOWN)
			var from := h * Transform3D(Basis.IDENTITY, aft)
			var to := _stands(b)
			var turn := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
			b.node.transform = Transform3D(Basis(turn).scaled_local(Vector3.ONE * s.K), from.origin.lerp(to.origin, k))
			for i in 2:
				var side := 0.72 * (1.0 if i else -1.0)
				var p := h * Vector3(-3.5, UP + 0.45, side)
				var q: Vector3 = b.node.transform * Vector3(0.45, 0.96, side)
				var w := q - p
				cables[i].visible = true
				cables[i].transform = Transform3D(Basis.looking_at(w, Vector3.RIGHT if absf(w.normalized().y) > 0.9 else Vector3.UP).scaled_local(Vector3(1, 1, w.length())), (p + q) / 2.0)
		var at: Vector3 = b.node.position
		s.balls._paint({"pos": Vector2(at.x + g.org.x, -at.z + g.org.y), "z": at.y + g.org.z, "mats": b.mats})
		b.mats[0].set_shader_parameter("stand", s.place.z_at(b.pos))


## for the screen: what is on board
func line() -> String:
	var n := aboard().size()
	return "Load: %s t   ·   %s" % [str(snappedf(g.tons, 0.1)), "no container" if n == 0 else "%d container%s" % [n, "" if n == 1 else "s"]]
