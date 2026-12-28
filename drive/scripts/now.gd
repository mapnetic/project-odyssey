extends Node3D
## What is there now and the map does not know (Adrian, 28 Dec 2026: "we can use the LiDAR cameras as lore, to be more immersive"): the map
## from above is a painting made before; a tree lies across the street, somebody stands in a yard, a van was left open. Only the fixed
## cameras (C) show them. What a camera has seen is drawn on the map in chalk. Things are in data/<place>/now.json

const Shape := preload("res://scripts/shape.gd")
const FAR := 45.0                        # m: a camera tells what it is no farther than this
const TELLS := {"tree": "A tree lies across the street. It is on the map now.", "person": "Somebody stands in the yard. The map is marked.",
	"van": "A van, its doors open, nobody in it. The map is marked."}
const NAMES := {"tree": "FALLEN TREE", "person": "SOMEBODY", "van": "VAN, OPEN"}

var g: Node
var all := []                            # {what, at, angle, known, seen, node, mark, z, ...}
var over := Control.new()
var told := false
var bodied := false                      # (their LiDAR shapes made)


func open(game: Node, dir: String) -> bool:
	g = game
	var js := FileAccess.get_file_as_string(dir + "/now.json")
	if js.is_empty():
		return false
	for t: Dictionary in JSON.parse_string(js):
		var a := Vector2(t.at[0], t.at[1])
		all.append({"what": t.what, "at": a, "home": a, "angle": t.get("angle", 0.0), "yard": int(t.get("yard", -1)), "known": false, "seen": 0.0,
			"node": null, "mark": null, "drawn": 0.0, "step": 0.0, "does": "waits", "since": 0.0})
		if t.what == "tree": g.place.extra.append([a, Vector2(4.6, 0.28), t.angle])
		if t.what == "van": g.place.extra.append([a, Vector2(2.4, 0.95), t.angle])
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.visible = false
	over.draw.connect(_draw_over)
	g.hud.add_child(over)
	return true


# --- as the LiDAR has them

