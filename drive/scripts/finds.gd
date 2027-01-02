extends RefCounted
## Things to find on the way (Adrian, 1 Jan 2027: "it would be nice to find things on the road to collect... to give more engagement"; the parts that change
## the machine are for the bunker). Each calls faintly, by its own letter in Morse. L: the machine stands still and listens: it learns only from which side
## each call comes, the nearer the surer. Listened to from two places, the two lines cross on the map where the thing lies. Near it, E: what it is, what it
## gives: a lost container is one more to build out of; a relay mast, raised again, hears where every other thing lies; the others tell what happened here.
## What lies where: data/<place>/finds.json.

const CarMesh := preload("res://scripts/car_mesh.gd")
const HEARS := 900.0                     # m: how far a call carries; the mast's:
const MAST := 1600.0
const SEES := 90.0                       # m: from here it is seen; within REACH it can be opened
const REACH := 45.0
const TAKES := 2.2                       # s to listen; to raise the mast:
const RAISES := 4.0
const SURE := [3.0, 11.0]                # degrees to each side: of one quite near, of one at the end of HEARS
const AMBER := Color(1.0, 0.72, 0.25)
const BLUE := Color(0.50, 0.86, 1.0)
const LETTERS := {"--": "M", "-.-": "K", "-...": "B", "-": "T", "-.-.": "C", "-..": "D", ".--.": "P", ".-": "A"}
const TALL := 15.0                       # m, the mast

var s: RefCounted                        # spider.gd
var g: Node
var plan: RefCounted
var all := []                            # {id, kind, pos, yaw, call, title, text, got, seen, up (0..1: the mast raised), node, mats, shadow}
var lines := []                          # {id, from, to (the angle), wide (to each side), t}: what was heard
var t := -1.0                            # >= 0: it listens
var raising := {}
var card := PanelContainer.new()
var words := RichTextLabel.new()
var card_of := Vector2.INF               # where the thing is that the card tells of
var clock := 0.0
var often := 0
var root := Node3D.new()


func _init(p: RefCounted, layer: CanvasLayer) -> void:
	plan = p
	s = p.s
	g = p.g
	g.add_child(root)
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string(g.place_dir + "/finds.json")) if FileAccess.file_exists(g.place_dir + "/finds.json") else []
	for d: Dictionary in a if a is Array else []:
		var f := {"id": d.id, "kind": d.kind, "pos": Vector2(d.at[0], d.at[1]), "yaw": deg_to_rad(d.yaw), "call": d.call, "title": d.title, "text": d.text, "timber": float(d.get("timber", 0.0)),
			"got": false, "seen": false, "up": 0.0}
		_make(f)
		all.append(f)
	dress(card, words, layer, 480)


func dress(card: PanelContainer, words: RichTextLabel, layer: CanvasLayer, wide: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.06, 0.92)
	box.border_color = Color(AMBER, 0.7)
	box.border_width_left = 3
	box.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", box)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_right = -40
	card.offset_left = -40 - wide
	words.bbcode_enabled = true
	words.fit_content = true
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.custom_minimum_size = Vector2(wide - 44, 0)
	words.add_theme_font_size_override("normal_font_size", 19)
	words.add_theme_font_size_override("bold_font_size", 24)
	card.add_child(words)
	card.visible = false
	layer.add_child(card)


func hears() -> float: return 1500.0 if s.parts.has("ear") else HEARS
func busy() -> bool: return t >= 0.0 or not raising.is_empty()
func left() -> Array: return all.filter(func(f: Dictionary) -> bool: return not f.got)


func forget() -> void:
	for f: Dictionary in all:
		f.got = false
		f.seen = false
		f.up = 0.0
		_stand(f)
	lines.clear()
	t = -1.0
	raising = {}
	card.visible = false


func kept() -> Dictionary: return {"got": all.filter(func(f: Dictionary) -> bool: return f.got).map(func(f: Dictionary) -> String: return f.id),
	"seen": all.filter(func(f: Dictionary) -> bool: return f.seen).map(func(f: Dictionary) -> String: return f.id), "lines": lines.duplicate(true)}


