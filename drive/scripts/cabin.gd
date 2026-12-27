extends Node3D
## The car from the driver's seat, for the LiDAR's window (Adrian, 25 Dec 2026, a picture from Jalopy: "could we make the
## LiDAR look like the inside of the car, show the speed etc.? extend the LiDAR view?"): the bonnet, the pillars, the
## dashboard with its live needles, the wheel that turns, a paper fir tree on the mirror. Dark faces, their edges drawn,
## as the LiDAR draws the world. The car's axes: x forward, y up, z right.

const Dash := preload("res://scripts/dash.gd")
const EYE := Vector3(-0.38, 1.15, -0.36)
const LINE := Color(0.60, 0.64, 0.66)
const FACE := Color(0.125, 0.14, 0.16)
const HUB := Vector3(0.17, 0.775, -0.36)
const R := 0.205

var st := SurfaceTool.new()
var mat := StandardMaterial3D.new()
var wheel := Node3D.new()
var tree := Node3D.new()
var panel := SubViewport.new()
var dash := Dash.new()
var swing := Vector2.ZERO
var swing_v := Vector2.ZERO
var was := 0.0
var tick := 0


func _face(p: Array, c: Color) -> void:
	for i in range(1, p.size() - 1):
		for q: Vector3 in [p[0], p[i], p[i + 1]]:
			st.set_color(c)
			st.add_vertex(q)


## an edge, as a ribbon turned to the eye and a little nearer to it
func _line(p: Vector3, q: Vector3, w := 0.0022, c := LINE, eye := EYE) -> void:
	var n := 4 if p.distance_to(q) > 0.4 else 1
	for k in n:
		var a := p.lerp(q, float(k) / n)
		var b := p.lerp(q, float(k + 1) / n)
		var to := eye - (a + b) * 0.5
		var o := (b - a).cross(to).normalized() * w * maxf(1.0, to.length())
		var up := to.normalized() * 0.006
		_face([a - o + up, b - o + up, b + o + up, a + o + up], c)


func _plate(p: Array, c := FACE, w := 0.0022, col := LINE) -> void:
	_face(p, c)
	for i in p.size():
		_line(p[i], p[(i + 1) % p.size()], w, col)


func _box(c: Vector3, h: Vector3, col := FACE) -> void:
	var s := func(x: float, y: float, z: float) -> Vector3: return c + h * Vector3(x, y, z)
	_plate([s.call(-1, -1, -1), s.call(-1, 1, -1), s.call(-1, 1, 1), s.call(-1, -1, 1)], col)
	_plate([s.call(-1, 1, -1), s.call(1, 1, -1), s.call(1, 1, 1), s.call(-1, 1, 1)], col.lightened(0.05))
	_plate([s.call(-1, -1, -1), s.call(1, -1, -1), s.call(1, -1, 1), s.call(-1, -1, 1)], col.darkened(0.2))
	for z: float in [-1.0, 1.0]:
		_plate([s.call(-1, -1, z), s.call(1, -1, z), s.call(1, 1, z), s.call(-1, 1, z)], col.darkened(0.1))


func _done(on: Node3D, layer: int) -> void:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	m.layers = layer
	on.add_child(m)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


