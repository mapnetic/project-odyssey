extends Node3D
## What is there now and the map does not know (Adrian, 28 Dec 2026: "we can use the LiDAR cameras as lore, to be more immersive"): the map
## from above is a painting made before; a tree lies across the street, somebody stands in a yard, a van was left open. "Maybe the car has
## proximity sensors? and if it detects something in front it stops... and the 3D object is drawn into the map?", then "a smart car, I think,
## would scan by itself what is in front, I should not have to change by hand with C". So: the car scans as it goes, the drone too; what they find
## comes onto the map as the LiDAR's points, and is painted there in 3D the nearer they get. The car brakes by itself only if nobody does.
## C is only for who wants to look. Things are in data/<place>/now.json

const Shape := preload("res://scripts/shape.gd")
const SIZE := {"tree": Vector2(4.6, 0.28), "van": Vector2(2.4, 0.95), "car": Vector2(2.15, 0.87)}
const FAR := 45.0                        # m: a camera tells what it is no farther than this
const FEELS := 32.0                      # m: the car's LiDAR has its first points, ahead of it (behind it, backing); the drone's: 18
const CLEAR := 11.0                      # m: it has all of the thing; the drone: 9
const BRAKE := 7.0                       # m/s2, by itself: later than one who drives would
const TELLS := {"tree": "A fallen tree. It is on the map now.", "person": "Somebody stands in the yard. Marked where it was last seen.",
	"van": "A van, its doors open, nobody in it. It is on the map now."}
const NAMES := {"tree": "FALLEN TREE", "person": "SOMEBODY", "van": "VAN, OPEN", "car": "CAR"}

var g: Node
var all := []                            # {what, at, angle, known, seen, node, mark, z, ...}
var over := Control.new()
var gap := INF                           # m free before the car, on the way it takes; its way: 1 ahead, -1 back
var gap_way := 1
var found_at := -60000
var queue := false                       # (told: that there is a queue)
var stopped := false                     # (by itself, before something)
var bodied := false                      # (their LiDAR shapes made)


func open(game: Node, dir: String) -> bool:
	g = game
	var js := FileAccess.get_file_as_string(dir + "/now.json")
	if js.is_empty():
		return false
	for t: Dictionary in JSON.parse_string(js):
		var a := Vector2(t.at[0], t.at[1])
		all.append({"what": t.what, "v": int(t.get("v", 0)), "tells": t.get("tells", TELLS.get(t.what, "")), "at": a, "home": a, "angle": t.get("angle", 0.0), "yard": int(t.get("yard", -1)), "known": false, "seen": 0.0, "felt": false, "dots": 0.0,
			"node": null, "mark": null, "points": null, "made": 0.0, "last": a, "look": t.get("angle", 0.0), "step": 0.0, "does": "waits", "walks": false, "since": 0.0})
		if SIZE.has(t.what): g.place.extra.append([a, SIZE[t.what], t.angle])
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	g.hud.add_child(over)
	return true


# --- their bodies: the LiDAR's, and those of the map

