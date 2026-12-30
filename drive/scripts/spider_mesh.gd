extends "res://scripts/truck_mesh.gd"
## The walking machine, built in code (Adrian, 30 Dec 2026: "instead of the truck... a machine with eight spider's legs, much larger... that walks over the
## ground like a spider"): worn plant, not a robot: a hull that hangs between its legs, its eyes ahead, nine trucks' loads on its back. (A hull as narrow as
## the lanes, 4 m, was tried twice: "I don't want the narrowed one"; of it the thin legs stayed.) As built here it is a third of its size (spider.gd: K).
## x forward, y left, z up; the hull's middle is 0, 0, 0; a leg's piece lies along x from its joint.

const A := 4.6                           # a leg's upper piece, its lower one (m)
const LOW := 6.4
const HIPS := [Vector2(1.55, 1.15), Vector2(0.55, 1.30), Vector2(-0.55, 1.30), Vector2(-1.55, 1.15)]      # on its left; the right ones mirrored
const LIFT := -0.92                      # the truck's bed, moved to the hull's top


## a beam along x, its half width and half height at each end
func beam(x0: float, x1: float, w0: float, h0: float, w1: float, h1: float, col: Color, z := 0.0) -> void:
	mid = Vector3((x0 + x1) / 2, 0, z)
	var a := []
	var b := []
	for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		a.append(Vector3(x0, c.x * w0, z + c.y * h0))
		b.append(Vector3(x1, c.x * w1, z + c.y * h1))
	for i in 4: quad(a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i], col)
	quad(a[0], a[1], a[2], a[3], col)
	quad(b[0], b[1], b[2], b[3], col)


func body() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := STEEL.darkened(0.45)
	block([-2.0, 2.0, 0.80, -0.75], [-2.7, 2.5, 1.15, -0.25], DARK, 0.0, true)
	var hull := block([-2.8, 2.5, 1.20, -0.25], [-2.9, 2.3, 1.12, 0.22], PAINT, 0.0, true)
	for f: Array in [hull[1], hull[3]]:
		for i in 4: pane(f, 0.10 + i * 0.22, 0.24 + i * 0.22, 0.25, 0.75, DARK)
	for h: Vector2 in HIPS:                                                            # the hips
		for s: float in [1.0, -1.0]:
			block([h.x - 0.40, h.x + 0.40, 0.34, -0.42], [h.x - 0.34, h.x + 0.34, 0.30, 0.36], iron, h.y * s, true)
			block([h.x - 0.20, h.x + 0.20, 0.18, 0.36], [h.x - 0.16, h.x + 0.16, 0.14, 0.46], DARK, h.y * s)
	# the head
	var head := block([2.2, 3.55, 0.82, -0.45], [2.2, 3.25, 0.76, 0.55], PAINT, 0.0, true)
	pane(head[0], 0.08, 0.92, 0.42, 0.86, GLASS)
	for i in 4: disc(3.52, -0.54 + i * 0.36, -0.22, 0.12, LAMP)
	block([1.55, 3.27, 0.80, 0.55], [1.60, 3.15, 0.72, 0.74], ROOF)
	for s: float in [1.0, -1.0]: block([1.72, 1.92, 0.10, 0.74], [1.74, 1.90, 0.08, 0.92], AMBER, 0.56 * s)
	for i in 12:
		var p := func(t: float, z: float) -> Vector3: return Vector3(2.55 + cos(t) * 0.24, sin(t) * 0.24, z)
		mid = Vector3(2.55, 0, 0.9)
		quad(p.call(TAU * i / 12, 0.74), p.call(TAU * (i + 1) / 12, 0.74), p.call(TAU * (i + 1) / 12, 1.02), p.call(TAU * i / 12, 1.02), DARK)
		mid = Vector3(2.55, 0, 0.5)
		quad(Vector3(2.55, 0, 1.02), p.call(TAU * i / 12, 1.02), p.call(TAU * (i + 0.5) / 12, 1.02), p.call(TAU * (i + 1) / 12, 1.02), STEEL)
	# its back: the bed
	var z := FLOOR + LIFT
	block([-3.45, 0.95, 1.12, z - 0.16], [-3.45, 0.95, 1.12, z - 0.03], DARK, 0.0, true)
	for i in 8: block([-3.40, 0.90, 0.125, z - 0.03], [-3.40, 0.90, 0.125, z], WOOD.lightened(0.05 * (i * 5 % 3)), -0.98 + i * 0.28)
	for s: float in [1.0, -1.0]:
		block([-3.45, 0.95, 0.03, z - 0.06], [-3.45, 0.95, 0.03, z + 0.36], PAINT, 1.10 * s)
		for x: float in [-3.40, -1.95, -0.50, 0.90]: block([x - 0.04, x + 0.04, 0.025, z - 0.10], [x - 0.04, x + 0.04, 0.025, z + 0.39], DARK, 1.14 * s)
		block([-3.52, -3.46, 0.14, z - 0.32], [-3.52, -3.46, 0.14, z - 0.18], Color(0.45, 0.03, 0.02, 0.2), 0.85 * s)
	block([-3.48, -3.42, 1.10, z - 0.06], [-3.48, -3.42, 1.10, z + 0.36], PAINT)
	block([0.92, 0.98, 1.10, z - 0.06], [0.92, 0.98, 1.10, z + 0.55], PAINT)
	for s: float in [1.0, -1.0]:                                                       # what tells its size: a rail round it, a ladder, small windows
		for i in 9: block([-2.70 + i * 0.6, -2.685 + i * 0.6, 0.008, 0.22], [-2.70 + i * 0.6, -2.685 + i * 0.6, 0.008, 0.58], AMBER, 1.17 * s)
		for h: float in [0.40, 0.57]: block([-2.70, 2.10, 0.008, h], [-2.70, 2.10, 0.008, h + 0.015], AMBER, 1.17 * s)
		for i in 5: block([2.42 + i * 0.16, 2.52 + i * 0.16, 0.02, 0.12], [2.42 + i * 0.16, 2.52 + i * 0.16, 0.02, 0.30], GLASS, 0.79 * s)
	for y: float in [-0.09, 0.09]: block([-3.56, -3.53, 0.010, -1.30], [-3.56, -3.53, 0.010, 0.0], STEEL, y)
	for i in 10: block([-3.555, -3.535, 0.09, -1.25 + i * 0.12], [-3.555, -3.535, 0.09, -1.23 + i * 0.12], STEEL)
	return st.commit()


