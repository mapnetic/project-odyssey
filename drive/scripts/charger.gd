extends Node3D
## Where the car charges: the old petrol station's yard, its pumps gone; panels on the kiosk's roof and behind it, two bays
## with a plate in the ground. Stand on a plate: it charges, no cable, nobody needed (Adrian, 29 Dec 2026: "go electric").
## A model of ours on the picture, as station.gd; its axes: x along the road, +y toward it.

const Shape := preload("res://scripts/shape.gd")
const WHITE := Color(0.60, 0.59, 0.55)
const BLUE := Color(0.035, 0.16, 0.30)
const DARK := Color(0.05, 0.05, 0.055)
const PANEL := Color(0.018, 0.035, 0.085)
const LIT := Color(0.20, 0.95, 0.55)
const BAYS := [Vector2(-0.6, 3.6), Vector2(5.0, 3.6)]
const RATE := 0.7                        # kWh a second
const LOW := 0.30                        # under it the way here is shown

var g: Node
var mid := Vector2.ZERO
var ang := 0.0
var bay := -1                            # the one the car stands on
var told := false
var plates := []                         # each bay's plate: its material
var shape := Shape.new()
var scan: Node3D = null


func to_place(p: Vector2) -> Vector2:
	return p.rotated(ang) + mid


func open(game: Node, d: Dictionary) -> void:
	g = game
	mid = Vector2(d.at[0], d.at[1])
	ang = d.angle
	position = g._w(mid, d.z)
	rotation.y = ang
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := shape
	var up := func(x: float, y: float) -> Vector3:
		return Vector3(x, y, g.place.z_at(to_place(Vector2(x, y))) - d.z + 0.04)
	var lay := func(x0: float, x1: float, y0: float, y1: float, h: float, c: Color, on := 1) -> void:
		var z := Vector3(0, 0, h)
		s.quad(up.call(x0, y0) + z, up.call(x1, y0) + z, up.call(x1, y1) + z, up.call(x0, y1) + z, c, 4, Vector3(0, 0, -1e4), on)
	for i in 8:                                               # the yard's slabs
		for j in 7:
			var x := -8.0 + i * 2.0
			var y := -5.5 + j * 2.0
			lay.call(x + 0.02, x + 1.98, y + 0.02, y + 1.98, 0.0, Color(0.30, 0.295, 0.28).darkened(rng.randf() * 0.16), 3)
			lay.call(x, x + 2, y, y + 2, -0.01, Color(0.13, 0.15, 0.08))
	lay.call(-7.2, -2.4, -5.0, -1.6, 0.012, Color(0.13, 0.13, 0.13))
	# the kiosk, panels on its roof
	s.box(-7.0, -2.6, -4.8, -1.8, -0.2, 2.6, WHITE, 0)
	s.box(-7.02, -2.58, -4.82, -1.78, -0.2, 0.7, BLUE, 4, 1)
	s.box(-7.4, -2.2, -5.2, -1.1, 2.6, 2.82, Color(0.33, 0.32, 0.30), 1)
	for m: Array in [[-1.785, -6.5, -4.6, 0.9, 2.1, 2, Color(0.05, 0.08, 0.10, 0.5)], [-1.785, -4.0, -3.05, 0.0, 2.05, 3, Color(0.16, 0.09, 0.05)]]:
		s.quad(Vector3(m[1], m[0], m[3]), Vector3(m[2], m[0], m[3]), Vector3(m[2], m[0], m[4]), Vector3(m[1], m[0], m[4]), m[6], m[5], Vector3(-4.8, -3.3, 1.2))
	_panels(s, -7.2, 4, 2, -5.0, 2.95, 0.5)
	# more of them on the ground, to the south
	_panels(s, -0.6, 7, 1, -4.4, 0.55, 0.95)
	# the bays: white lines, the plate; a post with a lamp between them
	for b: Vector2 in BAYS:
		for y: float in [-1.35, 1.27]: lay.call(b.x - 2.5, b.x + 2.5, b.y + y, b.y + y + 0.08, 0.010, Color(0.62, 0.62, 0.58))
		lay.call(b.x - 0.95, b.x + 0.95, b.y - 0.75, b.y + 0.75, 0.012, DARK)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = LIT.darkened(0.55)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		plates.append(m)
		var st := SurfaceTool.new()                             # (a bolt)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t: Array in [[Vector2(0.16, 0.60), Vector2(-0.34, -0.08), Vector2(0.06, -0.02)], [Vector2(-0.16, -0.60), Vector2(0.34, 0.08), Vector2(-0.06, 0.02)]]:
			for q: Vector2 in t: st.add_vertex(Shape.g(up.call(b.x + q.x, b.y + q.y) + Vector3(0, 0, 0.03)))
		var i := MeshInstance3D.new()
		i.mesh = st.commit()
		i.material_override = m
		i.layers = 3
		add_child(i)
		s.box(b.x - 0.16, b.x + 0.16, 1.45, 1.70, -0.2, 1.45, WHITE, 7)
		s.box(b.x - 0.17, b.x + 0.17, 1.44, 1.71, 1.15, 1.38, BLUE, 4)
	# the sign on its post, by the road
	s.box(-6.9, -6.78, 4.7, 4.82, -0.3, 4.4, WHITE)
	s.box(-8.1, -5.6, 4.70, 4.82, 3.6, 4.5, BLUE)
	for m: float in [-1.0, 1.0]:
		var t := Label3D.new()
		t.text = "ÎNCĂRCARE"
		t.font_size = 96
		t.pixel_size = 0.0043
		t.outline_size = 0
		t.modulate = Color(0.98, 0.98, 0.95)
		t.render_priority = 2
		t.layers = 3
		t.position = Shape.g(Vector3(-6.85, 4.76 + 0.10 * m, 4.05))
		if m > 0: t.rotation.y = PI
		add_child(t)
	add_child(s.node(g.car_mat, null))
	for r: Array in [[Vector2(-4.8, -3.3), Vector2(2.2, 1.5)], [Vector2(3.6, -3.5), Vector2(4.2, 0.9)], [Vector2(BAYS[0].x, 1.57), Vector2(0.17, 0.13)],
			[Vector2(BAYS[1].x, 1.57), Vector2(0.17, 0.13)], [Vector2(-6.84, 4.76), Vector2(0.1, 0.1)]]:
		g.place.extra.append([to_place(r[0]), r[1], ang])
	g.drone.over.draw.connect(_draw_over)