func _shape(what: String, kind: int, which := 0) -> Shape:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := Shape.new()
	match what:
		"tree":
			var c := Color(0.20, 0.135, 0.085)
			s.block([-4.6, 1.6, 0.26, 0.10], [-4.6, 1.6, 0.20, 0.58], c, kind)                 # the trunk, its roots, the crown
			for i in 6:
				var y := (i - 2.5) * 0.30
				s.block([-5.2, -4.5, 0.05, 0.05 + 0.18 * (i % 3)], [-5.2, -4.5, 0.05, 0.16 + 0.18 * (i % 3)], c, kind, y)
			for i in 9:
				var a := Vector3(0.6 + i * 0.42, 0, 0.36)
				var b := a + Vector3(rng.randf_range(0.6, 1.5), (1.0 if i % 2 else -1.0) * rng.randf_range(0.7, 1.7), rng.randf_range(0.2, 1.3))
				var w := Vector3(0.05, 0.05, 0)
				s.quad(a - w, b - w * 0.4, b + w * 0.4, a + w, c, kind)
			for i in 520:                                    # (its leaves, for the map: dabs of a brush)
				var q := Vector3(3.0 + rng.randfn() * 1.15, rng.randfn() * 0.95, 0.0)
				q.z = maxf(0.12, 0.95 + rng.randfn() * 0.42)
				var n := (q - Vector3(3.0, 0, 0.3)).normalized()
				var u := n.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
				var v := n.cross(u) * rng.randf_range(0.07, 0.12)
				u *= rng.randf_range(0.18, 0.34)
				var g_ := Color(0.17, 0.19, 0.07).lerp(Color(0.40, 0.36, 0.13), rng.randf() * clampf(q.z / 1.8, 0.1, 1.0))
				s.quad(q - u - v, q + u - v, q + u + v, q - u + v, g_, kind, Vector3(3.0, 0, 0.0), 1)
		"van":
			var c := Color(0.55, 0.51, 0.43)
			var dark := Color(0.04, 0.04, 0.05)
			s.block([-2.4, 1.55, 0.95, 0.35], [-2.4, 1.55, 0.90, 2.15], c, kind, 0.0, true)
			s.block([1.55, 2.45, 0.93, 0.35], [1.55, 2.35, 0.88, 1.10], c, kind)
			s.block([1.50, 2.05, 0.86, 1.10], [1.50, 1.62, 0.80, 2.00], Color(0.10, 0.12, 0.15), 2)
			s.box(-2.3, 1.5, -0.97, -0.955, 1.0, 1.12, Color(0.42, 0.12, 0.05), 3, 1)              # (a stripe along it)
			s.box(-2.3, 1.5, 0.955, 0.97, 1.0, 1.12, Color(0.42, 0.12, 0.05), 3, 1)
			for x: float in [1.55, -1.45]:
				for y: float in [0.92, -0.92]:
					s.block([x - 0.25, x + 0.25, 0.09, 0.0], [x - 0.33, x + 0.33, 0.09, 0.34], dark, 3, y)
					s.block([x - 0.33, x + 0.33, 0.09, 0.34], [x - 0.22, x + 0.22, 0.09, 0.66], dark, 3, y)
			for y: float in [0.93, -0.93]:                                                     # the back doors, wide open
				var o := signf(y)
				s.quad(Vector3(-2.4, y, 0.45), Vector3(-2.75, y + o * 0.82, 0.45), Vector3(-2.75, y + o * 0.82, 2.05), Vector3(-2.4, y, 2.05), c, kind)
			s.quad(Vector3(-2.42, -0.82, 0.45), Vector3(-2.42, 0.82, 0.45), Vector3(-2.42, 0.82, 2.05), Vector3(-2.42, -0.82, 2.05), dark, 2, Vector3.ZERO)
		"car":                                               # (somebody's who was coming home: 0 a boot open, 1 bags, 2 a door, 3 a bicycle, 4 leaves)
			var c: Color = [Color(0.40, 0.09, 0.06), Color(0.42, 0.44, 0.43), Color(0.09, 0.15, 0.24), Color(0.58, 0.55, 0.47), Color(0.13, 0.20, 0.13)][which]
			var dark := Color(0.04, 0.04, 0.05)
			var glass := Color(0.09, 0.11, 0.14)
			var back: float = -2.0 if which in [1, 3] else -1.45      # (an estate, or not)
			s.block([-2.12, 2.10, 0.84, 0.28], [-2.05, 1.98, 0.82, 0.84], c, kind, 0.0, true)
			s.block([back, 0.95, 0.80, 0.84], [back + 0.28, 0.22, 0.64, 1.38], glass, 2)
			s.block([back + 0.28, 0.24, 0.65, 1.38], [back + 0.32, 0.20, 0.62, 1.44], c, kind)
			for x: float in [1.30, -1.30]:
				for y: float in [0.80, -0.80]:
					s.block([x - 0.22, x + 0.22, 0.08, 0.0], [x - 0.30, x + 0.30, 0.08, 0.30], dark, 3, y)
					s.block([x - 0.30, x + 0.30, 0.08, 0.30], [x - 0.20, x + 0.20, 0.08, 0.58], dark, 3, y)
			match which:
				0:
					s.quad(Vector3(-1.45, -0.72, 0.90), Vector3(-1.45, 0.72, 0.90), Vector3(-1.85, 0.68, 1.62), Vector3(-1.85, -0.68, 1.62), c, kind)
					s.quad(Vector3(-2.02, -0.66, 0.86), Vector3(-2.02, 0.66, 0.86), Vector3(-1.48, 0.66, 0.86), Vector3(-1.48, -0.66, 0.86), dark, 2, Vector3.ZERO)
				1:
					for b: Array in [[-1.5, -0.75, 0.26, 1.80, 0.24, Color(0.45, 0.17, 0.08)], [-0.65, 0.05, 0.30, 1.72, -0.18, Color(0.16, 0.23, 0.33)], [-1.35, -0.75, 0.22, 1.70, -0.30, Color(0.50, 0.42, 0.22)]]:
						s.block([b[0], b[1], b[2], 1.45], [b[0] + 0.04, b[1] - 0.04, b[2] * 0.92, b[3]], b[5], kind, b[4])
				2: s.quad(Vector3(0.70, 0.84, 0.36), Vector3(0.28, 1.68, 0.36), Vector3(0.24, 1.60, 1.30), Vector3(0.55, 0.78, 1.30), c, kind)
				3:
					for x: float in [-1.35, -0.45]:
						for i in 10:
							var a := Vector3(x + cos(TAU * i / 10) * 0.30, 0.1, 1.80 + sin(TAU * i / 10) * 0.30)
							var b := Vector3(x + cos(TAU * (i + 1) / 10) * 0.30, 0.1, 1.80 + sin(TAU * (i + 1) / 10) * 0.30)
							s.quad(a - Vector3(0, 0.04, 0), a + Vector3(0, 0.04, 0), b + Vector3(0, 0.04, 0), b - Vector3(0, 0.04, 0), dark, 3)
					s.block([-1.30, -0.50, 0.035, 1.92], [-1.10, -0.55, 0.035, 2.00], Color(0.60, 0.22, 0.05), kind, 0.1)
				4:
					for i in 90:
						var q := Vector3(rng.randf_range(-2.0, 1.9), rng.randf_range(-0.75, 0.75), 0.0)
						q.z = 1.46 if q.x > back + 0.3 and q.x < 0.2 and absf(q.y) < 0.62 else 0.86
						var u := Vector3.RIGHT.rotated(Vector3(0, 0, 1), rng.randf() * TAU) * 0.11
						var w := Vector3(-u.y, u.x, 0) * 0.5
						s.quad(q - u - w, q + u - w, q + u + w, q - u + w, Color(0.36, 0.22, 0.06).lerp(Color(0.48, 0.38, 0.12), rng.randf()), kind, Vector3(0, 0, -9), 1)
		"person":
			var coat := Color(0.42, 0.13, 0.07)
			s.block([-0.12, 0.12, 0.20, 0.84], [-0.13, 0.14, 0.23, 1.42], coat, kind)
			s.block([-0.10, 0.11, 0.09, 1.49], [-0.09, 0.10, 0.08, 1.77], Color(0.50, 0.33, 0.23), kind)
			s.block([-0.12, 0.10, 0.105, 1.66], [-0.09, 0.09, 0.08, 1.80], Color(0.10, 0.07, 0.05), 3, 0.0, false, 1)
			for y: float in [0.28, -0.28]: s.block([-0.05, 0.05, 0.045, 0.78], [-0.06, 0.06, 0.05, 1.40], coat.darkened(0.15), kind, y)
		"leg": s.block([-0.08, 0.14, 0.07, -0.86], [-0.09, 0.09, 0.085, 0.0], Color(0.07, 0.07, 0.10), kind)
	return s