func again(d: Variant) -> void:
	forget()
	if not d is Dictionary: return
	for f: Dictionary in all:
		f.got = f.id in d.got
		f.seen = f.got or f.id in d.seen
		f.up = 1.0 if f.got else 0.0
		_stand(f)
	for l: Dictionary in d.lines: if all.any(func(f: Dictionary) -> bool: return f.id == l.id): lines.append(l)
	for l: Dictionary in lines: l.t = -99.0


# --- listened to

## how strongly the strongest call comes in here, 0..5
func strength() -> int:
	var best := 0
	for f: Dictionary in left():
		var far := MAST if f.kind == "mast" else hears()
		var d: float = f.pos.distance_to(g.pos)
		if d < far: best = maxi(best, 1 + int(4.99 * pow(1.0 - d / far, 1.4)))
	return best


func listen() -> void:                                       # (L)
	if busy(): return
	if s.glide.now != 0:
		s.rolls.tell("It cannot listen in the air")
		return
	if all.is_empty() or left().is_empty():
		s.rolls.tell("Nothing calls here any more" if all.size() else "Nothing calls here")
		return
	if strength() == 0:
		s.rolls.tell("Only noise. Nothing calls within %d m" % hears())
		return
	t = 0.0
	s.rolls.tell("It stands still and listens...")


func _heard() -> void:
	var n := 0
	for f: Dictionary in left():
		var far := MAST if f.kind == "mast" else hears()
		var to: Vector2 = f.pos - g.pos
		if to.length() > far or f.seen: continue
		var wide := deg_to_rad(lerpf(SURE[0], SURE[1], to.length() / far)) * (0.5 if s.parts.has("ear") else 1.0)
		var luck := RandomNumberGenerator.new()                # (from the same place it errs the same way: one has to go elsewhere)
		luck.seed = hash([f.id, Vector2i((g.pos / 40.0).floor())])
		lines = lines.filter(func(l: Dictionary) -> bool: return l.id != f.id or (l.from as Vector2).distance_to(g.pos) > 60.0)
		var mine := lines.filter(func(l: Dictionary) -> bool: return l.id == f.id)
		if mine.size() >= 3: lines.erase(mine[0])
		lines.append({"id": f.id, "from": g.pos, "to": to.angle() + luck.randf_range(-0.75, 0.75) * wide, "wide": wide, "far": far, "t": clock})
		n += 1
	if n == 0: s.rolls.tell("Nothing new: what calls here is on the map already")
	else: s.rolls.tell("%d call%s heard. Listen from another place too: where the lines cross, it lies (Tab)" % [n, "" if n == 1 else "s"])


# --- found

func near() -> Dictionary:
	var best := {}
	for f: Dictionary in left():
		if f.pos.distance_to(g.pos) < REACH and (best.is_empty() or f.pos.distance_to(g.pos) < best.pos.distance_to(g.pos)): best = f
	return best


func take() -> bool:                                         # (E)
	var f := near()
	if card.visible and (f.is_empty() or plan.map.visible):
		card.visible = false
		return true
	if busy() or s.glide.now != 0 or f.is_empty(): return false
	card.visible = false
	if f.kind == "mast":
		raising = f
		s.rolls.tell("It sets the mast up again")
		return true
	f.got = true
	f.seen = true
	lines = lines.filter(func(l: Dictionary) -> bool: return l.id != f.id)
	if f.kind == "box":
		s.crates.add(f.pos, f.yaw)
		_stand(f)
	elif f.timber > 0.0:
		plan.place.houses.timber += f.timber
		_stand(f)
	tell(f)
	return true


