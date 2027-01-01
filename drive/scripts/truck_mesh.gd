extends "res://scripts/jeep_mesh.gd"
## The courier's truck, built in code (Adrian, 30 Dec 2026: "if we made the car larger... a utility truck that can carry materials and provisions?"):
## 4x4, short, tall, a small cab over its front wheels and an open bed. It has no driver: its sensors are on the cab's roof. x forward, y left, z up.

const T_R := 0.56                        # the wheels
const T_WIDE := 0.19                     # half their width
const T_F := 2.10                        # the axles
const T_B := -1.75
const T_TRACK := 0.92
const T_HALF := Vector2(3.47, 1.15)
const FLOOR := 1.30                      # the bed's, over the ground
const WOOD := Color(0.36, 0.25, 0.14, 1)
const AMBER := Color(0.90, 0.42, 0.05, 1)
const LOADS := ["empty", "provisions", "materials"]
const TONS := [0.0, 4.0, 8.0]            # of each; materials up to:
const MOST := 14.0


func body() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := STEEL.darkened(0.45)
	block([-3.32, 3.25, 0.42, 0.66], [-3.32, 3.25, 0.42, 0.90], DARK, 0.0, true)       # the frame
	for x: float in [T_F, T_B]:
		block([x - 0.10, x + 0.10, 0.80, 0.46], [x - 0.10, x + 0.10, 0.80, 0.66], DARK, 0.0, true)
	for s: float in [1.0, -1.0]:                                                       # the batteries, between the wheels
		var bat := block([-0.98, 0.86, 0.27, 0.56], [-0.98, 0.86, 0.27, 1.06], iron, 0.78 * s, true)
		var f: Array = bat[3] if s > 0.0 else bat[1]
		for i in 5: pane(f, 0.06 + i * 0.185, 0.20 + i * 0.185, 0.18, 0.82, DARK)
		pane(f, 0.02, 0.98, 0.88, 0.96, AMBER, 0.02)
		block([0.95, 1.38, 0.13, 0.62], [0.95, 1.38, 0.13, 0.68], iron, 0.98 * s, true)      # the steps to the cab
		block([0.98, 1.38, 0.10, 0.92], [0.98, 1.38, 0.10, 0.97], iron, 0.98 * s, true)
		block([T_F - 0.72, T_F + 0.70, 0.17, 1.20], [T_F - 0.62, T_F + 0.60, 0.17, 1.29], DARK, 0.98 * s, true)      # the wings
		block([T_F - 0.80, T_F - 0.72, 0.17, 0.80], [T_F - 0.72, T_F - 0.62, 0.17, 1.24], DARK, 0.98 * s)
		block([T_B - 0.74, T_B - 0.68, 0.18, 0.52], [T_B - 0.74, T_B - 0.68, 0.18, 1.14], DARK, 0.92 * s)            # the back ones' flaps
	# the nose
	var nose := block([2.55, 3.32, 0.80, 0.86], [2.55, 3.26, 0.78, 1.46], PAINT)
	pane(nose[0], 0.26, 0.74, 0.20, 0.86, DARK)
	for i in 4: pane(nose[0], 0.28, 0.72, 0.26 + i * 0.15, 0.33 + i * 0.15, PAINT, 0.02)
	block([2.50, 3.26, 0.78, 1.46], [2.50, 3.10, 0.70, 1.62], PAINT)
	for s: float in [1.0, -1.0]:
		disc(3.335, 0.60 * s, 1.18, 0.14, STEEL)
		disc(3.345, 0.60 * s, 1.18, 0.11, LAMP)
		disc(3.485, 0.95 * s, 0.80, 0.05, AMBER)
	block([3.32, 3.47, 1.12, 0.66], [3.32, 3.47, 1.12, 0.92], iron, 0.0, true)
	block([3.40, 3.50, 0.22, 0.92], [3.40, 3.48, 0.22, 1.04], DARK)                    # the winch
	# the cab
	var low := block([0.95, 2.62, 1.02, 1.02], [0.95, 2.62, 1.04, 1.66], PAINT)
	for f: Array in [low[1], low[3]]:
		var r: bool = f == low[1]
		for u: float in [0.30, 0.86]: pane(f, u if r else 1.0 - u - 0.012, u + 0.012 if r else 1.0 - u, 0.0, 1.0, DARK)
		pane(f, 0.74 if r else 0.18, 0.82 if r else 0.26, 0.80, 0.86, DARK, 0.03)       # the doors' handles
	var top := block([0.97, 2.60, 1.04, 1.66], [1.05, 2.36, 0.94, 2.46], PAINT)
	pane(top[0], 0.05, 0.485, 0.10, 0.90, GLASS)
	pane(top[0], 0.515, 0.95, 0.10, 0.90, GLASS)
	pane(top[1], 0.12, 0.84, 0.12, 0.88, GLASS)
	pane(top[3], 0.16, 0.88, 0.12, 0.88, GLASS)
	pane(top[2], 0.20, 0.80, 0.25, 0.85, GLASS)
	block([1.02, 2.40, 0.96, 2.46], [1.08, 2.32, 0.90, 2.54], ROOF)
	for s: float in [1.0, -1.0]:
		block([2.40, 2.47, 0.10, 1.80], [2.40, 2.47, 0.10, 2.16], DARK, 1.20 * s)      # the mirrors
		block([1.18, 1.34, 0.08, 2.54], [1.20, 1.32, 0.06, 2.68], AMBER, 0.72 * s)      # the beacons
	block([1.52, 1.98, 0.23, 2.54], [1.56, 1.94, 0.19, 2.62], iron)                    # its eyes
	for i in 12:
		var p := func(t: float, z: float) -> Vector3: return Vector3(1.75 + cos(t) * 0.14, sin(t) * 0.14, z)
		mid = Vector3(1.75, 0, 2.7)
		quad(p.call(TAU * i / 12, 2.62), p.call(TAU * (i + 1) / 12, 2.62), p.call(TAU * (i + 1) / 12, 2.80), p.call(TAU * i / 12, 2.80), DARK)
		mid = Vector3(1.75, 0, 2.5)
		quad(Vector3(1.75, 0, 2.80), p.call(TAU * i / 12, 2.80), p.call(TAU * (i + 0.5) / 12, 2.80), p.call(TAU * (i + 1) / 12, 2.80), STEEL)
	# the bed: planks, sides that fold down, a rail behind the cab
	block([-3.40, 0.82, 1.12, FLOOR - 0.16], [-3.40, 0.82, 1.12, FLOOR - 0.03], DARK, 0.0, true)
	for i in 8:
		block([-3.36, 0.78, 0.125, FLOOR - 0.03], [-3.36, 0.78, 0.125, FLOOR], WOOD.lightened(0.05 * (i * 5 % 3)), -0.98 + i * 0.28)
	for s: float in [1.0, -1.0]:
		block([-3.40, 0.82, 0.03, FLOOR - 0.06], [-3.40, 0.82, 0.03, FLOOR + 0.42], PAINT, 1.10 * s)
		for x: float in [-3.36, -1.98, -0.60, 0.78]:
			block([x - 0.04, x + 0.04, 0.025, FLOOR - 0.10], [x - 0.04, x + 0.04, 0.025, FLOOR + 0.45], DARK, 1.14 * s)
		block([-3.45, -3.40, 0.13, FLOOR - 0.30], [-3.45, -3.40, 0.13, FLOOR - 0.17], Color(0.45, 0.03, 0.02, 0.2), 0.90 * s)
		block([0.76, 0.82, 0.03, FLOOR], [0.76, 0.82, 0.03, FLOOR + 1.02], DARK, 1.06 * s)
	block([-3.43, -3.37, 1.10, FLOOR - 0.06], [-3.43, -3.37, 1.10, FLOOR + 0.42], PAINT)
	block([0.76, 0.82, 1.10, FLOOR - 0.06], [0.76, 0.82, 1.10, FLOOR + 0.46], PAINT)
	for z: float in [0.70, 0.98]: block([0.77, 0.81, 1.08, FLOOR + z], [0.77, 0.81, 1.08, FLOOR + z + 0.05], DARK)
	return st.commit()


