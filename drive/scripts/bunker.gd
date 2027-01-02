extends RefCounted
## The bunker: concrete, half in the ground, its steel doors. In front of it, E: the machine is given the parts it is to wear (parts.gd), two at a time.
## They are made there, as the game goes on (Adrian, 2 Jan 2027: "the parts are upgrades that you make in the bunker... as you advance with the progress"):
## what is found, built and cleared, in both places together, lets one more be made, and one chooses which.
## Where it stands: data/<place>/bunker.json. The machine is one and the same in both places: what it wears is kept in a file of its own.

const CarMesh := preload("res://scripts/car_mesh.gd")
const Parts := preload("res://scripts/parts.gd")
const FILE := "user://machine.save"
const HALF := Vector2(7.5, 13.4)         # m, its depth and its width, halved; its height; its door:
const TALL := 9.0
const DOOR := Vector2(6.3, 6.9)
const NEAR := 62.0                       # m from it: one can ask
const FREE := true                       # all the parts can be had at once (Adrian, 2 Jan 2027: "for now you can leave them free, for testing"); false: by the progress
const STEPS := [1, 2, 4, 6, 9, 12]       # the progress at which the first part can be made, the second...
const HOUSE := 2                         # a house finished counts so much, a thing found 1, so many parcels felled 1:
const PARCELS := 8
const WORKS := 3.6                       # s: the fitting
const AMBER := Color(1.0, 0.72, 0.25)

var s: RefCounted
var g: Node
var plan: RefCounted
var here := false                        # (there is one in this place)
var pos := Vector2.ZERO
var yaw := 0.0
var before := Vector2(34, 0)             # where the machine is set down by F11, from its middle
var z0 := 0.0                            # the height of its sill
var root := Node3D.new()
var leaves := []
var mats := []
var open := 0.0                          # its doors, 0..1
var asking := false
var t := -1.0                            # >= 0: it is being fitted
var free_ := FREE
var want := []
var made := []                           # the parts there are
var places := {}                         # the progress in the other places, as it was left there
var knew := -1                           # how many could be made when last told
var since := 0.0
var card := PanelContainer.new()
var words := RichTextLabel.new()
var often := 0
var noise := FastNoiseLite.new()


func _init(p: RefCounted, layer: CanvasLayer) -> void:
	plan = p
	s = p.s
	g = p.g
	plan.finds.dress(card, words, layer, 600)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(g.place_dir + "/bunker.json")) if FileAccess.file_exists(g.place_dir + "/bunker.json") else null
	if not d is Dictionary: return
	here = true
	pos = Vector2(d.at[0], d.at[1])
	yaw = deg_to_rad(d.yaw)
	before = Vector2(d.before[0], d.before[1])
	z0 = s.place.z_at(_at(HALF.x + 1.0, 0.0)) + 0.12
	noise.frequency = 0.16
	noise.fractal_octaves = 4
	g.add_child(root)
	root.transform = Transform3D(Basis(Vector3.UP, yaw), g._w(pos, z0))
	for k in 2: mats.append(s.balls._own("car"))
	mats[0].set_shader_parameter("paint", Color(0.20, 0.24, 0.22))
	mats[1].set_shader_parameter("indoor", 1.0)
	mats.append(s.balls._own("mark"))
	_put(_shell(), mats[0])
	_put(_inside(), mats[1])
	for k in 2:
		leaves.append(_put(_leaf(1.0 if k == 0 else -1.0), mats[0]))
	_put(_shadow(), mats[2])
	_stand()