func _bodies() -> void:
	bodied = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for t: Dictionary in all:
		var n := Node3D.new()
		add_child(n)
		t.node = n
		var s := Shape.new()
		var c := Color(0.3, 0.2, 0.1)
		match t.what:
			"tree":
				s.block([-4.6, 1.6, 0.26, 0.10], [-4.6, 1.6, 0.20, 0.58], c, 7)                  # the trunk, its roots, the crown
				for i in 6:
					var y := (i - 2.5) * 0.30
					s.block([-5.2, -4.5, 0.05, 0.05 + 0.18 * (i % 3)], [-5.2, -4.5, 0.05, 0.16 + 0.18 * (i % 3)], c, 7, y)
				for i in 9:
					var x := 0.6 + i * 0.42
					var a := Vector3(x, 0, 0.36)
					var b := a + Vector3(rng.randf_range(0.6, 1.5), (1.0 if i % 2 else -1.0) * rng.randf_range(0.7, 1.7), rng.randf_range(0.2, 1.3))
					var w := Vector3(0.05, 0.05, 0)
					s.quad(a - w, b - w * 0.4, b + w * 0.4, a + w, c, 7)
				n.add_child(s.node(null, g.lidar.scan))
				var pts := PackedVector3Array()
				while pts.size() < 1500:
					var q := Vector3(rng.randfn() * 1.25, rng.randfn() * 0.55, rng.randfn() * 1.05)
					pts.append(Vector3(3.0 + q.x, maxf(0.05, 0.85 + q.y), q.z))
				var m: MeshInstance3D = g.lidar._put(n, g.lidar._mesh(Mesh.PRIMITIVE_POINTS, {Mesh.ARRAY_VERTEX: pts}), g.lidar._mat("lidar_points"))
				m.name = "leaves"
			"van":
				s.block([-2.4, 1.55, 0.95, 0.35], [-2.4, 1.55, 0.90, 2.15], c, 7, 0.0, true)
				s.block([1.55, 2.45, 0.93, 0.35], [1.55, 2.35, 0.88, 1.10], c, 7)
				s.block([1.50, 2.05, 0.86, 1.10], [1.50, 1.62, 0.80, 2.00], c, 2)
				for x: float in [1.55, -1.45]:
					for y: float in [0.92, -0.92]:
						s.block([x - 0.25, x + 0.25, 0.09, 0.0], [x - 0.33, x + 0.33, 0.09, 0.34], c, 3, y)
						s.block([x - 0.33, x + 0.33, 0.09, 0.34], [x - 0.22, x + 0.22, 0.09, 0.66], c, 3, y)
				for y: float in [0.93, -0.93]:                                                  # the back doors, wide open
					var o := signf(y)
					s.quad(Vector3(-2.4, y, 0.45), Vector3(-2.75, y + o * 0.82, 0.45), Vector3(-2.75, y + o * 0.82, 2.05), Vector3(-2.4, y, 2.05), c, 7)
				s.quad(Vector3(-2.42, -0.82, 0.45), Vector3(-2.42, 0.82, 0.45), Vector3(-2.42, 0.82, 2.05), Vector3(-2.42, -0.82, 2.05), c, 2)
				n.add_child(s.node(null, g.lidar.scan))
			"person":
				s.block([-0.12, 0.12, 0.20, 0.84], [-0.13, 0.14, 0.23, 1.42], c, 7)
				s.block([-0.10, 0.11, 0.09, 1.49], [-0.09, 0.10, 0.08, 1.77], c, 7)
				for y: float in [0.28, -0.28]: s.block([-0.05, 0.05, 0.045, 0.78], [-0.06, 0.06, 0.05, 1.40], c, 7, y)
				n.add_child(s.node(null, g.lidar.scan))
				for y: float in [0.105, -0.105]:
					var l := Shape.new()
					l.block([-0.08, 0.14, 0.07, -0.86], [-0.09, 0.09, 0.085, 0.0], c, 7)
					var leg := l.node(null, g.lidar.scan)
					leg.position = Vector3(0, 0.86, -y)
					leg.name = "leg%d" % int(y > 0.0)
					n.add_child(leg)
		if t.known: _known_look(n)
		_put(t)


func _put(t: Dictionary) -> void:
	var a: float = t.angle
	if t.node: t.node.transform = Transform3D(Basis(Vector3.UP, a), g._w(t.at, g.place.z_at(t.at)))


func _known_look(n: Node) -> void:                           # no longer amber
	for c in n.find_children("scan", "", true, false): c.material_override = g.lidar.spent


# --- each frame

func live(dt: float) -> void:
	var on: bool = g.lidar != null and g.lidar.visible
	if g.lidar and not bodied: _bodies()
	if bodied: _parcels()
	for t: Dictionary in all:
		if t.what == "person": _person(t, dt)
		if t.known:
			if t.drawn < 1.0 and not on:                     # (drawn before one's eyes, back over the map)
				t.drawn = minf(1.0, t.drawn + dt / 1.6)
				t.mark.material_override.set_shader_parameter("drawn", t.drawn)
			continue
		if t.what != "person" and not told and _touched(t):
			told = true
			g.crew.me.say("Something stops the car. The map shows nothing here.   C: look through the camera.")
		t.seen = t.seen + dt if on and _sees(t) else 0.0
		if t.seen > 0.7: _know(t)
	over.size = g.get_viewport().get_visible_rect().size
	over.visible = on
	if on: over.queue_redraw()


func _touched(t: Dictionary) -> bool:
	var h := Vector2(4.6, 0.28) if t.what == "tree" else Vector2(2.4, 0.95)
	for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(1, 0), Vector2(-1, 1), Vector2(-1, -1), Vector2(-1, 0)]:
		var q: Vector2 = ((g.pos + (c * g.half).rotated(g.yaw)) as Vector2 - t.at).rotated(-t.angle).abs() - h
		if maxf(q.x, q.y) < 0.12: return true
	return false