## what is on the bed (LOADS)
func freight(kind: int) -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := FLOOR
	if kind == 1:                                                                      # crates, parcels, sacks, water
		for c: Array in [[-0.35, 0.55, 0.42, 0.62, 0.52, 0], [-0.40, 0.50, 0.40, -0.55, 0.72, 1], [-1.45, -0.60, 0.40, 0.60, 0.80, 1], [-2.40, -1.62, 0.36, -0.60, 0.50, 0]]:
			var col := WOOD.lightened(0.14 if c[5] else 0.06)
			var b := block([c[0], c[1], c[2], z], [c[0], c[1], c[2], z + c[4]], col, c[3])
			for f: Array in b:
				for v: float in [0.0, 0.42, 0.84]: pane(f, 0.0, 1.0, v, v + 0.12, col.darkened(0.35))
			for k in 3: block([c[0] + 0.1 + k * 0.3, c[0] + 0.16 + k * 0.3, c[2] - 0.01, z + c[4]], [c[0] + 0.1 + k * 0.3, c[0] + 0.16 + k * 0.3, c[2] - 0.01, z + c[4] + 0.02], col.darkened(0.3), c[3])
		parcel(-1.45, -0.85, 0.28, z, z + 0.46, -0.62)
		parcel(-1.32, -0.92, 0.20, z + 0.46, z + 0.76, -0.62, Color(0.56, 0.42, 0.26, 1))
		parcel(-0.25, 0.30, 0.25, z + 0.52, z + 0.86, 0.60)
		parcel(-2.35, -1.80, 0.26, z + 0.50, z + 0.80, -0.58, Color(0.38, 0.27, 0.16, 1))
		for i in 3:                                                                    # sacks of flour, of seed
			for j in 2: block([-2.42 + j * 0.42, -2.04 + j * 0.42, 0.30, z + i * 0.17], [-2.38 + j * 0.42, -2.08 + j * 0.42, 0.25, z + 0.16 + i * 0.17], Color(0.72, 0.66, 0.52, 1).darkened(0.07 * ((i + j) % 3)), 0.62)
		for i in 6: block([-3.24 + (i % 2) * 0.34, -2.96 + (i % 2) * 0.34, 0.14, z], [-3.24 + (i % 2) * 0.34, -2.96 + (i % 2) * 0.34, 0.12, z + 0.44], Color(0.16, 0.33, 0.48, 1), -0.10 - 0.36 * (i / 2))
		block([-3.24, -2.70, 0.40, z], [-3.20, -2.74, 0.34, z + 0.40], Color(0.17, 0.21, 0.13, 1), 0.60)      # a tarpaulin
	elif kind == 2:                                                                    # planks, bricks, cement, sheets for a roof
		for i in 7:
			for j in 5: block([-3.28 + 0.03 * ((i + j) % 3), 0.62 - 0.05 * (j % 2), 0.075, z + i * 0.085], [-3.28 + 0.03 * ((i + j) % 3), 0.62 - 0.05 * (j % 2), 0.075, z + 0.07 + i * 0.085], Color(0.62, 0.45, 0.25, 1).darkened(0.10 * ((i * 2 + j) % 3)), 0.32 + j * 0.165)
		for x: float in [-2.6, -0.4]: block([x, x + 0.07, 0.42, z], [x, x + 0.07, 0.42, z + 0.63], DARK, 0.65)
		for p: float in [-0.42, -1.50]:                                                # pallets of bricks
			block([p, p + 0.95, 0.50, z], [p, p + 0.95, 0.50, z + 0.10], WOOD)
			for k in 5:
				var b := block([p + 0.04, p + 0.91, 0.46, z + 0.10 + k * 0.11], [p + 0.04, p + 0.91, 0.46, z + 0.20 + k * 0.11], Color(0.52, 0.20, 0.11, 1).darkened(0.08 * (k % 2)), -0.56)
				for f: Array in b:
					for u in 4: pane(f, 0.12 + u * 0.24 + 0.08 * (k % 2), 0.135 + u * 0.24 + 0.08 * (k % 2), 0.0, 1.0, Color(0.25, 0.11, 0.07, 1))
			for u in 3: block([p + 0.24 + u * 0.23, p + 0.255 + u * 0.23, 0.46, z + 0.64], [p + 0.24 + u * 0.23, p + 0.255 + u * 0.23, 0.46, z + 0.645], Color(0.25, 0.11, 0.07, 1), -0.56)
		for i in 6:                                                                    # cement
			for j in 2: block([-3.26 + j * 0.62, -2.68 + j * 0.62, 0.42, z + i * 0.13], [-3.22 + j * 0.62, -2.72 + j * 0.62, 0.38, z + 0.12 + i * 0.13], Color(0.58, 0.58, 0.55, 1).darkened(0.08 * ((i + j) % 2)), -0.58)
	return st.commit()


func wheel() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		mid = Vector3.ZERO
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		var w := Vector3(0, T_WIDE, 0)
		var r := T_R if i % 2 == 0 else T_R - 0.035
		quad(a * r - w, b * r - w, b * r + w, a * r + w, DARK if i % 2 == 0 else DARK.darkened(0.5))
		for s: float in [1.0, -1.0]:
			quad(w * s, a * r + w * s, (a + b).normalized() * r + w * s, b * r + w * s, DARK)
			var hub := ROOF if i % 6 < 4 else ROOF.darkened(0.55)
			quad(w * s * 1.05, a * 0.30 + w * s * 1.05, (a + b).normalized() * 0.30 + w * s * 1.05, b * 0.30 + w * s * 1.05, hub)
			quad(w * s * 1.15, a * 0.11 + w * s * 1.15, (a + b).normalized() * 0.11 + w * s * 1.15, b * 0.11 + w * s * 1.15, DARK)
	return st.commit()