func _at(x: float, y: float) -> Vector2: return pos + Vector2(x, y).rotated(yaw)
func _put(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.extra_cull_margin = 20.0
	root.add_child(n)
	return n


func _stand() -> void:                                       # (as a house it stands in the machine's way: its feet go round it, its hull over it)
	var h: int = s.homes.size() / 6
	s.bunker = h
	s.homes.append_array(PackedFloat32Array([pos.x, pos.y, HALF.x + 0.6, HALF.y + 0.6, yaw, maxf(z0 + TALL - s.place.z_at(pos), 0.5)]))
	var a := Vector2i(((pos - Vector2(17, 17)) / s.side).floor())
	var e := Vector2i(((pos + Vector2(17, 17)) / s.side).floor())
	for y in range(a.y, e.y + 1):
		for x in range(a.x, e.x + 1):
			if not s.tiles.has(Vector2i(x, y)): s.tiles[Vector2i(x, y)] = [0, 0, []]
			s.tiles[Vector2i(x, y)][2].append(h)
	s.round_at = Vector2.INF


# --- asked, fitted

func busy() -> bool: return t >= 0.0
func near() -> bool: return here and pos.distance_to(g.pos) < NEAR


func key(k: int) -> bool:
	if t >= 0.0 and k in [KEY_E, KEY_B, KEY_V, KEY_Q, KEY_F, KEY_Y, KEY_F11]: return true
	if k == KEY_F11:
		_go()
		return true
	if k == KEY_E and asking:
		if want == s.parts.on: _close()
		else:
			t = 0.0
			s.rolls.tell("Its parts are changed")
			_say()
		return true
	if k == KEY_E and near() and plan.finds.near().is_empty() and not plan.finds.card.visible and not plan.map.visible:
		if s.glide.now != 0 or s.crates.busy() or plan.finds.busy(): return false
		if not s.rolls.up() or s.rolls.ask: s.rolls.tell("Up on its legs first (Q)")
		else:
			asking = true
			want = s.parts.on.duplicate()
			card.visible = true
			_say()
			_beside()
		return true
	if asking and t < 0.0 and k >= KEY_1 and k <= KEY_6:
		var id: String = Parts.ALL[k - KEY_1].id
		if id in want: want.erase(id)
		elif not free_ and id not in made and _new(want).size() + made.size() >= can():
			s.rolls.tell(_next())
			return true
		elif want.size() >= Parts.MOST: want = [want[1], id]      # (the one chosen first gives way)
		else: want.append(id)
		_say()
		return true
	return false


## how far the game has come, in this place and in the others
func here_() -> int:
	var n: int = plan.finds.all.size() - plan.finds.left().size()
	if s.place.lost:
		for h: Dictionary in s.place.houses.all: n += HOUSE * int(h.stage == s.place.houses.DONE)
		n += plan.felled() / PARCELS
	return n


func progress() -> int:
	var n := here_()
	for k: String in places: if k != _place(): n += places[k]
	return n


func _place() -> String: return g.place_dir.get_file()
func can() -> int: return STEPS.filter(func(a: int) -> bool: return a <= progress()).size()      # so many parts, all together
func _new(a: Array) -> Array: return [] if free_ else a.filter(func(id: String) -> bool: return id not in made)


func _next() -> String:
	var n := maxi(can(), made.size())
	if n >= STEPS.size(): return "All the parts can be made"
	return "The next part can be made at progress %d; it is %d now" % [STEPS[n], progress()]


func _beside() -> void:                                      # (the card on the side where the bunker is not; clear of the dials, of the lines above)
	var right: bool = g.cam.unproject_position(g._w(pos, z0)).x < g.get_viewport().get_visible_rect().size.x / 2.0
	card.anchor_left = 1.0 if right else 0.0
	card.anchor_right = card.anchor_left
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	card.offset_left = -640.0 if right else 24.0
	card.offset_right = -40.0 if right else 624.0
	card.offset_top = -110.0 if right else -50.0
	card.offset_bottom = card.offset_top


func _close() -> void:
	asking = false
	card.visible = false


func _say() -> void:
	var free := maxi(can() - made.size() - _new(want).size(), 0)
	var l := PackedStringArray(["[color=#ffb840]THE BUNKER[/color]", "[b]What shall it wear?[/b]", "It wears two parts at a time. Keys 1 to 6."])
	if not free_:
		l.append("[color=#9aa3aa]Progress %d: a thing found 1, a house built %d, %d parcels cleared 1[/color]" % [progress(), HOUSE, PARCELS])
		l.append("[color=#ffb840]%d new part%s can be made[/color]" % [free, "" if free == 1 else "s"] if free > 0 else "[color=#9aa3aa]%s[/color]" % _next())
	l.append("")
	for i in Parts.ALL.size():
		var a: Dictionary = Parts.ALL[i]
		var mine: bool = a.id in want
		var there: bool = free_ or a.id in made
		l.append("[color=%s]%d   %s %s[/color]\n[color=#9aa3aa]       %s[/color]" % ["#ffb840" if mine else "#e8e8e4" if there or free > 0 else "#70787c", i + 1, "■" if mine else "□", a.name + ("" if there else "   (to be made)" if mine or free > 0 else "   (not yet)"), a.what])
	l.append("")
	l.append("[color=#9aa3aa]%s[/color]" % ("It is being fitted..." if t >= 0.0 else "E: close" if want == s.parts.on else "E: make and fit" if _new(want).size() else "E: fit them"))
	words.text = "\n".join(l)


func _go() -> void:                                          # (F11: before its doors, to try it at once)
	if not here or s.crates.busy() or s.balls.job.has("build") or plan.finds.busy(): return
	var p := _at(before.x, before.y)
	g.yaw = yaw + (0.5 if before.y < 0.0 else PI / 2.0)
	g.at = Vector2(p.x, p.y * 0.573576436 + s.place.z_at(p) * 0.819152044)
	plan._set_down(p)
	s.rolls.tell("E: the bunker")


func step(dt: float) -> void:
	if not here: return
	since += dt
	if since > 0.7:
		since = 0.0
		if not free_ and knew >= 0 and can() > knew and made.size() < can(): s.rolls.tell("The bunker can make a new part")
		knew = can()
	open = move_toward(open, 1.0 if asking or t >= 0.0 else 0.0, dt / 1.6)
	if asking and t < 0.0 and (not near() or s.glide.now != 0): _close()
	if t < 0.0:
		s.sag = move_toward(s.sag, 0.0, dt * 3.0)
		return
	var was := t
	t += dt
	s.sag = 4.2 * smoothstep(0.0, 1.4, t)                    # (it crouches to be worked on)
	if was < 1.7 and t >= 1.7:
		made.append_array(_new(want))
		s.parts.wear(want)
		s.parts.new_ = 0.0
		s.since = 0.0
		g.dust.position = g._w(g.pos, s.place.z_at(g.pos) + 1.0)
	if t >= WORKS:
		t = -1.0
		if plan.keeps: keep()
		_close()
		var names := Parts.ALL.filter(func(a: Dictionary) -> bool: return s.parts.has(a.id)).map(func(a: Dictionary) -> String: return a.name)
		s.rolls.tell("It wears: " + ", ".join(names) if names.size() else "It wears nothing more")


# --- kept

func keep(file := FILE) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	places[_place()] = here_()
	if f: f.store_var({"v": 1, "parts": s.parts.on, "made": made, "places": places})


func again(file := FILE) -> void:
	if not FileAccess.file_exists(file): return
	var d: Variant = FileAccess.open(file, FileAccess.READ).get_var()
	if d is Dictionary and d.get("parts") is Array:
		made = d.get("made", d.parts.duplicate())
		places = d.get("places", {})
		s.parts.wear(d.parts)


func forget() -> void:
	t = -1.0
	_close()
	made = []
	places = {}
	knew = -1
	s.parts.wear([])
	if plan.keeps: keep()


# --- how it is shown

func draw() -> void:
	if not here or pos.distance_to(g.pos) > 700.0: return
	for k in 2: leaves[k].position.z = -(1.0 if k == 0 else -1.0) * (DOOR.x - 0.2) * smoothstep(0.0, 1.0, open)
	often -= 1
	if often < 0:
		often = 12
		s.balls._paint({"pos": _at(HALF.x, 0.0), "z": z0, "mats": mats})
		for m: ShaderMaterial in mats.slice(0, 2): m.set_shader_parameter("stand", z0)
	mats[0].set_shader_parameter("brake", 2.5 * open if fmod(plan.clock, 1.0) < 0.5 else 0.0)


func marks(c: Control, pt: Callable) -> void:
	if not here or asking or pos.distance_to(g.pos) > 260.0: return
	plan._text(c, pt.call(_at(HALF.x, 0.0), z0 + TALL + 4.0), "E: the bunker" if near() and plan.finds.near().is_empty() else "Bunker", 19, Color(AMBER, 0.95), true)


func on_map(c: Control, f: Array) -> void:
	if not here: return
	var p: Vector2 = plan._on_map(f, pos)
	if not (f[0] as Rect2).grow(-3).has_point(p): return
	c.draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), AMBER)
	plan._text(c, p + Vector2(0, 24), "Bunker", 14, AMBER, true)


