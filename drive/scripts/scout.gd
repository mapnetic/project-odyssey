extends RefCounted
## The fast drone (Adrian: "a drone of greater speed that goes along the road... we can go deeper into the forest and watch the houses, which are at the
## roads' edges, scan them: we take a census of the houses"). Z sends it out: it flies over the old roads as the archive's map has them, ahead of the
## machine first, where it has not been yet, and tells plan.gd of every house near its way. A charge is good for RANGE; then it comes back.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const FAST := 24.0                       # m/s
const RANGE := 1500.0                    # m of flight
const HIGH := 21.0                       # m over the ground: over the crowns
const SEES := 55.0                       # m on each side
const CELL := 0.5                        # m: two points of a road nearer than this are one
enum {IN, OUT, BACK}

var s: RefCounted                        # spider.gd
var g: Node
var plan: RefCounted
var now := IN
var pos := Vector2.ZERO
var z := 0.0
var yaw := 0.0
var v := 0.0
var left := RANGE
var node := -1
var at := PackedVector2Array()           # the roads' points; those each leads to
var next := []
var way := PackedInt32Array()
var been := {}                           # Vector2i (_cell): the points of the roads it has flown over
var root := Node3D.new()
var body: MeshInstance3D
var blades: Array[MeshInstance3D] = []
var shadow: MeshInstance3D
var clock := 0.0


func _init(spider: RefCounted, p: RefCounted) -> void:
	s = spider
	g = s.g
	plan = p
	var cm := Mesh_.new()
	cm.st = SurfaceTool.new()
	cm.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cm.beam(-1.3, 0.9, 0.34, 0.20, 0.42, 0.24, cm.PAINT)
	cm.beam(0.9, 1.5, 0.42, 0.24, 0.16, 0.10, cm.DARK)
	for a: Vector2 in [Vector2(1.3, 1.5), Vector2(1.3, -1.5), Vector2(-1.3, 1.5), Vector2(-1.3, -1.5)]:
		var w := 0.10
		var n := a.normalized().orthogonal() * w
		cm.mid = Vector3(a.x, a.y, 0) * 0.5
		cm.quad(Vector3(n.x, n.y, 0.12), Vector3(a.x + n.x, a.y + n.y, 0.12), Vector3(a.x - n.x, a.y - n.y, 0.12), Vector3(-n.x, -n.y, 0.12), cm.STEEL.darkened(0.3))
	body = s.balls._put(cm.st.commit(), g.car_mat)
	var disc := StandardMaterial3D.new()
	disc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.albedo_color = Color(0.75, 0.78, 0.80, 0.30)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.95; ring.bottom_radius = 0.95; ring.height = 0.03; ring.radial_segments = 20; ring.rings = 0
	for i in 4: blades.append(s.balls._put(ring, disc))
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.02, 0.03, 0.04, 0.45)
	var flat := CylinderMesh.new()
	flat.top_radius = 1.7; flat.bottom_radius = 1.7; flat.height = 0.02; flat.radial_segments = 20; flat.rings = 0
	shadow = s.balls._put(flat, dark)


func change() -> void:                   # (Z)
	if now == OUT: _home(); return
	if now == BACK: return
	var b: RefCounted = s.balls
	var was := [b.middle, b.at, b.next, b.is_]               # (the roads round it: its own, as the round drones reckon theirs anew while it flies)
	b.at = PackedVector2Array()
	b.next = []
	b.is_ = PackedInt32Array()
	b._map()
	at = b.at
	next = b.next
	b.middle = was[0]; b.at = was[1]; b.next = was[2]; b.is_ = was[3]
	pos = g.pos
	yaw = g.yaw
	left = RANGE
	node = _start()
	if node < 0:
		s.rolls.tell("No old road near for the scout to follow")
		return
	way = PackedInt32Array([node])
	z = s.z + 2.0
	v = 0.0
	now = OUT


