extends "res://scripts/car_mesh.gd"
## The courier's off-road car, built in code (Adrian, 26 and 27 Dec 2026: "maybe not an ordinary car... an off-road one?", "make the off-road
## car"): square, short and tall, in the spirit of the old Romanian ones, with a name of its own to come. x forward, y left, z up.

const R := 0.38                          # the wheels
const WIDE := 0.13                       # half their width
const F := 1.18                          # the axles
const B := -1.17
const TRACK := 0.72
const HALF := Vector2(2.08, 0.87)
const ROOF := Color(0.80, 0.77, 0.66, 1)
const LAMP := Color(0.95, 0.93, 0.82, 1)
const CARD := Color(0.47, 0.33, 0.19, 1)
const TAPE := Color(0.66, 0.55, 0.36, 1)


## a flat disc of n sides, looking along the car
func disc(x: float, y: float, z: float, r: float, col: Color, toward := 1.0, n := 10) -> void:
	mid = Vector3(x - toward, y, z)
	var c := Vector3(x, y, z)
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var m := (a + b) / 2
		quad(c, c + Vector3(0, cos(a), sin(a)) * r, c + Vector3(0, cos(m), sin(m)) * r, c + Vector3(0, cos(b), sin(b)) * r, col)


func parcel(x0: float, x1: float, half: float, z0: float, z1: float, y: float, col := CARD) -> void:
	block([x0, x1, half, z0], [x0, x1, half, z1], col, y)
	var m := (x0 + x1) / 2
	block([m - 0.03, m + 0.03, half + 0.004, z0], [m - 0.03, m + 0.03, half + 0.004, z1 + 0.005], TAPE, y)