# --- built: x out of its door, y to its left, z up from its sill

var st := SurfaceTool.new()

func _hue(p: Vector3, n: Vector3, moss: float) -> Color:     # old concrete: cast in boards, rain's streaks, moss where it lies flat
	var a := noise.get_noise_3d(p.x * 2.0, p.y * 2.0, p.z * 2.0)
	var col := Color(0.46, 0.45, 0.41) * (0.95 + 0.38 * a)
	if n.z < 0.5:
		var run := noise.get_noise_2d((p.x + p.y) * 7.0, p.z * 0.5 + 90.0)
		col *= 1.0 - 0.55 * clampf(run * 2.2, 0.0, 1.0) * smoothstep(0.0, TALL, p.z)
		col *= 0.93 if int(floor(p.z / 0.9)) % 2 == 0 else 1.0
	var green := clampf(moss + 1.3 * noise.get_noise_3d(p.x * 1.3 + 50.0, p.y * 1.3, p.z * 1.3), 0.0, 1.0)
	col = col.lerp(Color(0.13, 0.17, 0.045).lerp(Color(0.24, 0.25, 0.09), 0.5 + a), green)
	col.a = 1.0
	return col


## a wall from a to b at its foot, d to c at its top, in pieces of half a metre; what would lie under the ground is left out
func _wall(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, moss := 0.0, cut := true) -> void:
	var nx := maxi(ceili(a.distance_to(b) / 0.7), 1)
	var ny := maxi(ceili(a.distance_to(d) / 0.7), 1)
	var n := (b - a).cross(d - a).normalized()
	if n.dot(out) < 0.0: n = -n
	var ps := []
	for j in ny + 1:
		for i in nx + 1:
			var p := a.lerp(b, float(i) / nx).lerp(d.lerp(c, float(i) / nx), float(j) / ny)
			var under := -1.0
			if cut: under = s.place.z_at(_at(p.x, p.y)) - z0 - p.z
			if under > 0.0: p.z += minf(under, 0.7)
			ps.append([p, under > 0.0, _hue(p, n, moss + (0.5 * (1.0 - clampf(-under / 1.2, 0.0, 1.0)) if cut else 0.0))])
	st.set_normal(CarMesh.g(n))
	for j in ny:
		for i in nx:
			var q := [ps[j * (nx + 1) + i], ps[j * (nx + 1) + i + 1], ps[(j + 1) * (nx + 1) + i + 1], ps[(j + 1) * (nx + 1) + i]]
			if q.all(func(e: Array) -> bool: return e[1]): continue
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(q[k][2])
				st.set_normal(CarMesh.g(n))
				st.add_vertex(CarMesh.g(q[k][0]))


