extends RefCounted
## The car, built in code: an old saloon, everything they own on its roof. x forward, y left, z up here (metres); the
## vertices' alpha says what a face is (car.gdshader).

const PAINT := Color(1, 1, 1, 0.8)
const GLASS := Color(0, 0, 0, 0.5)
const DARK := Color(0.035, 0.035, 0.04, 1)
const STEEL := Color(0.55, 0.56, 0.58, 1)
const WHEEL_R := 0.30
const AXLE_F := 1.30
const AXLE_R := -1.14

var st := SurfaceTool.new()
var mid := Vector3.ZERO


static func g(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.dot((a + b + c + d) * 0.25 - mid) < 0.0:
		n = -n
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_normal(g(n))
		st.add_vertex(g(v))


## a block between two level rectangles: [back x, front x, half width, z] below and above
func block(lo: Array, hi: Array, col: Color, y := 0.0, bottom := false) -> Array:
	mid = Vector3((lo[0] + lo[1]) * 0.5, y, (lo[3] + hi[3]) * 0.5)
	var p := []
	for r: Array in [lo, hi]:
		p.append([Vector3(r[1], y + r[2], r[3]), Vector3(r[1], y - r[2], r[3]), Vector3(r[0], y - r[2], r[3]),
			Vector3(r[0], y + r[2], r[3])])
	var faces := []
	for i in 4:                              # front, right, back, left
		var j := (i + 1) % 4
		faces.append([p[0][i], p[0][j], p[1][j], p[1][i]])
		quad(p[0][i], p[0][j], p[1][j], p[1][i], col)
	quad(p[1][0], p[1][1], p[1][2], p[1][3], col)
	if bottom:
		quad(p[0][0], p[0][1], p[0][2], p[0][3], col)
	return faces


## a pane on a block's face: from u0 to u1 along it, v0 to v1 up it
func pane(f: Array, u0: float, u1: float, v0: float, v1: float, col: Color, off := 0.012) -> void:
	var at := func(u: float, v: float) -> Vector3:
		return (f[0] as Vector3).lerp(f[1], u).lerp((f[3] as Vector3).lerp(f[2], u), v)
	var a: Vector3 = at.call(u0, v0)
	var b: Vector3 = at.call(u1, v0)
	var c: Vector3 = at.call(u1, v1)
	var d: Vector3 = at.call(u0, v1)
	var n := (b - a).cross(d - a).normalized()
	if n.dot((a + c) * 0.5 - mid) < 0.0:
		n = -n
	quad(a + n * off, b + n * off, c + n * off, d + n * off, col)


func body() -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	block([-2.05, 2.05, 0.72, 0.17], [-2.1, 2.1, 0.78, 0.32], DARK, 0.0, true)
	var low := block([-2.12, 2.12, 0.79, 0.30], [-2.15, 2.16, 0.82, 0.62], PAINT)
	for x: float in [AXLE_F, AXLE_R]:        # the wheel arches
		for s: float in [1.0, -1.0]:
			mid = Vector3(x, 0, 0.3)
			for i in 8:
				var a0 := PI * i / 8.0
				var a1 := PI * (i + 1) / 8.0
				var c := Vector3(x, 0.823 * s, 0.28)
				quad(c, c + Vector3(cos(a0), 0, sin(a0)) * 0.37, c + Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)) * 0.375,
					c + Vector3(cos(a1), 0, sin(a1)) * 0.37, DARK)
	mid = Vector3(0, 0, 0.45)
	pane(low[0], 0.04, 0.96, 0.42, 0.9, DARK)                                      # the grille, its lights
	pane(low[0], 0.05, 0.22, 0.45, 0.88, Color(0.95, 0.93, 0.82, 1), 0.02)
	pane(low[0], 0.78, 0.95, 0.45, 0.88, Color(0.95, 0.93, 0.82, 1), 0.02)
	pane(low[2], 0.04, 0.24, 0.45, 0.92, Color(0.45, 0.03, 0.02, 0.2), 0.02)
	pane(low[2], 0.76, 0.96, 0.45, 0.92, Color(0.45, 0.03, 0.02, 0.2), 0.02)
	pane(low[2], 0.37, 0.63, 0.35, 0.68, Color(0.85, 0.85, 0.82, 1), 0.02)
	block([2.12, 2.24, 0.80, 0.33], [2.12, 2.22, 0.80, 0.44], STEEL, 0.0, true)    # the bumpers
	block([-2.24, -2.12, 0.80, 0.33], [-2.22, -2.12, 0.80, 0.44], STEEL, 0.0, true)
	var up := block([-2.15, 2.16, 0.82, 0.62], [-2.08, 2.04, 0.755, 0.86], PAINT)
	for u: float in [0.30, 0.52]:                                                  # the doors' edges
		pane(up[1], u, u + 0.004, 0.0, 1.0, DARK)
		pane(up[3], 1.0 - u - 0.004, 1.0 - u, 0.0, 1.0, DARK)
	var cab := block([-1.32, 0.82, 0.735, 0.86], [-0.92, 0.20, 0.60, 1.37], PAINT)
	pane(cab[0], 0.05, 0.95, 0.08, 0.93, GLASS)
	pane(cab[2], 0.06, 0.94, 0.12, 0.90, GLASS)
	for f: Array in [cab[1], cab[3]]:
		pane(f, 0.07, 0.465, 0.12, 0.90, GLASS)
		pane(f, 0.505, 0.90, 0.12, 0.90, GLASS)
	block([-0.92, 0.20, 0.60, 1.37], [-0.86, 0.13, 0.55, 1.41], PAINT)
	for s: float in [1.0, -1.0]:                                                   # the mirrors
		block([0.50, 0.58, 0.07, 0.90], [0.50, 0.58, 0.07, 1.00], DARK, 0.83 * s)
	for x: float in [-0.70, 0.0]:                                                  # the rack and what is on it
		block([x - 0.02, x + 0.02, 0.60, 1.43], [x - 0.02, x + 0.02, 0.60, 1.47], STEEL)
	block([-0.62, 0.02, 0.20, 1.47], [-0.61, 0.01, 0.19, 1.67], Color(0.23, 0.12, 0.06, 1), 0.28)
	block([-0.80, -0.22, 0.17, 1.47], [-0.79, -0.23, 0.16, 1.62], Color(0.10, 0.17, 0.20, 1), -0.16)
	block([-0.12, 0.10, 0.24, 1.47], [-0.08, 0.06, 0.22, 1.62], Color(0.42, 0.36, 0.24, 1), -0.24)
	block([-0.34, -0.31, 0.50, 1.47], [-0.34, -0.31, 0.42, 1.69], Color(0.03, 0.03, 0.03, 1))
	return st.commit()


func wheel() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	mid = Vector3.ZERO
	var n := 16
	for i in n:
		var a := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var b := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		var w := Vector3(0, 0.085, 0)
		quad(a * WHEEL_R - w, b * WHEEL_R - w, b * WHEEL_R + w, a * WHEEL_R + w, DARK)
		for s: float in [1.0, -1.0]:
			quad(w * s, a * WHEEL_R + w * s, (a + b).normalized() * WHEEL_R + w * s, b * WHEEL_R + w * s, DARK)
			var hub := STEEL if i % 4 < 2 else STEEL.darkened(0.35)
			quad(w * s * 1.12, a * 0.17 + w * s * 1.12, (a + b).normalized() * 0.17 + w * s * 1.12, b * 0.17 + w * s * 1.12, hub)
	return st.commit()