## what it carries, at its own size: the truck's bed nine times over, on a bed k times larger
func cargo(kind: int, k: float) -> ArrayMesh:
	var one := freight(kind)
	var all := SurfaceTool.new()
	for i in 3:
		for j in 3:
			all.append_from(one, 0, Transform3D(Basis(Vector3.UP, PI if (i + j) % 2 else 0.0), Vector3(-3.75 + (i - 1) * 4.2 + (-1.35 if (i + j) % 2 else 1.35), (FLOOR + LIFT) * k - FLOOR, (j - 1) * 2.1)))
	return all.commit()


## a leg's pieces, each along x from its joint: the upper one in two, the lower one in three, that slide into one another as a crane's do
## [mesh, 0 the upper or 1 the lower, how far it slides in]
const IN_UP := 1.7
const IN_LOW := 3.2


func leg() -> Array:
	var got := []
	for k in 5:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match k:
			0:
				beam(-0.17, 0.17, 0.12, 0.17, 0.12, 0.17, DARK)
				beam(0.14, 2.45, 0.095, 0.15, 0.085, 0.13, PAINT)
				beam(2.37, 2.60, 0.10, 0.15, 0.10, 0.15, DARK)                     # its collar
				beam(0.60, 2.35, 0.03, 0.03, 0.03, 0.03, STEEL, -0.19)              # the ram under it
				beam(0.35, 1.4, 0.045, 0.045, 0.045, 0.045, DARK, -0.19)
			1:
				beam(2.10, A - 0.18, 0.068, 0.105, 0.065, 0.10, PAINT.darkened(0.12))
				beam(A - 0.45, A - 0.30, 0.08, 0.12, 0.08, 0.12, STEEL)
				beam(A - 0.17, A + 0.17, 0.11, 0.15, 0.11, 0.15, DARK)              # the knee
			2:
				beam(0.0, 0.5, 0.08, 0.11, 0.09, 0.135, DARK)
				beam(0.5, 1.8, 0.09, 0.135, 0.085, 0.125, PAINT)
				beam(1.75, 1.93, 0.095, 0.135, 0.095, 0.135, DARK)
			3:
				beam(1.75, 3.6, 0.068, 0.105, 0.065, 0.10, STEEL.darkened(0.45))
				beam(3.45, 3.65, 0.075, 0.11, 0.075, 0.11, AMBER)
			4:
				beam(3.5, 5.3, 0.052, 0.08, 0.048, 0.072, STEEL.darkened(0.25))
				beam(5.25, 5.50, 0.062, 0.085, 0.065, 0.088, DARK)
				beam(5.45, LOW + 0.03, 0.058, 0.080, 0.060, 0.062, DARK.lightened(0.05))      # the ankle (its foot: feet.gd)
		got.append([st.commit(), int(k > 1), [0.0, IN_UP, 0.0, 1.65, IN_LOW][k]])
	return got


