extends Node3D
## The village's petrol station: two old pumps on a concrete yard, a kiosk, no power. A model of ours on the picture: there
## is none in this place. Its axes: x along the road, +y toward it.

const Shape := preload("res://scripts/shape.gd")
const RED := Color(0.42, 0.035, 0.025)
const WHITE := Color(0.60, 0.59, 0.55)
const PUMPS := [Vector2(1.2, 0.6), Vector2(4.2, 0.6)]
const SHELF := Vector2(-1.7, -2.6)

var mid := Vector2.ZERO
var ang := 0.0
var stock := [0.0, 0.0]
var searched := false
var boxes := []                          # what stops a car: [middle, half, angle] in the place's metres


func to_place(p: Vector2) -> Vector2:
	return p.rotated(ang) + mid


func open(d: Dictionary, place: RefCounted, w: Callable, seen: Material, scan: Material, rng: RandomNumberGenerator) -> void:
	mid = Vector2(d.at[0], d.at[1])
	ang = d.angle
	stock = [5.0 * rng.randi_range(1, 3), 5.0 * rng.randi_range(1, 3)]
	position = w.call(mid, d.z)
	rotation.y = ang
	var s := Shape.new()
	# the yard: slabs, laid on the ground, down to the road
	var up := func(x: float, y: float) -> Vector3:
		return Vector3(x, y, place.z_at(to_place(Vector2(x, y))) - d.z + 0.04)
	for i in 8:
		for j in 7:
			var x := -8.0 + i * 2.0
			var y := -5.5 + j * 2.0
			var c := Color(0.30, 0.295, 0.28).darkened(rng.randf() * 0.16)
			s.quad(up.call(x + 0.02, y + 0.02), up.call(x + 1.98, y + 0.02), up.call(x + 1.98, y + 1.98), up.call(x + 0.02, y + 1.98), c, 4)
			s.quad(up.call(x, y) - Vector3(0, 0, 0.01), up.call(x + 2, y) - Vector3(0, 0, 0.01), up.call(x + 2, y + 2) - Vector3(0, 0, 0.01), up.call(x, y + 2) - Vector3(0, 0, 0.01), Color(0.13, 0.15, 0.08), 4, Vector3(0, 0, -1e4), 1)
	for k in 6:                                               # (old oil)
		var p := Vector2(rng.randf_range(-1, 6), rng.randf_range(-1.6, 3.5))
		var r := rng.randf_range(0.2, 0.6)
		for q in 8:
			var a0 := Vector2.from_angle(TAU * q / 8) * r
			var a1 := Vector2.from_angle(TAU * (q + 1) / 8) * r
			var z := Vector3(0, 0, 0.012)
			s.quad(up.call(p.x, p.y) + z, up.call(p.x + a0.x, p.y + a0.y) + z, up.call(p.x + a1.x, p.y + a1.y) + z, up.call(p.x, p.y) + z, Color(0.10, 0.095, 0.09), 4, Vector3(0, 0, -1e4), 1)
	# the kiosk
	_shade(s, up, -7.2, -2.4, -5.0, -1.6)
	s.box(-7.0, -2.6, -4.8, -1.8, -0.2, 2.6, WHITE, 0)
	s.box(-7.02, -2.58, -4.82, -1.78, -0.2, 0.7, Color(0.10, 0.22, 0.30), 4, 1)
	s.box(-7.4, -2.2, -5.2, -1.1, 2.6, 2.82, Color(0.33, 0.32, 0.30), 1)
	s.box(-7.42, -2.18, -5.22, -1.08, 2.66, 2.78, RED, 1, 1)
	for m: Array in [[-1.785, -6.5, -4.6, 0.9, 2.1, 2, Color(0.05, 0.08, 0.10, 0.5)], [-1.785, -4.0, -3.05, 0.0, 2.05, 3, Color(0.16, 0.09, 0.05)],
			[-4.815, -5.6, -4.2, 1.1, 2.0, 2, Color(0.05, 0.08, 0.10, 0.5)]]:
		s.quad(Vector3(m[1], m[0], m[3]), Vector3(m[2], m[0], m[3]), Vector3(m[2], m[0], m[4]), Vector3(m[1], m[0], m[4]), m[6], m[5], Vector3(-4.8, -3.3, 1.2))
	# the island and its pumps
	_shade(s, up, 0.2, 5.4, 0.0, 1.3)
	var k: float = maxf(up.call(0.3, 0.6).z, up.call(5.1, 0.6).z)       # (over the ground's own bumps)
	s.box(0.3, 5.1, 0.15, 1.05, -0.4, k + 0.14, Color(0.40, 0.39, 0.36))
	for p: Vector2 in PUMPS:
		s.block([p.x - 0.30, p.x + 0.30, 0.20, k + 0.14], [p.x - 0.28, p.x + 0.28, 0.18, 1.35], RED, 7, p.y)
		s.block([p.x - 0.32, p.x + 0.32, 0.22, 1.35], [p.x - 0.24, p.x + 0.24, 0.15, 1.72], WHITE, 7, p.y)
		for m: float in [-1.0, 1.0]:
			s.quad(Vector3(p.x - 0.2, p.y + 0.215 * m, 1.02), Vector3(p.x + 0.2, p.y + 0.215 * m, 1.02), Vector3(p.x + 0.2, p.y + 0.215 * m, 1.28), Vector3(p.x - 0.2, p.y + 0.215 * m, 1.28), Color(0.62, 0.60, 0.50), 2, Vector3(p.x, p.y, 1.0))
		s.box(p.x + 0.30, p.x + 0.36, p.y - 0.05, p.y + 0.05, 0.75, 1.15, Color(0.05, 0.05, 0.05))
	# the shelf by the kiosk's side, tyres, a barrel, the bench
	s.box(SHELF.x - 0.75, SHELF.x + 0.05, SHELF.y - 0.7, SHELF.y + 0.7, 0.0, 1.3, Color(0.24, 0.27, 0.28), 7)
	for i in 4:
		s.block([-1.95, -1.25, 0.35, 0.02 + i * 0.2], [-1.95, -1.25, 0.35, 0.19 + i * 0.2], Color(0.03, 0.03, 0.032), 4, -4.5)
	s.block([6.6, 7.2, 0.3, 0.0], [6.6, 7.2, 0.3, 0.88], Color(0.08, 0.18, 0.30), 4, -3.4)
	s.box(-6.6, -4.7, -1.45, -1.05, 0.40, 0.46, Color(0.25, 0.14, 0.07))
	for x: float in [-6.4, -4.95]:
		s.box(x, x + 0.08, -1.42, -1.08, 0.0, 0.40, Color(0.10, 0.10, 0.10))
	# the sign on its post, by the road
	s.box(-6.9, -6.78, 4.7, 4.82, -0.3, 4.4, WHITE)
	s.box(-7.9, -5.8, 4.70, 4.82, 3.6, 4.5, RED)
	add_child(s.node(seen, scan))
	var t := Label3D.new()
	t.text = "BENZINĂ"
	t.font_size = 96
	t.pixel_size = 0.0052
	t.outline_size = 0
	t.modulate = Color(0.98, 0.95, 0.85)
	t.double_sided = true
	t.render_priority = 2                                     # (over the board it is on)
	t.layers = 3
	t.position = Shape.g(Vector3(-6.85, 4.66, 4.05))
	add_child(t)                                              # (toward the viewer, from the south; and to the road)
	var t2 := t.duplicate() as Label3D
	t2.position = Shape.g(Vector3(-6.85, 4.86, 4.05))
	t2.rotation.y = PI
	add_child(t2)
	for r: Array in [[Vector2(-4.8, -3.3), Vector2(2.2, 1.5)], [Vector2(2.7, 0.6), Vector2(2.4, 0.45)], [Vector2(-1.85, -3.3), Vector2(0.75, 1.5)],
			[Vector2(6.9, -3.4), Vector2(0.3, 0.3)], [Vector2(-6.84, 4.76), Vector2(0.1, 0.1)]]:
		boxes.append([to_place(r[0]), r[1], ang])


func _shade(s: Shape, up: Callable, x0: float, x1: float, y0: float, y1: float) -> void:
	var z := Vector3(0, 0, 0.015)
	s.quad(up.call(x0, y0) + z, up.call(x1, y0) + z, up.call(x1, y1) + z, up.call(x0, y1) + z, Color(0.13, 0.13, 0.13), 4, Vector3(0, 0, -1e4), 1)


func pump(p: Vector2) -> int:
	for i in 2:
		if p.distance_to(to_place(PUMPS[i])) < 1.7:
			return i
	return -1


func shelf(p: Vector2) -> bool:
	return p.distance_to(to_place(SHELF)) < 1.7