func _bodies() -> void:                                      # the LiDAR's, once there is one
	bodied = true
	for t: Dictionary in all:
		var n := Node3D.new()
		add_child(n)
		t.node = n
		n.add_child(_shape(t.what, 7, t.v).node(null, g.lidar.scan))
		if t.what == "tree":
			var rng := RandomNumberGenerator.new()
			var pts := PackedVector3Array()
			while pts.size() < 1500: pts.append(Vector3(3.0 + rng.randfn() * 1.25, maxf(0.05, 0.85 + rng.randfn() * 0.55), rng.randfn() * 1.05))
			g.lidar._put(n, g.lidar._mesh(Mesh.PRIMITIVE_POINTS, {Mesh.ARRAY_VERTEX: pts}), g.lidar._mat("lidar_points"))
		if t.what == "person": _legs(n, null, g.lidar.scan)
		if t.known: _known_look(n)
		_put(t)


func _legs(n: Node3D, seen: Material, scan: Material) -> void:
	for y: float in [0.105, -0.105]:
		var leg := _shape("leg", 7).node(seen, scan)
		leg.position = Vector3(0, 0.86, -y)
		leg.name = "leg%d" % int(y > 0.0)
		n.add_child(leg)


## on the map: the thing itself, lit and painted as the car is, its shade on the ground
func _on_map(t: Dictionary) -> Node3D:
	var m: ShaderMaterial = g._mat("car", Vector3.UP)
	m.set_shader_parameter("made", 0.0)
	m.set_shader_parameter("oil", 1.0 if g.brushed() else 0.0)
	t.mat = m
	var n := Node3D.new()
	add_child(n)
	n.add_child(_shape(t.what, 4, t.v).node(m, null))
	if t.what == "person": _legs(n, m, null)
	t.shade = MeshInstance3D.new()
	add_child(t.shade)
	var sm: ShaderMaterial = g._mat("aim", Vector3.UP)
	sm.set_shader_parameter("ring", 0.0)
	t.shade.material_override = sm
	# its points: here and there on its faces
	var rng := RandomNumberGenerator.new()
	var pts := PackedVector3Array()
	var turn := PackedColorArray()
	for i in n.find_children("*", "MeshInstance3D", true, false):
		var v: PackedVector3Array = i.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var to: Transform3D = i.transform if i.get_parent() == n else (i.get_parent() as Node3D).transform * i.transform
		for k in range(0, v.size(), 3):
			var many := (v[k + 1] - v[k]).cross(v[k + 2] - v[k]).length() * (9.0 if t.what != "person" else 45.0)
			for j in int(many) + int(rng.randf() < fmod(many, 1.0)):
				var a := rng.randf()
				var b := rng.randf()
				if a + b > 1.0:
					a = 1.0 - a
					b = 1.0 - b
				pts.append(to * (v[k] + (v[k + 1] - v[k]) * a + (v[k + 2] - v[k]) * b))
				turn.append(Color(rng.randf(), 0, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts; arr[Mesh.ARRAY_COLOR] = turn
	t.points = MeshInstance3D.new()
	t.points.mesh = ArrayMesh.new()
	t.points.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
	t.points.material_override = g._mat("dots", Vector3.UP)
	n.add_child(t.points)
	return n


## what it throws on the ground: its parts' outlines along the sun's way
func _shade(t: Dictionary) -> void:
	var sun: Vector3 = g.painted.day.now.to_sun                                      # (the scene's: y up)
	var parts := {"tree": [[-5.0, 1.6, 0.26, 0.5], [1.4, 5.2, 1.5, 1.2]], "van": [[-2.4, 2.4, 0.93, 1.9]], "car": [[-2.1, 2.05, 0.84, 0.86], [-1.7, 0.4, 0.66, 1.42]], "person": [[-0.16, 0.16, 0.26, 1.75]]}
	var slide := Vector2(sun.x, -sun.z) / maxf(sun.y, 0.2)
	var v := PackedVector3Array()
	for p: Array in parts[t.what]:
		var o := PackedVector2Array()
		for z: float in [0.0, p[3]]:
			for i in 12 if t.what == "tree" else 4:
				var c: Vector2 = Vector2(p[1] if i in [1, 2] else p[0], p[2] if i < 2 else -p[2])
				if t.what == "tree": c = Vector2((p[0] + p[1]) / 2 + cos(TAU * i / 12.0) * (p[1] - p[0]) / 2 * (1.0 + 0.12 * (i % 2)), sin(TAU * i / 12.0) * p[2] * (1.0 + 0.15 * (i % 2)))
				o.append(c.rotated(t.look) + t.last - slide * z)
		var h := Geometry2D.convex_hull(o)
		for i in Geometry2D.triangulate_polygon(h): v.append(g._w(h[i], g.place.z_at(h[i]) + 0.04))
	var uv := PackedVector2Array()
	uv.resize(v.size())
	uv.fill(Vector2(0.5, 0.5))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	if v.size(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	t.shade.mesh = m
	t.lit_by = sun


func _put(t: Dictionary) -> void:
	var a: float = t.angle
	if t.node: t.node.transform = Transform3D(Basis(Vector3.UP, a), g._w(t.at, g.place.z_at(t.at)))


func _known_look(n: Node) -> void:                           # no longer amber
	for c in n.find_children("scan", "", true, false): c.material_override = g.lidar.spent


# --- the car's sensors: how far its way is free, and the brakes

## m until the car, going on as its wheels stand, comes on one of these things; way: 1 ahead, -1 back
func clear_way(way: int) -> float:
	var bend: float = tan(g.steer) / (g.axles.x - g.axles.y)
	var p: Vector2 = g.pos
	var a: float = g.yaw
	var reach := clampf(g.vel.length_squared() / (2.0 * BRAKE) * 1.2 + 11.0, 0.0, 30.0)      # (no farther than it matters: it is asked each frame)
	var near := all.filter(func(t: Dictionary) -> bool: return t.what != "person" and t.at.distance_to(p) < reach + 5.0)
	if near.is_empty(): return INF
	for i in int(reach / 0.4):
		for t: Dictionary in near:
			var h: Vector2 = SIZE[t.what] + Vector2(0.12, 0.12)
			for y: float in [-1.0, -0.33, 0.33, 1.0]:
				var q: Vector2 = (p + Vector2(g.half.x * way, g.half.y * y).rotated(a) - t.at).rotated(-t.angle).abs() - h
				if maxf(q.x, q.y) < 0.0: return i * 0.4
		p += Vector2.from_angle(a) * 0.4 * way
		a += bend * 0.4 * way
	return INF


## the pedals as the sensors let them through: [gas, brake, handbrake]
func guard(gas: float, brk: float, hand: bool, vf: float) -> Array:
	gap_way = -1 if vf < -0.2 or (vf < 0.6 and brk > 0.05 and gas < 0.05) else 1
	gap = clear_way(gap_way)
	var keep := 1.9
	if gap_way < 0: keep = 0.7
	var asks: bool = (gas if gap_way > 0 else brk) > 0.05 or absf(vf) > 0.3
	if gap - keep > vf * vf / (2.0 * BRAKE) + absf(vf) * 0.10 or not asks:
		if gap > keep + 1.5: stopped = false
		return [gas, brk, hand]
	if absf(vf) < 0.8 and not stopped:
		stopped = true
		g.crew.me.say("The car stopped by itself.")
	if gap_way > 0: return [0.0, 1.0 if vf > 0.8 else 0.0, vf <= 0.8]
	return [1.0 if vf < -0.8 else 0.0, 0.0, true]


## how well the sensors have it: 0 not at all .. 1 all of it
func _feels(t: Dictionary) -> float:
	var d: Node = g.drone
	var k := 0.0
	if d.out(): k = inverse_lerp(18.0, 9.0, d.p.distance_to(t.at))
	if t.what != "person":                                   # (a yard is behind its fence: the drone's alone)
		var r: Vector2 = (t.at - g.pos).rotated(-g.yaw)
		if r.x * gap_way > 0.0 and absf(r.y) < 3.0 + absf(r.x) * 0.6: k = maxf(k, inverse_lerp(FEELS, CLEAR, r.length()))
	return clampf(k, 0.0, 1.0)


# --- each frame

func live(dt: float) -> void:
	var on: bool = g.lidar != null and g.lidar.visible
	if g.lidar and not bodied: _bodies()
	if bodied: _parcels()
	for t: Dictionary in all:
		if t.what == "person": _person(t, dt)
		var k := _feels(t)
		if on and _sees(t): t.seen += dt
		if t.seen > 0.7: k = 1.0                             # (looked at through a camera: as good)
		if k > 0.0 and not t.felt: _found(t)
		if not t.felt: continue
		if not on:                                           # (it comes before one's eyes)
			t.dots = maxf(t.dots, move_toward(t.dots, minf(1.0, k * 2.5), dt * 1.6))
			t.made = maxf(t.made, move_toward(t.made, clampf((k - 0.35) / 0.65, 0.0, 1.0), dt * 0.9))
		if k >= 1.0 and not t.known and (t.made >= 1.0 or on): _know(t)
		_shown(t)
	over.size = g.get_viewport().get_visible_rect().size
	over.queue_redraw()


func _shown(t: Dictionary) -> void:
	t.mat.set_shader_parameter("made", t.made)
	t.points.visible = t.made < 1.0
	t.points.material_override.set_shader_parameter("dots", t.dots)
	t.points.material_override.set_shader_parameter("made", t.made)
	t.mark.visible = true
	t.shade.material_override.set_shader_parameter("col", Color(0.05, 0.03, 0.07, 0.60 * t.made))
	if t.what == "person" and g.drone.out() and g.drone.p.distance_to(t.at) < 22.0:      # (where a sensor has it last)
		t.last = t.at
		t.look = t.angle
		for i in 2: t.mark.get_node("leg%d" % i).rotation.z = sin(t.step + PI * i) * (0.42 if t.walks else 0.0)
		t.lit_by = Vector3.ZERO
	t.mark.transform = Transform3D(Basis(Vector3.UP, t.look), g._w(t.last, g.place.z_at(t.last)))
	if (t.lit_by as Vector3).distance_to(g.painted.day.now.to_sun) > 0.02: _shade(t)


func _mid(t: Dictionary) -> Vector3:
	return g._w(t.at, g.place.z_at(t.at) + (0.7 if t.what == "tree" else 1.1))


func _sees(t: Dictionary) -> bool:
	var c: Camera3D = g.lidar.cam
	var to := _mid(t)
	var from := c.global_position
	if from.distance_to(to) > FAR or not c.is_position_in_frustum(to):
		return false
	for i in range(1, 24):                                   # no house, no fence between
		var w := from.lerp(to, i / 24.0)
		var q := Vector2(w.x + g.org.x, g.org.y - w.z)
		if q.distance_to(t.at) > 1.5 and g.drone.top_at(q) + g.place.z_at(q) > w.y + g.org.z + 0.3: return false
	return true


func _found(t: Dictionary) -> void:                          # its first points
	t.felt = true
	t.last = t.at
	t.look = t.angle
	t.lit_by = Vector3.ZERO
	t.mark = _on_map(t)
	if t.what != "person" and not g.drone.out() and Time.get_ticks_msec() - found_at > 15000: g.crew.me.say("The LiDAR has something ahead that is not on the map.")
	found_at = Time.get_ticks_msec()


func _know(t: Dictionary) -> void:                           # all of it
	t.known = true
	if t.node: _known_look(t.node)
	var cars := all.filter(func(c: Dictionary) -> bool: return c.what == "car")
	if t.what == "car" and not queue and cars.reduce(func(n: int, c: Dictionary) -> int: return n + int(c.felt), 0) >= 3:
		queue = true
		g.crew.me.say("A whole queue of cars. None of them is on the map, and nobody is in them.")
	elif t.what != "car" or t.at.distance_to(g.drone.p if g.drone.out() else g.pos) < 14.0: g.crew.me.say(t.tells)


## it waits; the parcel let down and the drone gone, it comes and takes it: on the map the parcel is only no longer there
func _person(t: Dictionary, dt: float) -> void:
	var d: Node = g.drone
	var to: Vector2 = t.at
	match t.does:
		"waits":
			t.since = t.since + dt if t.yard >= 0 and d.yards[t.yard].done and (not d.out() or d.p.distance_to(t.at) > 14.0) else 0.0
			if t.since > 1.5: t.does = "comes"
		"comes":
			var k: Dictionary = {}
			for x: Dictionary in d.parcels:
				if x.i == t.yard: k = x
			if k.is_empty(): t.does = "goes"
			else:
				to = k.p
				if t.at.distance_to(to) < 0.6:
					k.node.queue_free()
					d.parcels.erase(k)
					t.does = "goes"
		"goes":
			to = t.home
			if t.at.distance_to(to) < 0.3: t.does = "stays"
	var way: Vector2 = to - t.at
	var walks: bool = way.length() > 0.2
	t.walks = walks
	if walks:
		t.at += way.normalized() * 1.3 * dt
		t.angle = lerp_angle(t.angle, way.angle(), 1.0 - exp(-dt * 6.0))
		t.step += dt * 5.4
	else:                                                     # it looks at what hums there
		t.angle = lerp_angle(t.angle, ((d.p if d.out() else g.pos) - t.at).angle(), 1.0 - exp(-dt * 2.0))
	_put(t)
	if t.node:
		for i in 2: t.node.get_node("leg%d" % i).rotation.z = sin(t.step + PI * i) * (0.42 if walks else 0.0)


func _parcels() -> void:                                     # the cameras see those on the ground too
	for k: Dictionary in g.drone.parcels:
		if k.node.has_node("lidar"): continue
		var s := Shape.new()
		s.block([-0.24, 0.24, 0.19, 0.0], [-0.24, 0.24, 0.19, 0.27], Color(0.5, 0.35, 0.2), 4)
		var n := s.node(null, g.lidar.scan_plain)
		n.name = "lidar"
		n.position.y = 1.0                                   # (drone.gd's UP)
		k.node.add_child(n)


# --- on the camera's screen: what the map does not have

func _draw_over() -> void:
	var f := over.get_theme_default_font()
	if gap < 9.0 and not g.drone.out(): _beeps()
	if g.lidar == null or not g.lidar.visible: return
	var cam: Camera3D = g.lidar.cam
	for t: Dictionary in all:
		if not _sees(t): continue
		var a := cam.unproject_position(_mid(t)) * over.size / Vector2(g.lidar.view.size)
		var r := clampf((900.0 if t.what == "person" else 2300.0) / cam.global_position.distance_to(_mid(t)) * over.size.y / 1080.0, 22.0, over.size.y * 0.3)
		var col := Color(0.92, 0.89, 0.80, 0.55) if t.known else Color(1.0, 0.66, 0.22)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				var k := a + Vector2(x * r, y * r * (1.2 if t.what == "person" else 0.55))
				over.draw_polyline(PackedVector2Array([k - Vector2(x * r * 0.3, 0), k, k - Vector2(0, y * r * 0.3)]), col, 2.0, true)
		var s: String = NAMES[t.what] + ("" if t.known else "  ·  NOT ON THE MAP")
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var q := a + Vector2(-w / 2, -r * (1.2 if t.what == "person" else 0.55) - 12.0)
		over.draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0, 0.6))
		over.draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)


## the sensors' bows before the car, as in any car that parks: the nearer, the more of them, amber to red
func _beeps() -> void:
	if g.lidar and g.lidar.visible:
		var t := "%s  %.1f m" % ["AHEAD" if gap_way > 0 else "BEHIND", gap]
		over.draw_string(over.get_theme_default_font(), Vector2(over.size.x / 2 - 60, 40), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.30, 0.12) if gap < 4.0 else Color(1.0, 0.66, 0.22))
		return
	var mid: Vector2 = g.pos + Vector2.from_angle(g.yaw) * g.half.x * 0.55 * gap_way
	for i in 3:
		if gap > [9.0, 5.5, 3.0][i]: continue
		var pts := PackedVector2Array()
		for k in 13:
			var q := mid + Vector2.from_angle(g.yaw + (0.0 if gap_way > 0 else PI) + (k - 6) * 0.105) * (3.5 - i * 0.75)
			pts.append(g.cam.unproject_position(g._w(q, g.place.z_at(q) + 0.3)))
		over.draw_polyline(pts, [Color(1.0, 0.80, 0.35, 0.8), Color(1.0, 0.58, 0.16, 0.9), Color(1.0, 0.24, 0.10)][i], 3.0, true)
