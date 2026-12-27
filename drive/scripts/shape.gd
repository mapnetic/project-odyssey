extends RefCounted
## Flat-faced things built in code, for both views at once: coloured faces for the picture from above (car.gdshader) and
## the same faces with their distances to the edges for the LiDAR (lidar_solid.gdshader). Local metres: x, y, z up.

var st := SurfaceTool.new()
var v := PackedVector3Array()
var e1 := PackedVector2Array()
var e2 := PackedVector2Array()
var vc := PackedColorArray()               # (the painted view from the seat has the same faces, in their colours)
var any := false


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


static func g(p: Vector3) -> Vector3:
	return Vector3(p.x, p.z, -p.y)


## a face; on: 1 the picture, 2 the LiDAR, 3 both; kind: lidar_solid.gdshader's (7: something to search)
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind := 4, mid := Vector3(0, 0, -1e4), on := 3) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.dot((a + b + c + d) * 0.25 - mid) < 0.0:
		n = -n
	if on & 1:
		any = true
		for p: Vector3 in [a, b, c, a, c, d]:
			st.set_color(Color(col.linear_to_srgb(), col.a))         # (they come to the shader as if on a screen)
			st.set_normal(g(n))
			st.add_vertex(g(p))
	if on & 2:
		for t: Array in [[a, b, c, true, false], [a, c, d, false, true]]:
			var area: float = ((t[1] - t[0]) as Vector3).cross(t[2] - t[0]).length()
			var h0 := area / maxf((t[1] as Vector3).distance_to(t[2]), 1e-4)
			var h2 := area / maxf((t[0] as Vector3).distance_to(t[1]), 1e-4)
			var h1 := area / maxf((t[0] as Vector3).distance_to(t[2]), 1e-4)
			for i in 3:                            # to the edges 1-2 (real), 0-1, 0-2 (one of them the diagonal)
				v.append(g(t[i]))
				vc.append(col)
				e1.append(Vector2(h0 if i == 0 else 0.0, (h2 if i == 2 else 0.0) if t[3] else 99.0))
				e2.append(Vector2((h1 if i == 1 else 0.0) if t[4] else 99.0, kind))


## between two level rectangles, as car_mesh.gd's: [x0, x1, half width, z] below and above, y their middle
func block(lo: Array, hi: Array, col: Color, kind := 4, y := 0.0, bottom := false, on := 3) -> void:
	var mid := Vector3((lo[0] + lo[1]) * 0.5, y, (lo[3] + hi[3]) * 0.5)
	var p := []
	for r: Array in [lo, hi]:
		p.append([Vector3(r[1], y + r[2], r[3]), Vector3(r[1], y - r[2], r[3]), Vector3(r[0], y - r[2], r[3]), Vector3(r[0], y + r[2], r[3])])
	for i in 4:
		var j := (i + 1) % 4
		quad(p[0][i], p[0][j], p[1][j], p[1][i], col, kind, mid, on)
	quad(p[1][0], p[1][1], p[1][2], p[1][3], col, kind, mid, on)
	if bottom:
		quad(p[0][0], p[0][1], p[0][2], p[0][3], col, kind, mid, on)


func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, kind := 4, on := 3) -> void:
	var h := (y1 - y0) * 0.5
	block([x0, x1, h, z0], [x0, x1, h, z1], col, kind, (y0 + y1) * 0.5, false, on)


func flat(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, kind := 4, on := 3) -> void:
	quad(Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z), col, kind, Vector3(0, 0, -1e4), on)


## the meshes, under one node; scan: the LiDAR's material (null: not seen by it)
func node(seen: Material, scan: Material) -> Node3D:
	var n := Node3D.new()
	if any and seen:
		var a := MeshInstance3D.new()
		a.mesh = st.commit()
		a.material_override = seen
		n.add_child(a)
	if v.size() and scan:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = e1
		arr[Mesh.ARRAY_COLOR] = vc
		arr[Mesh.ARRAY_TEX_UV2] = e2
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var b := MeshInstance3D.new()
		b.mesh = m
		b.material_override = scan
		b.layers = 2
		b.name = "scan"
		n.add_child(b)
	return n