func build(layer: int) -> void:
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dim := LINE.darkened(0.4)
	# the bonnet
	for m: float in [1.0, -1.0]:
		var s := Vector3(1, 1, m)
		var a := Vector3(0.84, 0.90, 0)
		var b := Vector3(2.06, 0.86, 0)
		var a1 := Vector3(0.84, 0.86, 0.76) * s
		var b1 := Vector3(2.0, 0.80, 0.72) * s
		_face([a, b, b1, a1], Color(0.155, 0.175, 0.20))
		_face([b, b1, b1 - Vector3(0, 0.3, 0), b - Vector3(0, 0.3, 0)], Color(0.10, 0.11, 0.13))
		_line(a1, b1, 0.0028)
		_line(b, b1, 0.0028)
		_line(a.lerp(a1, 0.55), b.lerp(b1, 0.5), 0.0016, dim)
		_line(Vector3(0.90, 0.905, 0.30 * m), Vector3(0.86, 0.915, 0.30 * m - 0.42), 0.0022, dim)          # (a wiper)
	# the pillars, the roof's edge, the doors under their windows
	for m: float in [1.0, -1.0]:
		var s := Vector3(1, 1, m)
		_plate([Vector3(0.80, 0.88, 0.72) * s, Vector3(0.20, 1.385, 0.585) * s, Vector3(0.10, 1.385, 0.61) * s, Vector3(0.66, 0.88, 0.755) * s])
		_plate([Vector3(0.68, 0.885, 0.75) * s, Vector3(-1.30, 0.885, 0.75) * s, Vector3(-1.30, 0.885, 0.68) * s, Vector3(0.50, 0.885, 0.68) * s], FACE.lightened(0.06))
		_plate([Vector3(0.50, 0.885, 0.68) * s, Vector3(-1.30, 0.885, 0.68) * s, Vector3(-1.30, 0.25, 0.68) * s, Vector3(0.50, 0.25, 0.68) * s], FACE.darkened(0.15))
		_box(Vector3(0.52, 0.97, 0.90 * m), Vector3(0.03, 0.055, 0.085), FACE.lightened(0.04))               # (its mirror)
	_plate([Vector3(0.20, 1.385, -0.60), Vector3(0.20, 1.385, 0.60), Vector3(-0.92, 1.385, 0.60), Vector3(-0.92, 1.385, -0.60)], FACE.darkened(0.1))
	_box(Vector3(0.12, 1.315, 0.0), Vector3(0.012, 0.030, 0.105), FACE.lightened(0.05))
	for z: float in [-0.36, 0.36]:                                                                         # the sun visors
		_plate([Vector3(0.17, 1.38, z - 0.17), Vector3(0.17, 1.38, z + 0.17), Vector3(0.10, 1.33, z + 0.17), Vector3(0.10, 1.33, z - 0.17)], FACE.darkened(0.05), 0.0016, dim)
	_behind(dim)
	# the dashboard: its top, its face, the hood over the needles
	_plate([Vector3(0.80, 0.885, -0.72), Vector3(0.80, 0.885, 0.72), Vector3(0.40, 0.90, 0.68), Vector3(0.40, 0.90, -0.68)], Color(0.085, 0.095, 0.11))
	_plate([Vector3(0.40, 0.90, -0.68), Vector3(0.40, 0.90, 0.68), Vector3(0.46, 0.52, 0.68), Vector3(0.46, 0.52, -0.68)], Color(0.075, 0.082, 0.095))
	var z0 := -0.36
	_plate([Vector3(0.33, 0.925, z0 - 0.20), Vector3(0.33, 0.925, z0 + 0.20), Vector3(0.55, 0.915, z0 + 0.23), Vector3(0.55, 0.915, z0 - 0.23)], Color(0.10, 0.11, 0.125))
	# in its middle the wireless and two knobs, the glove box on the right
	var face := func(y: float, z: float) -> Vector3: return Vector3(0.40 + (0.90 - y) * 0.158 - 0.006, y, z)
	var pane := func(y0: float, y1: float, a: float, b: float, c: Color) -> void:
		_plate([face.call(y1, a), face.call(y1, b), face.call(y0, b), face.call(y0, a)], c, 0.0016)
	pane.call(0.76, 0.83, -0.06, 0.17, Color(0.10, 0.11, 0.12))
	pane.call(0.79, 0.82, -0.02, 0.13, Color(0.20, 0.17, 0.10))
	_line(face.call(0.818, 0.045), face.call(0.792, 0.045), 0.002, Color(1.0, 0.45, 0.12))
	for i in 5:
		pane.call(0.767, 0.782, -0.015 + i * 0.030, 0.008 + i * 0.030, Color(0.16, 0.17, 0.18))
	for z: float in [-0.02, 0.055, 0.13]:
		pane.call(0.69, 0.725, z - 0.018, z + 0.018, Color(0.16, 0.17, 0.18))
	pane.call(0.66, 0.84, 0.25, 0.62, Color(0.09, 0.10, 0.115))
	_line(face.call(0.81, 0.41), face.call(0.81, 0.46), 0.004)
	_done(self, layer)

	# the needles: dash.gd's own drawing, on a plate behind the wheel
	panel.size = Vector2i(824, 360)
	panel.size_2d_override = Vector2i(412, 180)
	panel.size_2d_override_stretch = true
	panel.disable_3d = true
	panel.transparent_bg = true
	panel.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(panel)
	dash.in_car = true
	panel.add_child(dash)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = panel.get_texture()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.render_priority = 101                   # (over the echo, which would leave only its outline)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.348, 0.152)
	var plate := MeshInstance3D.new()
	plate.mesh = qm
	plate.material_override = sm
	plate.layers = layer
	add_child(plate)
	plate.position = Vector3(0.35, 0.795, z0)
	plate.rotation = Vector3(-0.42, -PI / 2, 0)

	# the wheel, round its own column
	for i in 28:
		var a := Vector3(0, cos(TAU * i / 28), sin(TAU * i / 28))
		var b := Vector3(0, cos(TAU * (i + 1) / 28), sin(TAU * (i + 1) / 28))
		var c := Color(0.05, 0.055, 0.065)
		_face([a * (R - 0.011), b * (R - 0.011), b * (R + 0.011), a * (R + 0.011)], c)
		for r: float in [R - 0.011, R + 0.011]:
			var e := Vector3(-0.003, 0, 0)
			_face([a * (r - 0.0014) + e, b * (r - 0.0014) + e, b * (r + 0.0014) + e, a * (r + 0.0014) + e], LINE)
		_face([Vector3.ZERO, a * 0.036, b * 0.036], c.lightened(0.05))
		_face([a * 0.035 + Vector3(-0.003, 0, 0), b * 0.035 + Vector3(-0.003, 0, 0), b * 0.038 + Vector3(-0.003, 0, 0), a * 0.038 + Vector3(-0.003, 0, 0)], LINE)
	for ang: float in [1.95, -1.95, PI]:
		var d := Vector3(0, cos(ang), sin(ang))
		var o := Vector3(0, -d.z, d.y) * 0.011
		_plate([d * 0.036 - o, d * R - o, d * R + o, d * 0.036 + o], Color(0.06, 0.066, 0.078), 0.0012)
	_done(wheel, layer)
	wheel.position = HUB
	add_child(wheel)

	# the paper fir tree on the mirror
	var g := Color(0.20, 0.42, 0.24)
	_line(Vector3.ZERO, Vector3(0, -0.05, 0), 0.0012, dim, Vector3(-0.5, 0, 0))
	for i in 3:
		var y := -0.05 - i * 0.017
		var w := 0.011 + i * 0.005
		_face([Vector3(0, y, 0), Vector3(0, y - 0.024, w), Vector3(0, y - 0.024, -w)], g.lightened(0.1 * i))
	_done(tree, layer)
	tree.position = Vector3(0.10, 1.285, 0.0)
	add_child(tree)