# --- the feet (feet.gd), in metres: each toe's pieces, along x from their hinges

const HORN := Color(0.105, 0.095, 0.085)

## a rounded piece through rings [x, half its width, its bottom, its top]; the squarer, the nearer 0
func loft(rings: Array, col: Color, y := 0.0, square := 0.75) -> void:
	var at := func(r: Array, k: int) -> Vector3:
		var c := cos(TAU * (k + 0.5) / 10)
		var u := sin(TAU * (k + 0.5) / 10)
		return Vector3(r[0], y + r[1] * signf(c) * pow(absf(c), square), (r[2] + r[3]) / 2.0 + (r[3] - r[2]) / 2.0 * signf(u) * pow(absf(u), square))
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		mid = Vector3((a[0] + b[0]) / 2.0, y, (a[2] + a[3] + b[2] + b[3]) / 4.0)
		for k in 10: quad(at.call(a, k), at.call(a, k + 1), at.call(b, k + 1), at.call(b, k), col)
	for r: Array in [rings[0], rings[-1]]:
		mid = Vector3((rings[0][0] + rings[-1][0]) / 2.0, y, (r[2] + r[3]) / 2.0)
		for k in range(0, 10, 2): quad(mid * Vector3(0, 1, 1) + Vector3(r[0], 0, 0), at.call(r, k), at.call(r, k + 1), at.call(r, k + 2), col)


func _piece(make: Callable) -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	make.call()
	return st.commit()


## a sharp point, down from the ankle along x, and one of the fins on it that keep it from sinking
func spike() -> Array:
	return [
		_piece(func() -> void:
			loft([[-0.30, 0.20, -0.20, 0.20], [0.10, 0.20, -0.20, 0.20], [1.30, 0.13, -0.13, 0.13]], DARK.lightened(0.05), 0.0, 1.0)
			loft([[1.26, 0.18, -0.18, 0.18], [1.50, 0.18, -0.18, 0.18]], STEEL.darkened(0.35), 0.0, 1.0)),      # (the fins' collar)
		_piece(func() -> void:
			loft([[0.0, 0.13, -0.13, 0.13], [0.85, 0.01, -0.01, 0.01]], STEEL.darkened(0.15), 0.0, 1.0)),
		_piece(func() -> void:
			loft([[0.0, 0.16, -0.05, 0.10], [0.25, 0.17, -0.05, 0.08], [0.95, 0.03, -0.05, -0.01]], STEEL.darkened(0.38), 0.0, 0.6))]


## the chamois': the pastern with its dewclaw, half a hoof
func hoof() -> Array:
	return [
		_piece(func() -> void:
			loft([[-0.25, 0.26, -0.24, 0.24], [0.0, 0.34, -0.32, 0.32], [0.45, 0.27, -0.25, 0.25], [0.95, 0.36, -0.36, 0.34]], PAINT.darkened(0.25))
			loft([[0.15, 0.15, -0.50, -0.24], [0.50, 0.13, -0.66, -0.36], [0.78, 0.05, -0.70, -0.54]], HORN)),
		_piece(func() -> void:
			loft([[-0.62, 0.30, -0.30, 0.22], [-0.35, 0.40, -0.40, 0.40], [0.10, 0.41, -0.40, 0.42], [0.35, 0.40, -0.40, 0.26]], PAINT.darkened(0.25), 0.0, 0.7)
			loft([[-0.72, 0.30, -0.54, -0.20], [-0.40, 0.43, -0.54, -0.06], [0.25, 0.47, -0.54, 0.22], [0.75, 0.42, -0.54, 0.02], [1.12, 0.30, -0.54, -0.20], [1.30, 0.17, -0.54, -0.34]], HORN.lightened(0.07), 0.0, 0.55)
			loft([[-0.70, 0.30, -0.62, -0.52], [-0.38, 0.46, -0.62, -0.52], [0.25, 0.50, -0.62, -0.52], [0.75, 0.45, -0.62, -0.52], [1.14, 0.33, -0.62, -0.52], [1.36, 0.18, -0.62, -0.52]], STEEL.darkened(0.25), 0.0, 0.5))]


