extends RefCounted
## What the machine can wear (Adrian, 1 Jan 2027: "the parts that change the machine will be at the bunker"): six parts, each against something the land does,
## and two places for them, so that one chooses by the way one means to go. They are fitted at the bunker alone (bunker.gd).

const CarMesh := preload("res://scripts/car_mesh.gd")
const MOST := 2
const ALL := [
	{"id": "fins", "name": "Tip fins", "what": "They open underground: the feet sink half as deep."},
	{"id": "hooks", "name": "Rock hooks", "what": "On steep rock the feet hold: far fewer slips."},
	{"id": "seals", "name": "Sealed knees", "what": "It fords 2.6 m of water, not 1.2."},
	{"id": "sail", "name": "Larger skin", "what": "It glides farther, and even with one container."},
	{"id": "ear", "name": "Long aerial", "what": "It hears from 1,500 m, not 900, and more surely."},
	{"id": "motors", "name": "Strong motors", "what": "A load slows it half as much, uphill too."},
]

var s: RefCounted                        # spider.gd
var on := []                             # the ids worn
var new_ := 1.0                          # 0..1: those just fitted come out of the hull
var hull_n := {}                         # id: [itself, what throws its shadow]
var leg_n := {}                          # id: [a MultiMesh of 8, its two nodes]


func _init(spider: RefCounted) -> void:
	s = spider
	for a: Dictionary in ALL:
		var c := CarMesh.new()
		c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var by_leg: bool = a.id in ["fins", "hooks", "seals"]
		call("_" + a.id, c)
		var mesh: Mesh = c.st.commit()
		var two := []
		var m := MultiMesh.new()
		if by_leg:
			m.mesh = mesh
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.instance_count = 8
			for i in 8: m.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -900, 0)))
		for k in 2:
			var n: GeometryInstance3D
			if by_leg:
				n = MultiMeshInstance3D.new()
				n.multimesh = m
				s.node.add_child(n)
			else:
				n = MeshInstance3D.new()
				n.mesh = mesh
				s.hull.add_child(n)
			n.material_override = s.shade if k else s.g.car_mat
			n.layers = s.LAYER if k else 1
			n.extra_cull_margin = 60.0
			n.visible = false
			two.append(n)
		if by_leg: leg_n[a.id] = [m, two]
		else: hull_n[a.id] = two


func has(id: String) -> bool: return id in on


func wear(a: Array) -> void:
	on = a.filter(func(id: Variant) -> bool: return ALL.any(func(p: Dictionary) -> bool: return p.id == id)).slice(0, MOST)
	s.ground_.wide = 0.42 if has("fins") else 1.0
	s.ground_.hold = 0.28 if has("hooks") else 1.0
	if s.place.water:
		s.place.water.ford = 2.6 if has("seals") else s.place.water.FORD
		s.place.water.deep = 6.5 if has("seals") else s.place.water.DEEP
	s.shade_was = []
	for id: String in hull_n: for n: Node3D in hull_n[id]: n.visible = has(id)
	for id: String in leg_n: for n: Node3D in leg_n[id][1]: n.visible = has(id)


## how hard its load pulls on it, going (spider.gd: heavy)
func pull(heavy: float) -> float: return heavy * (0.5 if has("motors") else 1.0)


## each step: on = the legs' upper and lower pieces' places (spider.gd: draw), k how far the leg is slid in
func leg(i: int, lower: Transform3D, k: float) -> void:
	for id: String in leg_n:
		if not has(id): continue
		leg_n[id][0].set_instance_transform(i, lower.translated_local(Vector3(0.0 if id == "seals" else -3.2 * k, 0, 0)).scaled_local(Vector3(1, maxf(new_, 0.01), maxf(new_, 0.01))))


func draw(dt: float) -> void:
	if new_ >= 1.0: return
	new_ = minf(new_ + dt / 0.9, 1.0)
	s.shade_was = []
	for id: String in hull_n: for n: Node3D in hull_n[id]: n.scale = Vector3.ONE * maxf(new_, 0.01)


# --- how they look: the machine's own axes (spider_mesh.gd), a third of its size

func _bar(c: RefCounted, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var x := (b - a).normalized()
	var n := x.cross(Vector3(0.13, 0.31, 0.94)).normalized() * w
	var m := x.cross(n).normalized() * w
	c.mid = (a + b) / 2.0
	for k: Array in [[n, m], [m, -n], [-n, -m], [-m, n]]: c.quad(a + k[0], a + k[1], b + k[1], b + k[0], col)


func _ring(c: RefCounted, x0: float, x1: float, r0: float, r1: float, col: Color) -> void:
	c.mid = Vector3((x0 + x1) / 2.0, 0, 0)
	for i in 8:
		var a := Vector3(0, cos(TAU * i / 8.0), sin(TAU * i / 8.0))
		var b := Vector3(0, cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0))
		c.quad(Vector3(x0, 0, 0) + a * r0, Vector3(x0, 0, 0) + b * r0, Vector3(x1, 0, 0) + b * r1, Vector3(x1, 0, 0) + a * r1, col)