func _shell() -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var X := HALF.x
	var Y := HALF.y
	var F := -3.0                                            # (its foot, under the ground)
	var x1 := X - 0.6                                        # its front leans back a little
	for y: float in [1.0, -1.0]:
		_wall(Vector3(X, DOOR.x * y, F), Vector3(X, Y * y, F), Vector3(x1, (Y - 1.6) * y, TALL), Vector3(x1, DOOR.x * y, TALL), Vector3(1, 0, 0))
		_wall(Vector3(X, Y * y, F), Vector3(-X, Y * y, F), Vector3(-X + 1.0, (Y - 1.6) * y, TALL), Vector3(x1, (Y - 1.6) * y, TALL), Vector3(0, y, 0), 0.05)
		_wall(Vector3(X, DOOR.x * y, 0), Vector3(X - 1.6, DOOR.x * y, 0), Vector3(X - 1.6, DOOR.x * y, DOOR.y), Vector3(X - 0.45, DOOR.x * y, DOOR.y), Vector3(0, -y, 0), -0.3, false)
		# the wings that hold the earth back
		_wall(Vector3(X, (Y - 0.1) * y, F), Vector3(X + 7.0, (Y + 3.0) * y, F), Vector3(X + 7.0, (Y + 3.0) * y, 0.9), Vector3(X, (Y - 0.1) * y, 4.6), Vector3(0, -y, 0))
		_wall(Vector3(X, (Y + 0.8) * y, F), Vector3(X + 7.0, (Y + 3.9) * y, F), Vector3(X + 7.0, (Y + 3.9) * y, 0.9), Vector3(X, (Y + 0.8) * y, 4.6), Vector3(0, y, 0))
		_wall(Vector3(X, (Y - 0.1) * y, 4.6), Vector3(X + 7.0, (Y + 3.0) * y, 0.9), Vector3(X + 7.0, (Y + 3.9) * y, 0.9), Vector3(X, (Y + 0.8) * y, 4.6), Vector3(0, 0, 1), 0.25)
	_wall(Vector3(X - 0.45, -DOOR.x, DOOR.y), Vector3(X - 0.45, DOOR.x, DOOR.y), Vector3(x1, DOOR.x, TALL), Vector3(x1, -DOOR.x, TALL), Vector3(1, 0, 0), 0.0, false)
	_wall(Vector3(-X, -Y, F), Vector3(-X, Y, F), Vector3(-X + 1.0, Y - 1.6, TALL), Vector3(-X + 1.0, -Y + 1.6, TALL), Vector3(-1, 0, 0), 0.1)
	_wall(Vector3(x1, -Y + 1.6, TALL), Vector3(x1, Y - 1.6, TALL), Vector3(-X + 1.0, Y - 1.6, TALL + 0.5), Vector3(-X + 1.0, -Y + 1.6, TALL + 0.5), Vector3(0, 0, 1), 0.85)
	# the ledge over its front, the slabs before its door: some of them are gone
	_wall(Vector3(x1 + 0.35, -Y + 1.4, TALL - 0.5), Vector3(x1 + 0.35, Y - 1.4, TALL - 0.5), Vector3(x1 + 0.35, Y - 1.4, TALL + 0.35), Vector3(x1 + 0.35, -Y + 1.4, TALL + 0.35), Vector3(1, 0, 0), 0.1, false)
	_wall(Vector3(x1 + 0.35, -Y + 1.4, TALL + 0.35), Vector3(x1 + 0.35, Y - 1.4, TALL + 0.35), Vector3(x1 - 0.5, Y - 1.4, TALL + 0.35), Vector3(x1 - 0.5, -Y + 1.4, TALL + 0.35), Vector3(0, 0, 1), 0.35, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 8:
		for j in range(-3, 3):
			if rng.randf() < 0.06 + 0.07 * i: continue
			var p := [Vector2(X + 0.1 + i * 3.0, j * 3.0 + 0.1), Vector2(X + 2.9 + i * 3.0, j * 3.0 + 0.1), Vector2(X + 2.9 + i * 3.0, j * 3.0 + 2.9), Vector2(X + 0.1 + i * 3.0, j * 3.0 + 2.9)]
			var v := p.map(func(q: Vector2) -> Vector3: return Vector3(q.x, q.y, s.place.z_at(_at(q.x, q.y)) - z0 + 0.30))
			_wall(v[0], v[1], v[2], v[3], Vector3(0, 0, 1), -0.25 + 0.07 * i + rng.randf() * 0.2, false)
	var a: ArrayMesh = st.commit()
	# what stands on its roof: two vents, a lamp, an aerial
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y: float in [5.5, -7.0]:
		c.block([-2.6, -1.0, 0.8, TALL], [-2.6, -1.0, 0.8, TALL + 1.7], Color(0.33, 0.33, 0.30, 1), y)
		c.block([-2.9, -0.7, 1.1, TALL + 1.7], [-2.5, -1.1, 0.7, TALL + 2.1], Color(0.24, 0.15, 0.09, 1), y, true)
	c.block([2.0, 2.16, 0.08, TALL], [2.0, 2.16, 0.08, TALL + 6.5], Color(0.20, 0.17, 0.15, 1), 9.2)
	c.block([x1 + 0.1, x1 + 0.6, 0.35, TALL + 0.35], [x1 + 0.1, x1 + 0.6, 0.35, TALL + 1.0], Color(0.55, 0.05, 0.03, 0.2), DOOR.x + 1.0)
	c.st.append_from(a, 0, Transform3D())
	return c.st.commit()


func _leaf(y: float) -> ArrayMesh:                           # one of its two doors: plates, ribs, the stripes where they meet
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := HALF.x - 1.25
	var w := DOOR.x / 2.0
	c.block([x - 0.25, x, w, 0.0], [x - 0.25, x, w, DOOR.y + 0.1], c.PAINT, w * y)
	for i in 4: c.block([x, x + 0.16, 0.11, 0.0], [x, x + 0.16, 0.11, DOOR.y], Color(0.10, 0.11, 0.10, 1), (0.9 + i * 1.6) * y)
	for h: float in [0.2, 3.3, 6.4]: c.block([x, x + 0.13, w, h], [x, x + 0.13, w, h + 0.25], Color(0.11, 0.12, 0.11, 1), w * y)
	for i in 9: c.block([x, x + 0.18, 0.30, i * 0.78], [x, x + 0.18, 0.30, i * 0.78 + 0.76], Color(0.62, 0.42, 0.05, 1) if i % 2 == 0 else c.DARK, 0.32 * y)
	for i in 5: c.block([x, x + 0.02, 0.35, 0.3], [x, x + 0.02, 0.10, 1.1 + 0.5 * (i * 3 % 4)], Color(0.20, 0.10, 0.05, 1), (1.3 + i * 1.05) * y)      # (rust, from below)
	return c.st.commit()


func _inside() -> ArrayMesh:                                 # the hall behind them, its lamps on
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := HALF.x - 1.6
	var b := -HALF.x + 1.5
	c.mid = Vector3(0, 0, 3.0)
	var wall := Color(0.50, 0.42, 0.28, 1)
	var q := func(p: Vector3, r: Vector3, u: Vector3, v: Vector3, col: Color) -> void:
		c.mid = (p + u) / 2.0 - (Vector3(0, 0, 3.4) - (p + u) / 2.0)      # (seen from within)
		c.quad(p, r, u, v, col)
	q.call(Vector3(x, -8, 0.02), Vector3(x, 8, 0.02), Vector3(b, 8, 0.02), Vector3(b, -8, 0.02), Color(0.30, 0.28, 0.23, 1))
	q.call(Vector3(b, -8, 0), Vector3(b, 8, 0), Vector3(b, 8, 8), Vector3(b, -8, 8), wall)
	for y: float in [8.0, -8.0]: q.call(Vector3(b, y, 0), Vector3(x, y, 0), Vector3(x, y, 8), Vector3(b, y, 8), wall.darkened(0.15))
	for y: float in [4.6, -4.8]: q.call(Vector3(x, y, 0.04), Vector3(x, y + 0.3, 0.04), Vector3(b, y + 0.3, 0.04), Vector3(b, y, 0.04), Color(0.85, 0.58, 0.08, 1))
	for i in 4:                                              # shelves, a bench, what lies on them
		c.block([b + 0.2, b + 1.4, 1.3, 0.0], [b + 0.2, b + 1.4, 1.3, 2.6 + 0.6 * (i % 2)], [Color(0.16, 0.26, 0.28, 1), Color(0.36, 0.17, 0.08, 1), Color(0.24, 0.25, 0.18, 1), Color(0.40, 0.33, 0.20, 1)][i], -5.4 + i * 3.6)
		c.block([b + 0.3, b + 1.3, 0.8, 2.6 + 0.6 * (i % 2)], [b + 0.3, b + 1.3, 0.7, 3.5 + 0.6 * (i % 2)], Color(0.55, 0.50, 0.40, 1).darkened(0.2 * (i % 3)), -5.4 + i * 3.6)
	for a: Array in [[3.2, -3.6, 0.9, 1.5, Color(0.17, 0.27, 0.30, 1)], [1.0, -2.2, 0.7, 1.0, Color(0.52, 0.47, 0.37, 1)], [3.6, 3.4, 1.1, 1.3, Color(0.40, 0.17, 0.07, 1)], [1.2, 3.0, 0.8, 2.0, Color(0.22, 0.25, 0.17, 1)], [0.6, 0.4, 0.6, 0.7, Color(0.60, 0.42, 0.08, 1)]]:
		c.block([a[0] - a[2], a[0] + a[2], a[2], 0.03], [a[0] - a[2], a[0] + a[2], a[2], a[3]], a[4], a[1])
	c.block([b + 3.0, b + 6.0, 0.9, 0.0], [b + 3.0, b + 6.0, 0.9, 1.1], Color(0.30, 0.20, 0.11, 1), -6.0)
	c.block([b + 2.6, b + 5.4, 0.7, 0.0], [b + 2.6, b + 5.4, 0.6, 1.6], Color(0.50, 0.21, 0.07, 1), 6.2)
	return c.st.commit()


func _shadow() -> ArrayMesh:                                 # its outline laid along the sun, in small pieces over the ground
	var sun: Vector3 = g.sun_dir
	var pts := PackedVector2Array()
	for a: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
		var q := _at(a.x * (HALF.x - 0.8), a.y * (HALF.y - 1.6))
		if s.place.z_at(q) < z0 + 4.0: pts.append(_at(a.x * HALF.x, a.y * HALF.y))
		else: q = _at(a.x * (HALF.x - 3.0), a.y * (HALF.y - 3.0))      # (there it goes into the slope)
		var p := q
		for i in 4: p = q - Vector2(sun.x, sun.y) / maxf(sun.z, 0.1) * maxf(z0 + TALL - s.place.z_at(p), 0.0)
		pts.append(p)
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	var at := hull[0].floor()                                  # (cut near the origin: kilometres away the pieces came out with gaps)
	for i in hull.size(): hull[i] -= at
	var box := Rect2(hull[0], Vector2.ZERO)
	for p in hull: box = box.expand(p)
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.set_color(Color(0.03, 0.04, 0.05, 0.60))
	m.set_uv(Vector2(0.5, 0.5))
	var inv := root.transform.affine_inverse()
	for i in ceili(box.size.x / 2.5):
		for j in ceili(box.size.y / 2.5):
			var o := box.position + Vector2(i, j) * 2.5
			for w: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array([o, o + Vector2(2.5, 0), o + Vector2(2.5, 2.5), o + Vector2(0, 2.5)]), hull):
				for k: int in Geometry2D.triangulate_polygon(w): m.add_vertex(inv * (g._w(w[k] + at, s.place.z_at(w[k] + at) + 0.12) as Vector3))
	return m.commit()
