extends RefCounted
## The motor glider's shape (the one of godot/scripts/cockpit.gd, 15 m, white, its tips red), and its shadow's.
## Its own frame: x right, y up, z back.

static func body() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.97, 0.97, 0.96)
	var red := Color(0.86, 0.13, 0.08)
	var glass := Color(0.10, 0.15, 0.22)
	var rows := [[-3.0, 0.03, 0.03, 0.02], [-2.85, 0.17, 0.19, 0.02], [-2.55, 0.29, 0.33, 0.03], [-2.0, 0.36, 0.43, 0.05],
		[-1.3, 0.38, 0.46, 0.07], [-0.5, 0.36, 0.43, 0.07], [0.3, 0.29, 0.36, 0.07], [1.3, 0.19, 0.25, 0.09],
		[2.6, 0.12, 0.16, 0.13], [3.8, 0.08, 0.11, 0.16], [4.5, 0.05, 0.07, 0.17], [4.62, 0.02, 0.03, 0.17]]
	var cols := [red, red]
	for k in rows.size() - 3:
		cols.append(white)
	_loft(st, _ellipses(rows, 14), cols, true)
	_loft(st, _ellipses([[-2.35, 0.03, 0.03, 0.40], [-2.05, 0.22, 0.17, 0.43], [-1.55, 0.30, 0.23, 0.45],
		[-0.95, 0.28, 0.21, 0.44], [-0.45, 0.10, 0.08, 0.44]], 14), [glass, glass, glass, glass], true)
	for side: float in [-1.0, 1.0]:
		var rings := []
		for w: Array in [[0.25, -0.55, 1.05, 0.15], [3.6, -0.5, 0.85, 0.11], [6.3, -0.4, 0.6, 0.08], [7.5, -0.33, 0.42, 0.05]]:
			rings.append(_section(Vector3(side * w[0], 0.30 + w[0] * 0.052, w[1]), w[2], w[3], false))
		_loft(st, rings, [white, white, red], false)
	var tail := []
	for w: Array in [[-1.5, 4.12, 0.38, 0.04], [0.0, 3.95, 0.6, 0.07], [1.5, 4.12, 0.38, 0.04]]:
		tail.append(_section(Vector3(w[0], 1.45, w[1]), w[2], w[3], false))
	_loft(st, tail, [white, white], false)
	var fin := []
	for w: Array in [[0.1, 3.3, 1.25, 0.09], [1.15, 3.82, 0.72, 0.06], [1.45, 3.95, 0.62, 0.05]]:
		fin.append(_section(Vector3(0.0, w[0], w[1]), w[2], w[3], true))
	_loft(st, fin, [white, red], false)
	return st.commit()


static func shade() -> ArrayMesh:            # flat, no piece over another (each darkens once)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in [
			[Vector2(0.36, -0.55), Vector2(7.5, -0.33), Vector2(7.5, 0.09), Vector2(0.36, 0.5)],
			[Vector2(-7.5, -0.33), Vector2(-0.36, -0.55), Vector2(-0.36, 0.5), Vector2(-7.5, 0.09)],
			[Vector2(-0.12, -3.0), Vector2(0.12, -3.0), Vector2(0.36, -2.0), Vector2(-0.36, -2.0)],
			[Vector2(-0.36, -2.0), Vector2(0.36, -2.0), Vector2(0.36, 0.5), Vector2(-0.36, 0.5)],
			[Vector2(-0.36, 0.5), Vector2(0.36, 0.5), Vector2(0.09, 3.9), Vector2(-0.09, 3.9)],
			[Vector2(-1.5, 3.95), Vector2(1.5, 3.95), Vector2(1.5, 4.5), Vector2(-1.5, 4.5)]]:
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(Vector3(q[i].x, 0.0, q[i].y))
	return st.commit()


static func _ellipses(rows: Array, n: int) -> Array:
	var out := []
	for r: Array in rows:
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU * i / n
			ring.append(Vector3(r[1] * cos(a), r[3] + r[2] * sin(a), r[0]))
		out.append(ring)
	return out


static func _section(le: Vector3, chord: float, thick: float, upright: bool) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.1, 0.55), Vector2(0.35, 0.7), Vector2(1, 0), Vector2(0.35, -0.3), Vector2(0.1, -0.25)]:
		var across := p.y * thick
		ring.append(le + (Vector3(across * 0.6, 0, p.x * chord) if upright else Vector3(0, across, p.x * chord)))
	return ring


static func _loft(st: SurfaceTool, rings: Array, cols: Array, smooth: bool) -> void:
	var n: int = rings[0].size()
	var mids: Array[Vector3] = []
	for r: PackedVector3Array in rings:
		var m := Vector3.ZERO
		for q in r:
			m += q
		mids.append(m / n)
	for k in rings.size() - 1:
		for i in n:
			var j := (i + 1) % n
			for t: Array in [[rings[k][i], rings[k][j], rings[k + 1][j]], [rings[k][i], rings[k + 1][j], rings[k + 1][i]]]:
				_tri(st, t, cols[k], (mids[k] + mids[k + 1]) * 0.5, smooth)
	for e: int in [0, rings.size() - 1]:
		for i in n:
			_tri(st, [mids[e], rings[e][i], rings[e][(i + 1) % n]], cols[mini(e, cols.size() - 1)], mids[1 if e == 0 else e - 1], false)


static func _tri(st: SurfaceTool, t: Array, col: Color, inside: Vector3, smooth: bool) -> void:
	var a: Vector3 = t[0]
	var b: Vector3 = t[1]
	var c: Vector3 = t[2]
	var nrm := (c - a).cross(b - a)
	if nrm.length_squared() < 1e-14:
		return
	if nrm.dot((a + b + c) / 3.0 - inside) < 0.0:
		var s := b
		b = c
		c = s
		nrm = -nrm
	for q: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_normal(Vector3(q.x - inside.x, q.y - inside.y, 0.0).normalized() if smooth else nrm.normalized())
		st.add_vertex(q)