func tell(f: Dictionary) -> void:
	words.text = "[color=#ffb840]%s  %s[/color]\n[b]%s[/b]\n\n%s\n\n[color=#9aa3aa]Found: %d of %d   ·   E: close[/color]" % [LETTERS.get(f.call, ""), _dots(f.call), f.title, f.text, all.size() - left().size(), all.size()]
	card_of = f.pos
	card.visible = true


func _dots(call: String) -> String: return call.replace("-", "–").replace(".", "·")


func _raised(f: Dictionary) -> void:
	f.got = true
	f.seen = true
	var n := 0
	for o: Dictionary in all: if not o.seen and o.pos.distance_to(f.pos) < MAST:
		o.seen = true
		n += 1
	lines = lines.filter(func(l: Dictionary) -> bool: return not all.any(func(o: Dictionary) -> bool: return o.id == l.id and o.seen))
	tell(f)


func step(dt: float) -> void:
	clock += dt
	if t >= 0.0:
		t += dt
		if s.glide.now != 0: t = -1.0
		elif t >= TAKES:
			t = -1.0
			_heard()
	if not raising.is_empty():
		raising.up = minf(raising.up + dt / RAISES, 1.0)
		_stand(raising)
		if raising.up >= 1.0:
			var f := raising
			raising = {}
			_raised(f)
	for f: Dictionary in all:
		if f.seen: continue
		if f.pos.distance_to(g.pos) < SEES or plan.scout.now != plan.scout.IN and f.pos.distance_to(plan.scout.pos) < plan.scout.SEES:
			f.seen = true
			lines = lines.filter(func(l: Dictionary) -> bool: return l.id != f.id)
			s.rolls.tell("There is something here" if f.pos.distance_to(g.pos) < SEES else "The scout has seen something: it is on the map")
	if card.visible and not plan.map.visible and card_of.distance_to(g.pos) > 80.0: card.visible = false


# --- how they look

