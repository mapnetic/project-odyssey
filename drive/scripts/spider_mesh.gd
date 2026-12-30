extends "res://scripts/truck_mesh.gd"
## The walking machine, built in code (Adrian, 30 Dec 2026: "instead of the truck... a machine with eight spider's legs, much larger... that walks over the
## ground like a spider"): worn plant, not a robot: a hull that hangs between its legs, its eyes ahead, three trucks' loads on its back. Long and narrow since
## "make the spider narrower, so that it fits on this road when it is folded": the village's lanes are 4.1 m wide, it is 4 with its legs folded. As built here it is a third of its size (spider.gd: K).
## x forward, y left, z up; the hull's middle is 0, 0, 0; a leg's piece lies along x from its joint.

const A := 4.6                           # a leg's upper piece, its lower one (m)
const LOW := 6.4
const HIPS := [Vector2(1.45, 0.50), Vector2(0.45, 0.50), Vector2(-0.55, 0.50), Vector2(-1.55, 0.50)]      # on its left; the right ones mirrored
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
	block([-3.05, 2.55, 0.26, -0.52], [-3.25, 2.75, 0.34, -0.20], DARK, 0.0, true)                    # the frame, the hull on it
	var hull := block([-3.30, 3.35, 0.50, -0.22], [-3.30, 3.30, 0.52, 0.18], PAINT, 0.0, true)
	for f: Array in [hull[1], hull[3]]:
		for u in 6: pane(f, 0.065 + u * 0.15, 0.175 + u * 0.15, 0.12, 0.30, DARK)
		pane(f, 0.0, 1.0, 0.86, 0.96, AMBER.darkened(0.25))
	for s: float in [1.0, -1.0]:
		for h: Vector2 in HIPS:                                                        # the hips
			block([h.x - 0.21, h.x + 0.21, 0.10, -0.26], [h.x - 0.17, h.x + 0.17, 0.09, 0.22], iron, h.y * s, true)
		for x: float in [0.95, -0.05, -1.05]:                                          # between them: batteries, tanks, a box of tools
			block([x - 0.24, x + 0.24, 0.05, -0.46], [x - 0.24, x + 0.24, 0.05, -0.06], [iron.darkened(0.3), PAINT.darkened(0.35), DARK][int(absf(x) * 2.0) % 3], 0.50 * s, true)
	# the cab: a sloping glass ahead, windows along it, a white roof with what it sees by
	var low := block([1.75, 3.50, 0.54, 0.02], [1.75, 3.46, 0.54, 0.34], PAINT, 0.0, true)
	for i in 3: pane(low[0], 0.22, 0.78, 0.18 + i * 0.22, 0.30 + i * 0.22, DARK)
	var top := block([1.75, 3.46, 0.54, 0.34], [1.80, 3.10, 0.48, 0.88], PAINT)
	pane(top[0], 0.06, 0.48, 0.10, 0.90, GLASS)
	pane(top[0], 0.52, 0.94, 0.10, 0.90, GLASS)
	for f: Array in [top[1], top[3]]:
		var r: bool = f == top[1]
		for u: float in [0.07, 0.40]: pane(f, u if r else 1.0 - u - 0.28, u + 0.28 if r else 1.0 - u, 0.18, 0.86, GLASS)
		pane(f, 0.72 if r else 0.05, 0.95 if r else 0.28, 0.25, 0.80, DARK)
	block([3.44, 3.58, 0.56, -0.24], [3.44, 3.56, 0.56, -0.04], iron, 0.0, true)       # the bumper, the lamps
	for y: float in [-0.42, -0.27, 0.27, 0.42]: disc(3.52, y, 0.12, 0.065, LAMP)
	block([1.72, 3.16, 0.50, 0.88], [1.78, 3.08, 0.45, 0.95], ROOF)
	for y: float in [-0.30, -0.10, 0.10, 0.30]: block([3.02, 3.12, 0.05, 0.95], [3.03, 3.11, 0.04, 1.02], DARK, y)
	for s: float in [1.0, -1.0]:
		block([1.86, 1.98, 0.05, 0.95], [1.88, 1.96, 0.04, 1.05], AMBER, 0.36 * s)
		block([3.18, 3.24, 0.05, 0.42], [3.18, 3.24, 0.05, 0.62], DARK, 0.60 * s)      # the mirrors
	for x: float in [2.12, 2.80]: block([x, x + 0.03, 0.43, 0.95], [x, x + 0.03, 0.43, 0.965], iron)
	block([2.22, 2.72, 0.17, 0.95], [2.26, 2.68, 0.15, 1.00], iron)
	for i in 12:
		var p := func(t: float, z: float) -> Vector3: return Vector3(2.47 + cos(t) * 0.12, sin(t) * 0.12, z)
		mid = Vector3(2.47, 0, 1.05)
		quad(p.call(TAU * i / 12, 1.00), p.call(TAU * (i + 1) / 12, 1.00), p.call(TAU * (i + 1) / 12, 1.14), p.call(TAU * i / 12, 1.14), DARK)
		mid = Vector3(2.47, 0, 0.8)
		quad(Vector3(2.47, 0, 1.14), p.call(TAU * i / 12, 1.14), p.call(TAU * (i + 0.5) / 12, 1.14), p.call(TAU * (i + 1) / 12, 1.14), STEEL)
	# behind it: a rack with its aerial, then the bed
	block([1.52, 1.72, 0.46, 0.18], [1.54, 1.70, 0.42, 0.74], iron)
	for i in 4: block([1.50, 1.53, 0.36, 0.28 + i * 0.11], [1.50, 1.53, 0.36, 0.33 + i * 0.11], DARK)
	block([1.60, 1.615, 0.008, 0.74], [1.60, 1.615, 0.008, 1.75], STEEL, 0.34)
	var z := FLOOR + LIFT
	block([-3.50, 1.44, 0.53, z - 0.18], [-3.50, 1.44, 0.53, z - 0.03], DARK, 0.0, true)
	for i in 8: block([-3.47, 1.41, 0.057, z - 0.03], [-3.47, 1.41, 0.057, z], WOOD.lightened(0.05 * (i * 5 % 3)), -0.434 + i * 0.124)
	for s: float in [1.0, -1.0]:
		block([-3.50, 1.44, 0.014, z - 0.05], [-3.50, 1.44, 0.014, z + 0.20], PAINT, 0.525 * s)
		for i in 7: block([-3.48 + i * 0.81, -3.42 + i * 0.81, 0.013, z - 0.10], [-3.48 + i * 0.81, -3.42 + i * 0.81, 0.013, z + 0.22], DARK, 0.548 * s)
		block([-3.56, -3.50, 0.09, z - 0.26], [-3.56, -3.50, 0.09, z - 0.16], Color(0.45, 0.03, 0.02, 0.2), 0.40 * s)
	block([-3.52, -3.48, 0.52, z - 0.05], [-3.52, -3.48, 0.52, z + 0.20], PAINT)
	block([1.42, 1.46, 0.52, z - 0.05], [1.42, 1.46, 0.52, z + 0.42], PAINT)
	for i in 9: block([-3.535, -3.52, 0.035, z - 0.05 + i * 0.027], [-3.535, -3.52, 0.035, z - 0.04 + i * 0.027], STEEL, -0.2)      # (steps up its tail)
	return st.commit()


## what it carries, at its own size: the truck's bed nine times over, on a bed k times larger
func cargo(kind: int, k: float) -> ArrayMesh:
	var one := freight(kind)
	var all := SurfaceTool.new()
	for i in 3:                                              # one behind the other, every second one turned about
		all.append_from(one, 0, Transform3D(Basis(Vector3.UP, PI if i % 2 else 0.0), Vector3(-3.10 + (i - 1) * 4.75 + (-1.35 if i % 2 else 1.35), (FLOOR + LIFT) * k - FLOOR, 0)))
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
				beam(5.25, 5.80, 0.07, 0.09, 0.11, 0.12, DARK)
				beam(5.80, LOW + 0.05, 0.11, 0.12, 0.03, 0.035, DARK.lightened(0.05))
		got.append([st.commit(), int(k > 1), [0.0, IN_UP, 0.0, 1.65, IN_LOW][k]])
	return got


## what a wheel hangs on: 0 to 1 along x (rolls.gd stretches it)
func arm() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	beam(0.0, 1.0, 0.05, 0.10, 0.04, 0.07, STEEL.darkened(0.5))
	return st.commit()