func body() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	block([-1.80, 1.85, 0.42, 0.36], [-1.80, 1.85, 0.42, 0.56], DARK, 0.0, true)       # the frame, high over the ground
	for x: float in [F, B]:                                                            # the axles
		block([x - 0.06, x + 0.06, 0.62, 0.30], [x - 0.06, x + 0.06, 0.62, 0.42], DARK, 0.0, true)
	block([-1.90, 1.82, 0.62, 0.52], [-1.90, 1.82, 0.62, 0.98], DARK, 0.0, true)       # what is seen in the arches
	# the sides, open over the wheels
	var o := 0.47
	for p: Array in [[-1.92, B - o], [B + o, F - o], [F + o, 1.84]]:
		for s: float in [1.0, -1.0]:
			block([p[0], p[1], 0.10, 0.50], [p[0], p[1], 0.10, 0.93], PAINT, 0.70 * s, true)
	block([-1.92, 1.84, 0.80, 0.90], [-1.92, 1.84, 0.80, 1.03], PAINT)
	for x: float in [F, B]:                                                            # the wings' edges, square
		for s: float in [1.0, -1.0]:
			block([x - o, x + o, 0.05, 0.86], [x - o + 0.07, x + o - 0.07, 0.05, 0.93], DARK, 0.83 * s, true)
			block([x - o - 0.05, x - o + 0.02, 0.05, 0.60], [x - o, x - o + 0.07, 0.05, 0.90], DARK, 0.83 * s)
			block([x + o - 0.02, x + o + 0.05, 0.05, 0.60], [x + o - 0.07, x + o, 0.05, 0.90], DARK, 0.83 * s)
	for s: float in [1.0, -1.0]:                                                       # a step under the doors
		block([B + 0.60, F - 0.60, 0.07, 0.40], [B + 0.60, F - 0.60, 0.07, 0.45], STEEL.darkened(0.4), 0.83 * s, true)
	# the nose
	var nose := block([1.70, 1.86, 0.66, 0.54], [1.70, 1.86, 0.64, 1.05], PAINT)
	pane(nose[0], 0.27, 0.73, 0.22, 0.88, DARK)
	for i in 5: pane(nose[0], 0.31 + i * 0.085, 0.345 + i * 0.085, 0.26, 0.84, PAINT, 0.02)
	for s: float in [1.0, -1.0]:
		disc(1.885, 0.50 * s, 0.84, 0.125, STEEL)
		disc(1.895, 0.50 * s, 0.84, 0.10, LAMP)
		disc(1.885, 0.50 * s, 0.63, 0.05, Color(0.85, 0.40, 0.08, 1))
	block([0.62, 1.84, 0.63, 1.03], [0.66, 1.80, 0.57, 1.14], PAINT)                   # the bonnet, a rib along it
	block([0.70, 1.76, 0.16, 1.14], [0.74, 1.70, 0.13, 1.17], PAINT)
	block([1.93, 2.05, 0.84, 0.50], [1.93, 2.05, 0.84, 0.64], STEEL.darkened(0.35), 0.0, true)       # the bumpers, a winch
	block([1.84, 1.93, 0.30, 0.50], [1.84, 1.93, 0.30, 0.60], DARK, 0.0, true)
	block([1.95, 2.08, 0.20, 0.64], [1.95, 2.06, 0.20, 0.76], DARK)
	block([-2.03, -1.92, 0.82, 0.50], [-2.03, -1.92, 0.82, 0.62], STEEL.darkened(0.35), 0.0, true)
	# the cab: nearly upright glass, a light roof
	var cab := block([-1.90, 0.62, 0.76, 1.03], [-1.86, 0.40, 0.69, 1.68], PAINT)
	pane(cab[0], 0.06, 0.485, 0.14, 0.90, GLASS)
	pane(cab[0], 0.515, 0.94, 0.14, 0.90, GLASS)
	pane(cab[2], 0.08, 0.42, 0.18, 0.88, GLASS)
	pane(cab[2], 0.60, 0.92, 0.18, 0.88, GLASS)
	for i in 2:
		var f: Array = cab[1 + i * 2]
		for w: Array in [[0.07, 0.30], [0.35, 0.60], [0.65, 0.94]]:
			var a: float = w[0] if i == 0 else 1.0 - w[1]
			var b: float = w[1] if i == 0 else 1.0 - w[0]
			pane(f, a, b, 0.16, 0.88, GLASS)
	for u: float in [0.32, 0.63]:                                                      # the doors' edges
		pane(cab[1], u, u + 0.005, 0.0, 1.0, DARK)
		pane(cab[3], 1.0 - u - 0.005, 1.0 - u, 0.0, 1.0, DARK)
	block([-1.90, 0.46, 0.73, 1.68], [-1.86, 0.41, 0.69, 1.76], ROOF)
	for s: float in [1.0, -1.0]:
		block([0.52, 0.60, 0.09, 1.10], [0.52, 0.60, 0.09, 1.28], DARK, 0.87 * s)      # the mirrors
		mid = Vector3(-1.0, 0.7 * s, 0.8)                                              # the tail's lights
		block([-1.94, -1.90, 0.06, 0.72], [-1.94, -1.90, 0.06, 0.90], Color(0.45, 0.03, 0.02, 0.2), 0.68 * s)
	block([0.55, 0.65, 0.05, 1.03], [0.45, 0.53, 0.05, 1.80], DARK, -0.80)              # the snorkel
	# the spare wheel on its back door
	for i in 12:
		var a0 := TAU * i / 12
		var a1 := TAU * (i + 1) / 12
		mid = Vector3(-2.05, 0.05, 1.12)
		var p := func(t: float, x: float) -> Vector3: return Vector3(x, 0.05 + cos(t) * 0.36, 1.12 + sin(t) * 0.36)
		quad(p.call(a0, -1.90), p.call(a1, -1.90), p.call(a1, -2.12), p.call(a0, -2.12), DARK)
	disc(-2.12, 0.05, 1.12, 0.36, DARK, -1.0, 12)
	disc(-2.13, 0.05, 1.12, 0.19, STEEL, -1.0, 10)
	# the rack and the day's parcels
	for s: float in [1.0, -1.0]:
		block([-1.74, 0.26, 0.018, 1.84], [-1.74, 0.26, 0.018, 1.88], DARK, 0.62 * s)
		for x: float in [-1.6, -0.75, 0.1]: block([x - 0.02, x + 0.02, 0.02, 1.76], [x - 0.02, x + 0.02, 0.02, 1.85], DARK, 0.62 * s)
	for i in 6: block([-1.74 + i * 0.39, -1.69 + i * 0.39, 0.62, 1.83], [-1.74 + i * 0.39, -1.69 + i * 0.39, 0.62, 1.855], DARK)
	parcel(-1.60, -0.95, 0.25, 1.86, 2.13, 0.26)
	parcel(-1.50, -1.08, 0.17, 1.86, 2.04, -0.26, Color(0.56, 0.42, 0.26, 1))
	parcel(-0.82, -0.42, 0.21, 1.86, 2.02, 0.30, Color(0.38, 0.27, 0.16, 1))
	parcel(-0.88, -0.30, 0.20, 1.86, 2.08, -0.28)
	block([-0.22, 0.02, 0.09, 1.86], [-0.22, 0.02, 0.09, 2.14], Color(0.42, 0.06, 0.04, 1), -0.40)       # a can
	block([-0.24, 0.16, 0.26, 1.86], [-0.20, 0.12, 0.22, 1.99], Color(0.18, 0.21, 0.13, 1), 0.22)        # a tarpaulin, rolled
	return st.commit()


func wheel() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	for i in n:
		mid = Vector3.ZERO
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		var w := Vector3(0, WIDE, 0)
		var r := R if i % 2 == 0 else R - 0.018                                        # (the tread's blocks)
		quad(a * r - w, b * r - w, b * r + w, a * r + w, DARK if i % 2 == 0 else DARK.darkened(0.5))
		for s: float in [1.0, -1.0]:
			quad(w * s, a * r + w * s, (a + b).normalized() * r + w * s, b * r + w * s, DARK)
			var hub := ROOF if i % 6 < 4 else ROOF.darkened(0.55)
			quad(w * s * 1.10, a * 0.21 + w * s * 1.10, (a + b).normalized() * 0.21 + w * s * 1.10, b * 0.21 + w * s * 1.10, hub)
			quad(w * s * 1.2, a * 0.07 + w * s * 1.2, (a + b).normalized() * 0.07 + w * s * 1.2, b * 0.07 + w * s * 1.2, DARK)
	return st.commit()