func _make(f: Dictionary) -> void:
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rust := Color(0.25, 0.13, 0.07, 1)
	var moss := Color(0.10, 0.14, 0.045, 1)
	var big := 1.3
	var paint := Color(0.5, 0.5, 0.5)
	var mesh: Mesh = null
	f.solid = [[-1.0, 1.0, 1.0, 1.0]]                        # [x from, to, half its width, its height]: what throws its shadow
	match f.kind:
		"box":
			if s.skin.on: mesh = s.skin.mesh.get("box1")
			else: c.block([-1.7, 1.7, 3.4, 0.0], [-1.7, 1.7, 3.0, 2.7], Color(0.35, 0.36, 0.36, 1))
			big = s.K if s.skin.on else 1.0
			f.solid = [[-0.541, 0.541, 1.15, 0.54], [-0.541, 0.541, 0.80, 0.96]]
		"truck":                                             # its nose, its cab, the bed with the beams on it
			paint = Color(0.22, 0.30, 0.33)
			c.block([-4.2, 3.4, 0.45, 0.55], [-4.2, 3.4, 0.45, 0.85], rust, 0.0, true)
			for x: float in [2.3, -2.0, -3.1]:
				for y: float in [0.95, -0.95]: c.block([x - 0.5, x + 0.5, 0.17, 0.0], [x - 0.42, x + 0.42, 0.17, 0.95], c.DARK, y)
			c.block([2.2, 3.7, 0.85, 0.85], [2.2, 3.5, 0.80, 1.55], c.PAINT)
			c.block([2.3, 3.3, 0.70, 1.55], [2.4, 3.1, 0.60, 1.60], moss)
			c.block([0.9, 2.2, 1.15, 0.85], [0.9, 2.2, 1.15, 1.60], c.PAINT)
			var cab := c.block([0.9, 2.2, 1.12, 1.60], [0.95, 1.95, 1.02, 2.45], c.PAINT)
			c.pane(cab[0], 0.06, 0.94, 0.12, 0.88, c.GLASS)
			c.pane(cab[1], 0.12, 0.88, 0.12, 0.88, c.GLASS)
			c.pane(cab[3], 0.12, 0.88, 0.12, 0.88, c.GLASS)
			c.block([1.05, 1.85, 0.85, 2.45], [1.15, 1.75, 0.70, 2.52], moss)
			c.block([-4.3, 0.7, 1.25, 0.95], [-4.3, 0.7, 1.25, 1.10], rust)
			for x: float in [-4.2, -1.8, 0.6]:
				for y: float in [1.20, -1.20]: c.block([x - 0.07, x + 0.07, 0.06, 1.1], [x - 0.07, x + 0.07, 0.06, 2.5], rust, y)
			for i in 5:
				for j in 4: c.block([-4.9 + 0.13 * ((i * 3 + j) % 4), 0.55 - 0.1 * ((i + j) % 3), 0.105, 1.12 + j * 0.25], [-4.9 + 0.13 * ((i * 3 + j) % 4), 0.55 - 0.1 * ((i + j) % 3), 0.105, 1.34 + j * 0.25],
					Color(0.52, 0.37, 0.20, 1).darkened(0.12 * ((i * 2 + j) % 3)), -0.92 + i * 0.46)
			f.solid = [[-4.9, 0.6, 1.2, 2.1], [0.9, 2.1, 1.1, 2.5], [2.2, 3.6, 0.8, 1.6]]
		"car":
			paint = Color(0.42, 0.10, 0.07)
			mesh = c.body()
			f.solid = [[-2.1, 2.1, 0.8, 0.86], [-1.0, 0.4, 0.66, 1.6]]
			big = 1.5
		"tent":                                              # two tents, a box between them, the ashes of a fire
			for k: Array in [[-2.4, 0.9, Color(0.28, 0.31, 0.13, 1)], [1.9, -0.6, Color(0.50, 0.24, 0.07, 1)]]:
				c.mid = Vector3(k[0], k[1], 0.3)
				var p := [Vector3(k[0] - 1.5, k[1] - 1.3, 0), Vector3(k[0] + 1.5, k[1] - 1.3, 0), Vector3(k[0] + 1.5, k[1] + 1.3, 0), Vector3(k[0] - 1.5, k[1] + 1.3, 0), Vector3(k[0] - 1.35, k[1], 1.7), Vector3(k[0] + 1.35, k[1] + 0.1, 1.55)]
				c.quad(p[0], p[1], p[5], p[4], k[2])
				c.quad(p[3], p[2], p[5], p[4], (k[2] as Color).darkened(0.1))
				c.quad(p[1], p[2], p[5], p[5] + Vector3(0, -0.01, 0), (k[2] as Color).darkened(0.5))
				c.quad(p[0], p[3], p[4], p[4] + Vector3(0, -0.01, 0), (k[2] as Color).darkened(0.3))
			c.block([-0.55, 0.25, 0.35, 0.0], [-0.55, 0.25, 0.35, 0.55], Color(0.55, 0.53, 0.47, 1), -0.9)
			c.block([-0.7, 0.5, 0.6, 0.0], [-0.4, 0.2, 0.3, 0.12], Color(0.05, 0.05, 0.05, 1), 1.9)
			f.solid = [[-3.8, -1.0, 1.0, 1.4], [0.5, 3.3, 1.0, 1.3]]
			big = 1.5
		"recorder":                                          # an iron cupboard on a post, its little roof, the recorder's reel
			c.block([-0.12, 0.12, 0.12, 0.0], [-0.12, 0.12, 0.12, 1.1], rust)
			var b := c.block([-0.5, 0.5, 0.8, 1.0], [-0.5, 0.5, 0.8, 2.3], Color(0.46, 0.47, 0.42, 1), 0.0, true)
			for w: Array in b: c.pane(w, 0.12, 0.88, 0.14, 0.86, Color(0.30, 0.31, 0.28, 1))
			c.pane(b[1], 0.60, 0.78, 0.40, 0.66, Color(0.75, 0.30, 0.05, 1), 0.03)
			c.block([-0.75, 0.75, 1.05, 2.3], [-0.1, 0.1, 1.05, 2.75], rust, 0.0, true)
			c.block([0.9, 2.2, 0.5, 0.0], [0.9, 2.2, 0.5, 0.45], Color(0.40, 0.30, 0.17, 1), 0.6)
			f.solid = [[-0.7, 0.7, 1.0, 2.5]]
			big = 1.6
		"post":                                              # the postman's yellow box, his bicycle against it
			c.block([-0.1, 0.1, 0.1, 0.0], [-0.1, 0.1, 0.1, 0.9], rust)
			var b := c.block([-0.45, 0.45, 0.6, 0.8], [-0.45, 0.45, 0.6, 2.0], Color(0.72, 0.46, 0.05, 1), 0.0, true)
			c.pane(b[0], 0.2, 0.8, 0.66, 0.76, c.DARK, 0.02)
			c.pane(b[2], 0.2, 0.8, 0.66, 0.76, c.DARK, 0.02)
			c.block([-0.5, 0.5, 0.65, 2.0], [-0.3, 0.3, 0.45, 2.25], Color(0.55, 0.33, 0.04, 1))
			for x: float in [0.95, 2.35]:
				for i in 12:
					var a := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
					var e := Vector3(cos(TAU * (i + 1) / 12.0), 0, sin(TAU * (i + 1) / 12.0))
					var o := Vector3(x, 0.1, 0.45)
					c.mid = o
					c.quad(o + a * 0.45, o + e * 0.45, o + e * 0.36, o + a * 0.36, c.DARK)
			c.block([1.0, 2.3, 0.04, 0.55], [1.25, 2.15, 0.04, 0.95], rust, 0.1)
			c.block([0.7, 1.25, 0.25, 0.75], [0.7, 1.25, 0.22, 1.15], Color(0.32, 0.19, 0.08, 1), 0.1)
			f.solid = [[-0.5, 0.5, 0.6, 2.2], [0.6, 2.7, 0.15, 1.0]]
			big = 1.6
		"mast":                                              # a lattice, its dishes; its lamp is dark until it stands
			var steel := Color(0.55, 0.30, 0.20, 1)
			for k in 3:
				var o := Vector2.from_angle(TAU * k / 3.0) * 0.55
				var q := Vector2.from_angle(TAU * (k + 1) / 3.0) * 0.55
				for i in 10:
					var z0 := TALL * i / 10.0
					var z1 := TALL * (i + 1) / 10.0
					var a := o * (1.0 - 0.045 * i)
					var e := o * (1.0 - 0.045 * (i + 1))
					var h := q * (1.0 - 0.045 * (i + 1))
					var col := steel if i % 4 < 2 else Color(0.70, 0.68, 0.62, 1)
					_bar(c, Vector3(a.x, a.y, z0), Vector3(e.x, e.y, z1), 0.09, col)
					_bar(c, Vector3(a.x, a.y, z0), Vector3(h.x, h.y, z1), 0.05, col.darkened(0.25))
			for k: Array in [[11.2, 0.95, 1.0], [12.9, -0.85, 0.75]]:
				c.mid = Vector3(0, 0, k[0])
				for i in 12:
					var a := Vector3(0.62 * signf(k[1]), cos(TAU * i / 12.0) * k[2], k[0] + sin(TAU * i / 12.0) * k[2])
					var e := Vector3(0.62 * signf(k[1]), cos(TAU * (i + 1) / 12.0) * k[2], k[0] + sin(TAU * (i + 1) / 12.0) * k[2])
					var o := Vector3(0.30 * signf(k[1]), 0, k[0])
					c.quad(o, a, e, e + (o - e) * 0.001, Color(0.72, 0.72, 0.70, 1))
			c.block([-0.16, 0.16, 0.16, TALL], [-0.12, 0.12, 0.12, TALL + 0.5], Color(0.55, 0.05, 0.03, 0.2))
			c.block([-0.9, 0.9, 0.9, -0.3], [-0.8, 0.8, 0.8, 0.25], Color(0.42, 0.42, 0.40, 1))
			big = 1.35
	if mesh == null: mesh = c.st.commit()
	f.big = big
	f.mats = [s.skin.dress(s.balls._own("machine"), "cover") if f.kind == "box" and s.skin.on else s.balls._own("car"), s.balls._own("mark")]
	f.mats[0].set_shader_parameter("paint", paint)
	f.node = _put(mesh, f.mats[0])
	f.shadow = _put(ArrayMesh.new(), f.mats[1])
	_stand(f)