## the road's nearest point, one ahead of the machine sooner than one behind it
func _start() -> int:
	var best := -1
	var least := 160.0
	for n in at.size():
		var o: Vector2 = at[n] - pos
		var d := o.length() * (1.0 if o.dot(Vector2.from_angle(yaw)) > 0.0 else 1.8)
		if d < least: least = d; best = n
	return best


func _cell(p: Vector2) -> Vector2i: return Vector2i((p / CELL).round())


func _home() -> void:
	now = BACK
	way = PackedInt32Array()


func _on() -> void:                      # where to now
	var best := -1
	var least := INF
	for n: int in next[node]:
		if been.has(_cell(at[n])): continue
		var turn := absf(wrapf((at[n] - at[node]).angle() - yaw, -PI, PI))
		if turn < least: least = turn; best = n
	if best >= 0: way = PackedInt32Array([best])
	else: way = _path()
	if way.is_empty():
		s.rolls.tell("The scout has seen all the roads here")
		_home()


func _path() -> PackedInt32Array:        # to the nearest point it has not been over, along the roads
	var back := {node: -1}
	var todo := PackedInt32Array([node])
	var i := 0
	while i < todo.size():
		var n := todo[i]
		i += 1
		if not been.has(_cell(at[n])):
			var got := PackedInt32Array()
			while n != node:
				got.append(n)
				n = back[n]
			got.reverse()
			return got
		for m: int in next[n]:
			if not back.has(m):
				back[m] = n
				todo.append(m)
	return PackedInt32Array()


func step(dt: float) -> void:
	clock += dt
	if now == IN: return
	var to: Vector2 = g.pos
	if now == OUT:
		if left < pos.distance_to(g.pos) + 60.0: _home()
		else:
			while not way.is_empty() and pos.distance_to(at[way[0]]) < 5.0:
				node = way[0]
				been[_cell(at[node])] = true
				way.remove_at(0)
				if way.is_empty(): _on()
			if not way.is_empty(): to = at[way[mini(2, way.size() - 1)]] if way.size() > 3 else at[way[0]]
	var o := to - pos
	var off := absf(wrapf(o.angle() - yaw, -PI, PI))
	yaw = rotate_toward(yaw, o.angle(), dt * 3.2)
	var most := FAST * clampf(1.3 - off, 0.22, 1.0)
	if now == BACK: most = minf(most, 3.0 + o.length() * 0.7)
	v = move_toward(v, most, dt * (12.0 if v < most else 26.0))
	pos += Vector2.from_angle(yaw) * minf(v * dt, o.length()) if off < 1.2 else o.normalized() * minf(v * dt, o.length())
	left -= v * dt
	var high: float = s.place.z_at(pos + Vector2.from_angle(yaw) * 10.0) + HIGH
	if now == BACK and o.length() < 40.0: high = lerpf(s.z + 1.5, high, clampf(o.length() / 40.0, 0.0, 1.0))
	z = lerpf(z, high, 1.0 - exp(-dt * 2.5))
	if now == OUT: for h: int in s._near(pos, SEES)[0]: plan.found(h)
	if now == BACK and o.length() < 2.0 and absf(z - s.z) < 5.0: now = IN


func reset() -> void:
	now = IN
	way = PackedInt32Array()


func draw() -> void:
	var there := now != IN
	for n: Node3D in [body, shadow]: n.visible = there
	for n in blades: n.visible = there
	if not there: return
	var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), -v / FAST * 0.30) * Basis.from_scale(Vector3.ONE * 1.5)
	var p: Vector3 = g._w(pos, z)
	body.transform = Transform3D(tilt, p)
	for i in 4: blades[i].transform = Transform3D(tilt, p + tilt * Vector3([1.3, 1.3, -1.3, -1.3][i], 0.22, [1.5, -1.5, 1.5, -1.5][i]))
	var ground: float = s.place.z_at(pos)
	var sun: Vector3 = g.sun_dir
	var c: Vector2 = pos - Vector2(sun.x, sun.y) / sun.z * (z - ground)
	shadow.position = g._w(c, s.place.z_at(c) + 0.1)