## a heron's: two bones with their knuckles, the last with its claw
func bird() -> Array:
	var bone := func(l: float, w: float, col: Color) -> void:
		loft([[-0.22, 0.10, -0.08, 0.14], [-0.08, w * 1.45, -0.15, 0.26], [0.10, w * 1.45, -0.15, 0.26], [0.28, w, -0.12, 0.17], [l - 0.15, w * 0.88, -0.11, 0.14]], col)
		loft([[-0.05, w * 1.35, -0.19, -0.08], [l * 0.45, w * 1.25, -0.20, -0.08], [l - 0.12, w * 0.9, -0.17, -0.08]], HORN)
	return [
		_piece(func() -> void: bone.call(1.05, 0.21, PAINT.darkened(0.2))),
		_piece(func() -> void: bone.call(0.95, 0.18, PAINT.darkened(0.3))),
		_piece(func() -> void:
			bone.call(0.80, 0.15, PAINT.darkened(0.4))
			loft([[0.58, 0.14, -0.10, 0.17], [0.80, 0.11, -0.05, 0.18], [1.02, 0.07, -0.08, 0.09], [1.22, 0.015, -0.17, -0.12]], HORN.lightened(0.05)))]


## a beetle's: three small joints, heart-shaped, the last with its two hooks and the pad between them
func insect() -> Array:
	var joint := func(l: float, w: float, col: Color) -> void:
		loft([[-0.12, w * 0.45, -0.14, 0.14], [0.10, w * 0.60, -0.17, 0.18], [l * 0.70, w, -0.24, 0.21], [l + 0.10, w * 0.80, -0.22, 0.12]], col)
		loft([[l * 0.35, w * 0.7, -0.32, -0.16], [l * 0.85, w * 0.85, -0.34, -0.16], [l + 0.08, w * 0.6, -0.30, -0.16]], HORN)
	return [
		_piece(func() -> void: joint.call(0.85, 0.36, PAINT.darkened(0.2))),
		_piece(func() -> void: joint.call(0.75, 0.40, PAINT.darkened(0.28))),
		_piece(func() -> void: joint.call(0.70, 0.44, PAINT.darkened(0.36))),
		_piece(func() -> void:
			loft([[-0.12, 0.18, -0.13, 0.13], [0.25, 0.22, -0.16, 0.20], [0.62, 0.34, -0.18, 0.20], [0.80, 0.26, -0.16, 0.12]], PAINT.darkened(0.45))
			loft([[0.35, 0.22, -0.30, -0.10], [0.85, 0.42, -0.30, -0.12], [1.25, 0.34, -0.30, -0.16], [1.42, 0.16, -0.30, -0.20]], HORN)
			for y: float in [1.0, -1.0]:                      # (its hooks, curved out and down)
				var was := [Vector3(0.55, 0.16, 0.05), 0.17]
				for k: Array in [[Vector3(0.95, 0.48, 0.20), 0.15], [Vector3(1.35, 0.72, 0.12), 0.11], [Vector3(1.65, 0.78, -0.08), 0.07], [Vector3(1.80, 0.72, -0.30), 0.015]]:
					var a: Vector3 = was[0] * Vector3(1, y, 1)
					var b: Vector3 = k[0] * Vector3(1, y, 1)
					var n := (b - a).normalized()
					var u := n.cross(Vector3(0, 0, 1)).normalized()
					var v := u.cross(n)
					mid = (a + b) / 2.0
					for q in 6:
						var o := func(e: int, r: float) -> Vector3: return (u * cos(TAU * e / 6) + v * sin(TAU * e / 6)) * r
						quad(a + o.call(q, was[1]), a + o.call(q + 1, was[1]), b + o.call(q + 1, k[1]), b + o.call(q, k[1]), HORN.lightened(0.05))
					was = k)]


## what a wheel hangs on: 0 to 1 along x (rolls.gd stretches it)
func arm() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	beam(0.0, 1.0, 0.05, 0.10, 0.04, 0.07, STEEL.darkened(0.5))
	return st.commit()