## rows of them, leaning south
func _panels(s: Shape, x0: float, n: int, rows: int, y0: float, z0: float, rise: float) -> void:
	for j in rows:
		for i in n:
			var x := x0 + i * 1.18
			var y := y0 + j * 1.85
			var a := [Vector3(x, y, z0), Vector3(x + 1.1, y, z0), Vector3(x + 1.1, y + 1.65, z0 + rise), Vector3(x, y + 1.65, z0 + rise)]
			s.quad(a[0], a[1], a[2], a[3], Color(0.40, 0.41, 0.42), 4)
			var up_ := Vector3(0, -0.006, 0.02)
			for k: float in [0.0, 0.5]:                             # (two halves in a frame)
				var p0: Vector3 = a[0].lerp(a[3], k + 0.025) + up_
				var p1: Vector3 = a[1].lerp(a[2], k + 0.025) + up_
				var p2: Vector3 = a[1].lerp(a[2], k + 0.475) + up_
				var p3: Vector3 = a[0].lerp(a[3], k + 0.475) + up_
				s.quad(p0.lerp(p1, 0.04), p1.lerp(p0, 0.04), p2.lerp(p3, 0.04), p3.lerp(p2, 0.04), PANEL, 2, Vector3(0, 0, -1e4), 1)
			s.box(x + 0.5, x + 0.58, y + 1.45, y + 1.52, z0 - 0.6, z0 + rise * 0.9, Color(0.20, 0.20, 0.21))


func live(dt: float) -> void:
	visible = g.archive == null or g.archive.seen(mid + Vector2(0, 3).rotated(ang)) > 0.5 or (g.lidar != null and g.lidar.visible)      # (the archive does not know it)
	if scan == null and g.lidar:                              # (the LiDAR is made ready when first asked for)
		scan = shape.node(null, g.lidar.scan_plain)
		add_child(scan)
	var m: RefCounted = g.motor
	var on := -1
	for i in BAYS.size():
		var p: Vector2 = (g.pos - mid).rotated(-ang) - BAYS[i]
		if absf(p.x) < 1.1 and absf(p.y) < 0.85: on = i
	var full: bool = m.charge >= m.CELLS - 0.01
	m.charging = on >= 0 and g.vel.length() < 0.3 and not full
	if g.drone.out(): m.charge = maxf(0.0, m.charge - 0.008 * dt)      # (the drone lives on it too)
	if m.charging: m.charge = minf(m.CELLS, m.charge + RATE * dt)
	if on != bay or (full and not told):
		if on >= 0 and full: told = true
		elif on < 0: told = false
		if on >= 0: g.crew.me.say("The battery is full." if full else "On the plate. Stand still and it charges.")
	bay = on
	for i in plates.size():
		plates[i].albedo_color = LIT * (0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.005)) if m.charging and i == bay else LIT.darkened(0.55)


## the battery low: where to
func _draw_over() -> void:
	var m: RefCounted = g.motor
	if m.charge > m.CELLS * LOW or g.drone.out() or (g.lidar and g.lidar.visible) or bay >= 0: return
	var over: Control = g.drone.over
	var sz := over.size
	var c := sz / 2
	var a: Vector2 = g.cam.unproject_position(g._w(mid, g.place.z_at(mid) + 0.5))
	var d := a - c
	var q := a
	if a.x < 60 or a.y < 60 or a.x > sz.x - 60 or a.y > sz.y - 60:
		d = d.normalized()
		q = c + d * minf((c.x - 60.0) / maxf(absf(d.x), 0.001), (c.y - 60.0) / maxf(absf(d.y), 0.001))
		if q.x > sz.x - 520 and q.y > sz.y - 230: q.y = sz.y - 230      # (over the dashboard)
		var n := d.orthogonal()
		over.draw_colored_polygon(PackedVector2Array([q + d * 16, q - d * 8 + n * 11, q - d * 8 - n * 11]), LIT)
		q -= d * 40.0
	else: q.y -= 40.0
	var t := "Charging   %d m" % roundi(g.pos.distance_to(mid))
	var f := over.get_theme_default_font()
	q.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2
	over.draw_string_outline(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, Color(0, 0, 0, 0.6))
	over.draw_string(f, q, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, LIT)