func _mid(t: Dictionary) -> Vector3:
	return g._w(t.at, g.place.z_at(t.at) + (0.7 if t.what == "tree" else 1.1))


func _sees(t: Dictionary) -> bool:
	var c: Camera3D = g.lidar.cam
	var to := _mid(t)
	var from := c.global_position
	if from.distance_to(to) > FAR or not c.is_position_in_frustum(to):
		return false
	for i in range(1, 24):                                   # no house, no fence between
		var w := from.lerp(to, i / 24.0)
		var q := Vector2(w.x + g.org.x, g.org.y - w.z)
		if q.distance_to(t.at) > 1.5 and g.drone.top_at(q) + g.place.z_at(q) > w.y + g.org.z + 0.3: return false
	return true


func _know(t: Dictionary) -> void:
	t.known = true
	t.mark = _chalk(t)
	_known_look(t.node)
	g.crew.me.say(TELLS[t.what])


## it waits; the parcel let down and the drone gone, it comes and takes it: on the map the parcel is only no longer there
func _person(t: Dictionary, dt: float) -> void:
	var d: Node = g.drone
	var to: Vector2 = t.at
	match t.does:
		"waits":
			t.since = t.since + dt if t.yard >= 0 and d.yards[t.yard].done and (not d.out() or d.p.distance_to(t.at) > 14.0) else 0.0
			if t.since > 1.5: t.does = "comes"
		"comes":
			var k: Dictionary = {}
			for x: Dictionary in d.parcels:
				if x.i == t.yard: k = x
			if k.is_empty(): t.does = "goes"
			else:
				to = k.p
				if t.at.distance_to(to) < 0.6:
					k.node.queue_free()
					d.parcels.erase(k)
					t.does = "goes"
		"goes":
			to = t.home
			if t.at.distance_to(to) < 0.3: t.does = "stays"
	var way: Vector2 = to - t.at
	var walks: bool = way.length() > 0.2
	if walks:
		t.at += way.normalized() * 1.3 * dt
		t.angle = lerp_angle(t.angle, way.angle(), 1.0 - exp(-dt * 6.0))
		t.step += dt * 5.4
	else:                                                     # it looks at what hums there
		t.angle = lerp_angle(t.angle, ((d.p if d.out() else g.pos) - t.at).angle(), 1.0 - exp(-dt * 2.0))
	_put(t)
	if t.node:
		for i in 2: t.node.get_node("leg%d" % i).rotation.z = sin(t.step + PI * i) * (0.42 if walks else 0.0)


func _parcels() -> void:                                     # the cameras see those on the ground too
	for k: Dictionary in g.drone.parcels:
		if k.node.has_node("lidar"): continue
		var s := Shape.new()
		s.block([-0.24, 0.24, 0.19, 0.0], [-0.24, 0.24, 0.19, 0.27], Color(0.5, 0.35, 0.2), 4)
		var n := s.node(null, g.lidar.scan_plain)
		n.name = "lidar"
		n.position.y = 1.0                                   # (drone.gd's UP)
		k.node.add_child(n)


# --- on the map, in chalk