func _bar(c: RefCounted, a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var x := (b - a).normalized()
	var n := x.cross(Vector3(0.3, 1, 0.1)).normalized() * w
	var m := x.cross(n).normalized() * w
	c.mid = (a + b) / 2.0
	for k: Array in [[n, m], [m, -n], [-n, -m], [-m, n]]: c.quad(a + k[0], a + k[1], b + k[1], b + k[0], col)


func _put(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.extra_cull_margin = 30.0
	root.add_child(n)
	return n


## where it is now: on the ground as it lies; the mast as far up as it is
func _stand(f: Dictionary) -> void:
	var z := func(x: float, y: float) -> Vector3:
		var p: Vector2 = f.pos + Vector2(x, y).rotated(f.yaw)
		return g._w(p, s.place.z_at(p))
	var x: Vector3 = (z.call(3.0, 0.0) - z.call(-3.0, 0.0)).normalized()
	var side: Vector3 = (z.call(0.0, -3.0) - z.call(0.0, 3.0)).normalized()
	var up := side.cross(x).normalized()
	var lie := Basis(x, up, x.cross(up))
	if f.kind == "mast":
		var e := smoothstep(0.0, 1.0, f.up)
		var fwd := Vector3(cos(f.yaw), 0, -sin(f.yaw))
		var stand := Basis(fwd, Vector3.UP, fwd.cross(Vector3.UP))
		lie = Basis(Quaternion(lie * Basis(Vector3(0, 0, 1), -deg_to_rad(87.0))).slerp(Quaternion(stand), e))
	f.node.transform = Transform3D(lie.scaled_local(Vector3.ONE * f.big), g._w(f.pos, s.place.z_at(f.pos) - 0.06 + (0.6 * (1.0 - f.up) if f.kind == "mast" else 0.0)))
	f.node.visible = not (f.kind == "box" and f.got)
	f.shadow.visible = f.node.visible
	if f.kind == "mast": f.solid = [[-0.5, 0.5, 0.5, TALL]]
	_shadow(f)


func _shadow(f: Dictionary) -> void:                         # its outline laid along the sun on the ground, one for each of its parts
	var sun: Vector3 = g.sun_dir
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var hulls := []
	var at: Vector2 = (f.pos as Vector2).floor()              # (cut near the origin: kilometres away the cutting fails)
	for b: Array in f.solid:
		var pts := PackedVector2Array()
		for q: Vector3 in [Vector3(b[0], 0, b[2]), Vector3(b[1], 0, b[2]), Vector3(b[0], 0, -b[2]), Vector3(b[1], 0, -b[2]), Vector3(b[0], b[3], b[2]), Vector3(b[1], b[3], b[2]), Vector3(b[0], b[3], -b[2]), Vector3(b[1], b[3], -b[2])]:
			var w: Vector3 = f.node.transform * q
			var p := Vector2(w.x + g.org.x, -w.z + g.org.y)
			for i in 2: p = Vector2(w.x + g.org.x, -w.z + g.org.y) - Vector2(sun.x, sun.y) / maxf(sun.z, 0.1) * maxf(w.y + g.org.z - s.place.z_at(p), 0.0)
			pts.append(p - at)
		var h := Geometry2D.convex_hull(pts)
		if h.size() > 3: h.remove_at(h.size() - 1)
		if Geometry2D.is_polygon_clockwise(h): h.reverse()
		var one := [h]                                       # (one shadow, not one over another)
		for o: PackedVector2Array in hulls:
			var rest := []
			for e: PackedVector2Array in one: rest.append_array(Geometry2D.clip_polygons(e, o))
			one = rest
		hulls.append_array(one)
	for h: PackedVector2Array in hulls:
		for i: int in Geometry2D.triangulate_polygon(h):
			v.append(g._w(h[i] + at, s.place.z_at(h[i] + at) + 0.05))
			uv.append(Vector2(0.5, 0.5))
			col.append(Color(0.03, 0.04, 0.05, 0.60 if f.kind != "mast" else 0.42))
	var m: ArrayMesh = ArrayMesh.new()
	if v.size():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	f.shadow.mesh = m


func draw() -> void:
	often -= 1
	for f: Dictionary in all:
		if not f.node.visible or f.pos.distance_to(g.pos) > 700.0: continue
		if often < 0: s.balls._paint({"pos": f.pos, "z": s.place.z_at(f.pos), "mats": f.mats})
		if f.kind == "mast": f.mats[0].set_shader_parameter("brake", 2.5 if f.up >= 1.0 and fmod(clock, 2.0) < 0.9 else 0.0)
	if often < 0: often = 12


## for the screen
func line() -> String:
	if all.is_empty(): return ""
	if t >= 0.0: return "Listening" + ".".repeat(1 + int(t * 3.0) % 3)
	var n := strength()
	return ("Signal: %s%s   ·   L: listen   ·   " % ["▮".repeat(n), "▯".repeat(5 - n)] if n else "") + "Found: %d of %d" % [all.size() - left().size(), all.size()]


## on the game's own picture: the sides the calls came from, just now; a ring round what can be opened
func marks(c: Control, pt: Callable) -> void:
	if t >= 0.0:
		for k in 3:
			var e := fmod(t / TAKES * 1.5 + k / 3.0, 1.0)
			_ring(c, pt, g.pos, 20.0 + 70.0 * (1.0 - e), Color(BLUE, 0.55 * sin(PI * e)))
	for l: Dictionary in lines:
		var age: float = clock - l.t
		if age > 9.0: continue
		var a := clampf((9.0 - age) / 3.0, 0.0, 1.0) * clampf(age / 0.4, 0.0, 1.0)
		for k: float in [-1.0, 1.0]: _ray(c, pt, l.from, l.to + k * l.wide, Color(BLUE, 0.95 * a), 3.0)
		_ray(c, pt, l.from, l.to, Color(BLUE, 0.35 * a), 1.5)
		var p: Vector2 = l.from + Vector2.from_angle(l.to) * 78.0
		plan._text(c, pt.call(p, s.place.z_at(p)), _name(l.id), 24, Color(BLUE, a), true)
	var n := near()
	for f: Dictionary in all:
		if f.got or not f.seen or f.pos.distance_to(g.pos) > 260.0: continue
		var z: float = s.place.z_at(f.pos)
		var mine := is_same(f, n) and raising.is_empty()
		_ring(c, pt, f.pos, 8.0 + (1.2 * sin(clock * 4.0) if mine else 0.0), Color(AMBER, 0.95 if mine else 0.55))
		plan._text(c, pt.call(f.pos, z) + Vector2(0, -42), ("E: raise it" if f.kind == "mast" else "E: look") if mine else "?", 19, Color(AMBER, 0.95), true)


func _name(id: String) -> String:
	for f: Dictionary in all: if f.id == id: return "%s  %s" % [LETTERS.get(f.call, ""), _dots(f.call)]
	return ""


func _ring(c: Control, pt: Callable, at: Vector2, r: float, col: Color) -> void:
	var a := PackedVector2Array()
	for i in 41:
		var p := at + Vector2.from_angle(TAU * i / 40.0) * r
		a.append(pt.call(p, s.place.z_at(p)))
	c.draw_polyline(a, Color(0, 0, 0, col.a * 0.45), 4.5, true)
	c.draw_polyline(a, col, 2.2, true)


func _ray(c: Control, pt: Callable, from: Vector2, to: float, col: Color, w: float) -> void:
	var a := PackedVector2Array()
	for i in 16:
		var p := from + Vector2.from_angle(to) * (24.0 + i * 16.0)
		a.append(pt.call(p, s.place.z_at(p)))
	for i in 15: c.draw_line(a[i], a[i + 1], Color(0, 0, 0, col.a * 0.45 * (1.0 - i / 15.0)), w + 3.0, true)
	for i in 15: c.draw_line(a[i], a[i + 1], Color(col, col.a * (1.0 - i / 15.0)), w, true)


## on the map: f its frame (plan.gd); the lines heard, brighter where two of one call cross; what has been found or seen
func on_map(c: Control, f: Array) -> void:
	var r: Rect2 = (f[0] as Rect2).grow(-3)
	var frame := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var of := {}
	for l: Dictionary in lines:
		var w := PackedVector2Array([plan._on_map(f, l.from)])
		for i in 9: w.append(plan._on_map(f, l.from + Vector2.from_angle(l.to + l.wide * (i / 4.0 - 1.0)) * l.far))
		for p: PackedVector2Array in _cut(w, frame): c.draw_colored_polygon(p, Color(BLUE, 0.13))
		c.draw_circle(plan._on_map(f, l.from), 3.0, Color(BLUE, 0.8)) if r.has_point(plan._on_map(f, l.from)) else null
		if of.has(l.id):
			var both := []
			for p: PackedVector2Array in of[l.id]: both.append_array(_cut(p, w))
			if both.size(): of[l.id] = both
		else: of[l.id] = _cut(w, frame)
	for id: String in of:
		var crossed := lines.filter(func(l: Dictionary) -> bool: return l.id == id).size() > 1
		for p: PackedVector2Array in of[id]:
			for q: PackedVector2Array in _cut(p, frame):
				var mid := Vector2.ZERO
				for v in q: mid += v / q.size()
				if crossed:
					c.draw_colored_polygon(q, Color(AMBER, 0.38))
					q.append(q[0])
					c.draw_polyline(q, Color(AMBER, 0.9), 1.5, true)
				plan._text(c, mid, _name(id), 18, Color.WHITE if crossed else BLUE, true)
	for o: Dictionary in all:
		var p: Vector2 = plan._on_map(f, o.pos)
		if not o.seen or not r.has_point(p): continue
		var d := PackedVector2Array([p + Vector2(0, -8), p + Vector2(8, 0), p + Vector2(0, 8), p + Vector2(-8, 0), p + Vector2(0, -8)])
		if o.got: c.draw_polyline(d, Color(AMBER, 0.75), 2.0, true)
		else: c.draw_colored_polygon(d.slice(0, 4), AMBER)
		plan._text(c, p + Vector2(0, 25), o.title if o.got else _name(o.id), 14, Color(AMBER, 0.75 if o.got else 1.0), true)


## what the map has to hold of it: (u, v) points
func spread() -> Array:
	var got := []
	for f: Dictionary in all: if f.seen: got.append(g._uv(f.pos))
	for l: Dictionary in lines: for d: float in [0.0, 420.0]: got.append(g._uv(l.from + Vector2.from_angle(l.to) * d))
	return got


func _cut(a: PackedVector2Array, b: PackedVector2Array) -> Array:       # (near the origin, as the shadows)
	if a.is_empty() or b.is_empty(): return []
	var at := Transform2D(0.0, a[0].floor())
	return Geometry2D.intersect_polygons(a * at, b * at).map(func(q: PackedVector2Array) -> PackedVector2Array: return at * q)


func click(f: Array, p: Vector2) -> bool:                    # (on the map: what was found there, once more)
	for o: Dictionary in all:
		if o.got and (plan._on_map(f, o.pos) as Vector2).distance_to(p) < 16.0:
			tell(o)
			return true
	return false