## what is behind the seat, for who looks round: the pillars, the seats, the bench with a suitcase on it, the boot
func _behind(dim: Color) -> void:
	var seat := Color(0.15, 0.125, 0.115)
	for m: float in [1.0, -1.0]:
		var s := Vector3(1, 1, m)
		_plate([Vector3(-0.50, 0.885, 0.745) * s, Vector3(-0.44, 1.385, 0.595) * s, Vector3(-0.52, 1.385, 0.595) * s, Vector3(-0.60, 0.885, 0.745) * s])
		_plate([Vector3(-1.32, 0.885, 0.74) * s, Vector3(-0.92, 1.385, 0.60) * s, Vector3(-0.80, 1.385, 0.60) * s, Vector3(-1.14, 0.885, 0.745) * s])
		_plate([Vector3(-1.32, 0.885, 0.74) * s, Vector3(-0.92, 1.385, 0.60) * s, Vector3(-0.92, 1.385, 0.52) * s, Vector3(-1.32, 0.885, 0.64) * s])
		_line(Vector3(-0.55, 0.88, 0.675) * s, Vector3(-0.55, 0.28, 0.675) * s, 0.0016, dim)                 # (the doors)
		for x: float in [0.12, -0.74]:
			_line(Vector3(x, 0.78, 0.67) * s, Vector3(x - 0.10, 0.78, 0.67) * s, 0.004)
			_line(Vector3(x - 0.02, 0.62, 0.67) * s, Vector3(x - 0.09, 0.58, 0.66) * s, 0.003)
		# a front seat
		var z := 0.36 * m
		_box(Vector3(-0.30, 0.50, z), Vector3(0.24, 0.06, 0.23), seat)
		var a := [Vector3(-0.56, 0.52, z - 0.22), Vector3(-0.56, 0.52, z + 0.22), Vector3(-0.70, 0.99, z + 0.20), Vector3(-0.70, 0.99, z - 0.20)]
		var b := []
		for p: Vector3 in a:
			b.append(p - Vector3(0.09, 0.0, 0.0))
		_plate(b, seat.darkened(0.25))
		_plate(a, seat)
		_plate([a[3], a[2], b[2], b[3]], seat.lightened(0.08))
		_plate([a[0], a[3], b[3], b[0]], seat.darkened(0.15))
		_plate([a[1], a[2], b[2], b[1]], seat.darkened(0.15))
		for k: float in [0.33, 0.66]:
			_line((a[0] as Vector3).lerp(a[1], k), (a[3] as Vector3).lerp(a[2], k), 0.0014, dim)
	_plate([Vector3(0.46, 0.28, -0.68), Vector3(0.46, 0.28, 0.68), Vector3(-1.30, 0.28, 0.68), Vector3(-1.30, 0.28, -0.68)], FACE.darkened(0.45), 0.0014, dim)
	# the bench, the shelf over it, the rear window's foot
	_box(Vector3(-1.02, 0.50, 0.0), Vector3(0.16, 0.06, 0.62), seat)
	_plate([Vector3(-1.16, 0.54, -0.62), Vector3(-1.16, 0.54, 0.62), Vector3(-1.27, 0.885, 0.62), Vector3(-1.27, 0.885, -0.62)], seat)
	for z: float in [-0.21, 0.21]:
		_line(Vector3(-1.16, 0.55, z), Vector3(-1.27, 0.88, z), 0.0014, dim)
	_plate([Vector3(-1.27, 0.885, -0.68), Vector3(-1.27, 0.885, 0.68), Vector3(-1.34, 0.875, 0.70), Vector3(-1.34, 0.875, -0.70)])
	_box(Vector3(-1.02, 0.70, 0.30), Vector3(0.085, 0.14, 0.22), Color(0.20, 0.13, 0.09))                    # (a suitcase)
	for z: float in [0.18, 0.42]:
		_line(Vector3(-0.933, 0.56, z), Vector3(-0.933, 0.84, z), 0.004, Color(0.45, 0.33, 0.20))
	# the boot's lid, outside
	_plate([Vector3(-1.34, 0.865, -0.755), Vector3(-1.34, 0.865, 0.755), Vector3(-2.08, 0.85, 0.75), Vector3(-2.08, 0.85, -0.75)], Color(0.155, 0.175, 0.20), 0.0028)


## another material on all of it (null: the LiDAR's own)
func wear(m: Material) -> void:
	for n: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if not n.mesh is QuadMesh: n.material_override = m if m else mat


func live(motor: RefCounted, speed: float, steer: float, along: float, dt: float) -> void:
	dash.m = motor
	dash.speed = speed
	tick += 1
	if tick % 2 == 0:                          # (the needles thirty times a second are enough)
		panel.render_target_update_mode = SubViewport.UPDATE_ONCE
	wheel.basis = Basis(Vector3(0, 0, 1), -0.42) * Basis(Vector3(1, 0, 0), -steer * 5.0)
	var push := Vector2((along - was) / maxf(dt, 0.001), along * along * tan(steer) / 2.44).clampf(-9.0, 9.0)
	was = along
	swing_v += (-swing * 70.0 + push * 5.0 - swing_v * 1.6) * minf(dt, 0.03)
	swing = (swing + swing_v * minf(dt, 0.03)).clampf(-0.9, 0.9)
	tree.basis = Basis(Vector3(0, 0, 1), -swing.x) * Basis(Vector3(1, 0, 0), -swing.y)