func _chalk(t: Dictionary) -> MeshInstance3D:
	var lines := []                                          # each: points in its own metres: along, across, up
	match t.what:
		"tree":
			lines = [[Vector3(-4.6, 0.26, 0), Vector3(1.6, 0.18, 0)], [Vector3(-4.6, -0.26, 0), Vector3(1.6, -0.18, 0)]]
			for i in 3: lines.append([Vector3(-4.5, (i - 1) * 0.25, 0), Vector3(-5.3, (i - 1) * 0.75, 0)])
			lines.append([Vector3(1.6, 0.18, 0), Vector3(3.2, 0.75, 0)])
			lines.append([Vector3(1.6, 0, 0), Vector3(4.0, -0.1, 0)])
			lines.append([Vector3(1.6, -0.18, 0), Vector3(2.9, -0.85, 0)])
			var crown := []                                  # (a crown as a child draws it: a cloud)
			for i in 49:
				var a := TAU * i / 48.0
				var k := 1.0 + 0.22 * absf(sin(a * 4.0))
				crown.append(Vector3(3.4 + cos(a) * 2.1 * k, sin(a) * 1.75 * k, 0))
			lines.append(crown)
		"van":
			lines = [[Vector3(-2.4, 0.95, 0), Vector3(2.4, 0.95, 0), Vector3(2.4, -0.95, 0), Vector3(-2.4, -0.95, 0), Vector3(-2.4, 0.95, 0)], [Vector3(1.5, 0.95, 0), Vector3(1.5, -0.95, 0)], [Vector3(1.9, 0.7, 0), Vector3(1.9, -0.7, 0)],
				[Vector3(-2.4, 0.95, 0), Vector3(-2.9, 1.85, 0)], [Vector3(-2.4, -0.95, 0), Vector3(-2.9, -1.85, 0)]]
		"person":
			var ring := []
			for i in 11: ring.append(Vector3(cos(TAU * i / 10.0) * 0.30, 0, 2.05 + sin(TAU * i / 10.0) * 0.36))
			lines = [ring, [Vector3(0, 0, 1.7), Vector3(0, 0, 0.8)], [Vector3(-0.55, 0, 1.15), Vector3(0, 0, 1.55), Vector3(0.55, 0, 1.15)],
				[Vector3(-0.42, 0, 0), Vector3(0, 0, 0.8), Vector3(0.42, 0, 0)]]
	var turn: float = 0.0 if t.what == "person" else t.angle
	var see := Vector3(0, -g.Place.SP, -g.Place.CP)
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray()
	for l in lines.size():
		var run := 0.0
		for i in range(1, lines[l].size()):
			var e := []
			for q: Vector3 in [lines[l][i - 1], lines[l][i]]:
				var o := Vector2(q.x, q.y).rotated(turn)
				var at: Vector2 = t.at + o
				e.append(g._w(at, g.place.z_at(at) + q.z + 0.05))
			var side := (e[1] - e[0] as Vector3).cross(see).normalized() * 0.13
			var far := run + (e[1] as Vector3).distance_to(e[0])
			var p := [e[0] - side, e[0] + side, e[1] + side, e[1] - side]
			var w := [Vector2(0, run), Vector2(1, run), Vector2(1, far), Vector2(0, far)]
			for j: int in [0, 1, 2, 0, 2, 3]:
				v.append(p[j]); uv.append(w[j]); c.append(Color(float(l) / lines.size(), 0, 0))
			run = far
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = c
	var m := MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.material_override = g._mat("chalk", Vector3.UP)
	add_child(m)
	return m


# --- on the camera's screen: what the map does not have

func _draw_over() -> void:
	var f := over.get_theme_default_font()
	var cam: Camera3D = g.lidar.cam
	for t: Dictionary in all:
		if not _sees(t): continue
		var a := cam.unproject_position(_mid(t)) * over.size / Vector2(g.lidar.view.size)
		var r := clampf((900.0 if t.what == "person" else 2300.0) / cam.global_position.distance_to(_mid(t)) * over.size.y / 1080.0, 22.0, over.size.y * 0.3)
		var col := Color(0.92, 0.89, 0.80, 0.55) if t.known else Color(1.0, 0.66, 0.22)
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				var k := a + Vector2(x * r, y * r * (1.2 if t.what == "person" else 0.55))
				over.draw_polyline(PackedVector2Array([k - Vector2(x * r * 0.3, 0), k, k - Vector2(0, y * r * 0.3)]), col, 2.0, true)
		var s: String = NAMES[t.what] + ("" if t.known else "  ·  NOT ON THE MAP")
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var q := a + Vector2(-w / 2, -r * (1.2 if t.what == "person" else 0.55) - 12.0)
		over.draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color(0, 0, 0, 0.6))
		over.draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