func _fins(c: RefCounted) -> void:                           # folded along the shin, as an arrow's feathers
	_ring(c, 4.0, 4.22, 0.13, 0.13, c.STEEL.darkened(0.3))
	for i in 4:
		var o := Vector3(0, cos(TAU * i / 4.0 + 0.4), sin(TAU * i / 4.0 + 0.4))
		c.mid = Vector3(4.6, 0, 0)
		c.quad(Vector3(4.1, 0, 0) + o * 0.10, Vector3(4.35, 0, 0) + o * 0.36, Vector3(5.0, 0, 0) + o * 0.30, Vector3(5.25, 0, 0) + o * 0.09, Color(0.60, 0.58, 0.50, 1))


func _hooks(c: RefCounted) -> void:                          # three claws round the shin, their points down
	_ring(c, 4.15, 4.5, 0.15, 0.17, c.DARK)
	for i in 3:
		var o := Vector3(0, cos(TAU * i / 3.0), sin(TAU * i / 3.0))
		_bar(c, Vector3(4.35, 0, 0) + o * 0.14, Vector3(4.65, 0, 0) + o * 0.44, 0.055, c.STEEL)
		_bar(c, Vector3(4.65, 0, 0) + o * 0.44, Vector3(5.35, 0, 0) + o * 0.30, 0.040, c.STEEL.lightened(0.2))


func _seals(c: RefCounted) -> void:                          # a bellows over each knee
	for i in 6: _ring(c, -0.28 + i * 0.16, -0.20 + i * 0.16, 0.19, 0.27, Color(0.045, 0.06, 0.07, 1)); _ring(c, -0.20 + i * 0.16, -0.12 + i * 0.16, 0.27, 0.19, Color(0.09, 0.12, 0.14, 1))
	_ring(c, 0.68, 0.80, 0.18, 0.18, Color(0.75, 0.48, 0.08, 1))
	_ring(c, -0.42, -0.28, 0.20, 0.20, Color(0.75, 0.48, 0.08, 1))


func _sail(c: RefCounted) -> void:                           # two rolls of canvas under its flanks, strapped
	for y: float in [1.36, -1.36]:                         # (no wider than its folded legs leave room for: trials/rolls.gd)
		for i in 8:
			var a := Vector3(0, cos(TAU * i / 8.0), sin(TAU * i / 8.0)) * 0.24
			var b := Vector3(0, cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0)) * 0.24
			var o := Vector3(0, y, 0.38)
			c.mid = o
			c.quad(o + a + Vector3(-2.5, 0, 0), o + b + Vector3(-2.5, 0, 0), o + b + Vector3(2.0, 0, 0), o + a + Vector3(2.0, 0, 0), Color(0.60, 0.52, 0.36, 1).darkened(0.10 * (i % 2)))
			for x: float in [-2.1, -0.9, 0.4, 1.6]: c.quad(o + a * 1.08 + Vector3(x, 0, 0), o + b * 1.08 + Vector3(x, 0, 0), o + b * 1.08 + Vector3(x + 0.12, 0, 0), o + a * 1.08 + Vector3(x + 0.12, 0, 0), c.DARK)


func _ear(c: RefCounted) -> void:                            # a mast on the cab, its rungs, its stays
	var f := Vector3(1.75, 0.45, 0.70)
	_bar(c, f, f + Vector3(-0.10, 0, 2.9), 0.050, c.STEEL)
	_bar(c, f + Vector3(-0.10, 0, 2.9), f + Vector3(-0.15, 0, 3.8), 0.022, c.STEEL)
	for i in 5: _bar(c, f + Vector3(-0.05 - 0.02 * i, -0.62 + 0.09 * i, 1.35 + i * 0.36), f + Vector3(-0.05 - 0.02 * i, 0.62 - 0.09 * i, 1.35 + i * 0.36), 0.030, Color(0.80, 0.80, 0.76, 1))
	for p: Vector3 in [Vector3(-0.5, 0.25, 0), Vector3(-0.5, -1.0, 0), Vector3(1.2, -0.4, -0.1)]: _bar(c, f + p, f + Vector3(-0.05, 0, 2.2), 0.012, c.DARK)
	c.block([f.x - 0.18, f.x + 0.18, 0.18, 0.68], [f.x - 0.14, f.x + 0.14, 0.14, 0.92], c.DARK, f.y)


func _motors(c: RefCounted) -> void:                         # two more, finned, at its hind corners, and their cables
	for y: float in [1.28, -1.28]:
		c.block([-2.75, -1.35, 0.30, -0.30], [-2.70, -1.40, 0.26, 0.36], Color(0.16, 0.24, 0.27, 1), y, true)
		for i in 7: c.block([-2.62 + i * 0.18, -2.55 + i * 0.18, 0.36, -0.22], [-2.62 + i * 0.18, -2.55 + i * 0.18, 0.33, 0.44], c.STEEL.darkened(0.35), y)
		c.block([-1.40, -1.22, 0.20, -0.14], [-1.40, -1.22, 0.20, 0.22], Color(0.75, 0.48, 0.08, 1), y, true)
		_bar(c, Vector3(-1.25, y, 0.05), Vector3(-0.3, y * 0.82, 0.16), 0.05, c.DARK)
