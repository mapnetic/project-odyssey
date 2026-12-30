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
				beam(5.25, 6.10, 0.065, 0.085, 0.09, 0.10, DARK)
				beam(6.10, LOW + 0.03, 0.10, 0.11, 0.07, 0.08, STEEL.darkened(0.35))      # the ankle (its foot: feet.gd)
		got.append([st.commit(), int(k > 1), [0.0, IN_UP, 0.0, 1.65, IN_LOW][k]])
	return got


## a toe of a foot, along x from its hinge, in metres (feet.gd)
func toe() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	beam(-0.12, 0.26, 0.17, 0.17, 0.20, 0.17, STEEL.darkened(0.45))
	beam(0.20, 1.50, 0.28, 0.13, 0.62, 0.09, PAINT.darkened(0.15), 0.05)
	beam(0.24, 1.55, 0.31, 0.06, 0.66, 0.06, DARK, -0.08)                    # rubber under it
	beam(1.46, 1.58, 0.64, 0.12, 0.56, 0.10, AMBER.darkened(0.15), 0.03)
	beam(1.55, 2.10, 0.48, 0.10, 0.07, 0.03, STEEL.darkened(0.40), -0.03)     # its claw
	return st.commit()


## the round rubber sole for a road, under the ankle at 0
func sole() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[0.95, 1.10, -0.50, -0.24, DARK], [0.62, 0.40, -0.24, 0.0, STEEL.darkened(0.4)]]:
		for i in 12:
			var p := func(k: float, r: float, z: float) -> Vector3: return Vector3(cos(TAU * k / 12) * r, sin(TAU * k / 12) * r, z)
			mid = Vector3(0, 0, (ring[2] + ring[3]) / 2.0)
			quad(p.call(i, ring[0], ring[2]), p.call(i + 1, ring[0], ring[2]), p.call(i + 1, ring[1], ring[3]), p.call(i, ring[1], ring[3]), ring[4])
			quad(Vector3(0, 0, ring[3]), p.call(i, ring[1], ring[3]), p.call(i + 0.5, ring[1], ring[3]), p.call(i + 1, ring[1], ring[3]), ring[4])
	return st.commit()


## the blade that clears a road, in metres, its foot at 0 (blade.gd): two hollow wings, a hood over the drum, a striped edge
func blade() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := STEEL.darkened(0.45)
	block([-0.10, 0.10, 4.2, 0.0], [-0.42, -0.22, 4.2, 0.55], STEEL.darkened(0.25), 0.0, true)
	block([-0.42, -0.22, 4.2, 0.55], [-0.40, -0.20, 4.2, 1.15], PAINT, 0.0, true)
	block([-0.40, -0.20, 4.2, 1.15], [-0.05, 0.15, 4.2, 1.65], PAINT, 0.0, true)
	block([-0.10, 0.75, 4.2, 1.62], [0.0, 0.70, 4.2, 1.74], PAINT.darkened(0.2), 0.0, true)
	for i in 14: block([0.70, 0.78, 0.15, 1.56], [0.70, 0.78, 0.15, 1.76], AMBER if i % 2 else DARK, -3.9 + i * 0.6, true)
	for y: float in [4.2, -4.2]: block([-0.35, 1.45, 0.07, 0.10], [-0.10, 0.85, 0.07, 1.70], PAINT.darkened(0.3), y, true)
	for y: float in [-2.5, 0.0, 2.5]: block([-0.62, -0.30, 0.16, 0.25], [-0.60, -0.10, 0.16, 1.45], iron, y, true)
	return st.commit()


## its drum, along y, teeth all round
func drum() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(k: float, r: float, y: float) -> Vector3: return Vector3(cos(TAU * k / 10) * r, y, sin(TAU * k / 10) * r)
	mid = Vector3.ZERO
	for i in 10:
		quad(p.call(i, 0.38, -4.05), p.call(i + 1, 0.38, -4.05), p.call(i + 1, 0.38, 4.05), p.call(i, 0.38, 4.05), STEEL.darkened(0.5))
		for y: float in [-4.05, 4.05]: quad(Vector3(0, y, 0), p.call(i, 0.38, y), p.call(i + 0.5, 0.38, y), p.call(i + 1, 0.38, y), DARK)
	for i in 40:
		var y := -3.9 + i * 0.2
		var a := i * 3.7
		mid = p.call(a, 0.40, y)
		quad(p.call(a - 0.5, 0.36, y - 0.07), p.call(a - 0.5, 0.36, y + 0.07), p.call(a + 0.2, 0.62, y + 0.05), p.call(a + 0.2, 0.62, y - 0.05), STEEL)
		quad(p.call(a + 0.6, 0.36, y - 0.07), p.call(a + 0.6, 0.36, y + 0.07), p.call(a + 0.2, 0.62, y + 0.05), p.call(a + 0.2, 0.62, y - 0.05), STEEL.darkened(0.3))
	return st.commit()


## what a wheel hangs on: 0 to 1 along x (rolls.gd stretches it)
func arm() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	beam(0.0, 1.0, 0.05, 0.10, 0.04, 0.07, STEEL.darkened(0.5))
	return st.commit()
