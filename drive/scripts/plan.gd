extends RefCounted
## What is known of the zone and what is to be done in it (Adrian: the scout's "census of the houses"; then "the balls clear the zone after the clearing plan:
## all is reckoned by the corporation, to the millimetre, what is felled and what not. The operator does not decide; perhaps which house is built first").
## Tab: the map: the archive's roads, those the scout has seen, the houses found, the forest in parcels, numbered in the order they are felled. A click on a
## house: this one first. P: the round drones carry the plan out, parcel by parcel, those the machine stands near enough to. Smoke rises from the houses
## built. And all of it is kept when the game is closed (user://magura.save, one file for each place).

const Scout := preload("res://scripts/scout.gd")
const Finds := preload("res://scripts/finds.gd")
const Bunker := preload("res://scripts/bunker.gd")
const REACH := 130.0                     # m from the machine to a parcel its drones can go to
const SHED := 12.0                       # m2, a quarter of its ground: smaller ones are sheds
const FILE := "user://magura.save"
const AMBER := Color(1.0, 0.72, 0.25)
const PALE := Color(0.88, 0.92, 0.90)

var g: Node
var s: RefCounted                        # spider.gd
var place: RefCounted                    # wide.gd
var scout: RefCounted
var bunker: Bunker                       # where the machine is given its parts
var finds: Finds                         # what lies about, to be found
var file := FILE                         # where this place is kept
var known := {}                          # a house of spider.gd -> when it was found (s)
var of := {}                             # a house of spider.gd -> its number among houses.all
var first := -1                          # the house (of houses.all) the operator has chosen
var on := false                          # the plan is being carried out
var order: Array[Vector2i] = []          # the parcels, in the plan's order
var order_for := -2                      # (reckoned for this house)
var total := 0
var clock := 0.0
var since := 0.0
var kept := 0.0
var far_told := -99.0
var smoke := {}                          # a house of houses.all -> its smoke
var tiled := false                       # the place is made of tiles (tools/join.py): it grows
var keeps := false                       # (saved by itself: only in the game played, not in a trial)
var asked := -99.0                       # (N pressed once)
var map := Control.new()
var marks := Control.new()
var line := Label.new()
var pic: Texture2D
var font: Font


func _init(game: Node) -> void:
	g = game
	s = g.spider
	place = g.place
	scout = Scout.new(s, self)
	for i in place.houses.all.size(): for h: Variant in place.houses.all[i].homes: of[int(h)] = i
	var layer := CanvasLayer.new()
	g.add_child(layer)
	font = ThemeDB.fallback_font
	for c: Control in [marks, map]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(c)
	marks.draw.connect(_marks)
	map.draw.connect(_map)
	map.visible = false
	line.position = Vector2(24, 78)
	line.add_theme_font_size_override("font_size", 17)
	line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	line.add_theme_constant_override("outline_size", 6)
	layer.add_child(line)
	total = place.wood.parcels.size()
	if g.place_dir.get_file() != "magura_sat": file = "user://%s.save" % g.place_dir.get_file()
	if FileAccess.file_exists(g.place_dir + "/made.json"):       # (a place made in the studio: deleted and made anew, it begins anew)
		var made: Variant = JSON.parse_string(FileAccess.get_file_as_string(g.place_dir + "/made.json"))
		if made is Dictionary and made.has("born"): file = "user://%s_%d.save" % [g.place_dir.get_file(), int(made.born)]
		tiled = made is Dictionary and made.has("tiles")
	finds = Finds.new(self, layer)
	bunker = Bunker.new(self, layer)


# --- the census

func found(h: int) -> void:
	if h == s.bunker or known.has(h) or s.homes[h * 6 + 2] * s.homes[h * 6 + 3] < SHED and not of.has(h): return
	known[h] = clock
	if of.has(h): for o: Variant in place.houses.all[of[h]].homes: known[int(o)] = clock


## the houses found, those of one building once: [how many, how many can be built now, how many of them are finished]
func census() -> Array:
	var got := {}
	var n := 0
	for h: int in known:
		if of.has(h): got[of[h]] = true
		else: n += 1
	var done := 0
	for i: int in got: done += int(place.houses.all[i].stage == place.houses.DONE)
	return [n + got.size(), got.size(), done]


func _seen(i: int) -> bool: return place.houses.all[i].homes.any(func(h: Variant) -> bool: return known.has(int(h)))


func choose(i: int) -> void:
	first = i
	s.rolls.tell("This house first: the plan is reckoned again")


# --- the clearing plan

func _reckon() -> void:                                      # the chosen house's parcel first, then outwards from it
	order_for = first
	var from: Vector2 = place.houses.all[first].at if first >= 0 else g.pos
	order.assign(place.wood.parcels.keys())
	var size: float = place.wood.PARCEL
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return ((Vector2(a) + Vector2(0.5, 0.5)) * size).distance_squared_to(from) < ((Vector2(b) + Vector2(0.5, 0.5)) * size).distance_squared_to(from))


func felled() -> int:
	var n := 0
	for k: Vector2i in place.wood.parcels: n += int(place.wood.parcels[k] <= 0)
	return n


func change() -> void:                                       # (P)
	if not on and census()[0] == 0:
		s.rolls.tell("No plan yet: first the census. Z: the scout")
		return
	on = not on
	far_told = -99.0
	if not on: s.balls.leave()
	s.rolls.tell("The clearing plan: the drones begin" if on else "The clearing plan: stopped")


func _next() -> void:
	var b: RefCounted = s.balls
	if not b.job.is_empty() or b.out or not b.balls.all(func(o: Dictionary) -> bool: return o.now == b.IN and o.wait <= 0.0): return
	if order_for != first or order.is_empty(): _reckon()
	var size: float = place.wood.PARCEL
	# the woods over the chosen house, when its own parcel is open
	if first >= 0 and place.houses.all[first].stage == 0 and place.houses.all[first].at.distance_to(g.pos) < REACH and place.wood.parcels.get(Vector2i((place.houses.all[first].at / size).floor()), 0) <= 0:
		b.cut(first)
		return
	var near := INF
	var left := 0
	for k in order:
		if place.wood.parcels[k] <= 0: continue
		left += 1
		var d: float = ((Vector2(k) + Vector2(0.5, 0.5)) * size).distance_to(g.pos)
		near = minf(near, d)
		if d < REACH:
			b.parcel(k)
			return
	if left == 0:
		on = false
		s.rolls.tell("The clearing plan is carried out")
	elif clock - far_told > 12.0:
		far_told = clock
		s.rolls.tell("The next parcel is %d m away: bring the machine nearer" % near)


func step(dt: float) -> void:
	clock += dt
	scout.step(dt)
	finds.step(dt)
	bunker.step(dt)
	since += dt
	if since < 0.5: return
	since = 0.0
	if on: _next()
	_smoke()
	if keeps and clock - kept > 15.0:
		kept = clock
		save(file)
		bunker.keep()


# --- life comes back

func _smoke() -> void:
	for i in place.houses.all.size():
		var h: Dictionary = place.houses.all[i]
		var lit: bool = h.stage == place.houses.DONE and place.lost
		if lit and not smoke.has(i): smoke[i] = _chimney(int(h.homes[0]))
		if smoke.has(i): smoke[i].emitting = lit


func _chimney(h: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = g.dust.mesh
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/smoke.gdshader")
	m.render_priority = 5
	p.material_override = m
	p.local_coords = false
	p.amount = 40
	p.lifetime = 9.0
	p.preprocess = 0.0
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 7.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0.22, 0.0, -0.05)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.0
	var c := Curve.new()
	c.add_point(Vector2(0, 0.25)); c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	var r := Gradient.new()
	r.offsets = PackedFloat32Array([0.0, 0.10, 0.45, 1.0])
	r.colors = PackedColorArray([Color(0.90, 0.90, 0.92, 0.0), Color(0.90, 0.90, 0.92, 0.55), Color(0.88, 0.90, 0.93, 0.30), Color(0.86, 0.89, 0.93, 0.0)])
	p.color_ramp = r
	g.add_child(p)
	var at := Vector2(s.homes[h * 6], s.homes[h * 6 + 1])
	p.position = g._w(at, s._top(h) + 0.5)
	return p


# --- kept

func _homes() -> int: return s.homes.size() - (6 if bunker.here else 0)      # (the bunker is not of the map)


func save(file: String) -> bool:
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null: return false
	var roads := {}
	for k: Vector2i in place.done: roads[k] = place.done[k][0].get_data()
	f.store_var({"v": 1, "trees": place.wood.count, "up": place.wood.up.compress(FileAccess.COMPRESSION_DEFLATE), "roads": roads, "stages": place.houses.all.map(func(h: Dictionary) -> int: return h.stage),
		"names": place.houses.all.map(func(h: Dictionary) -> String: return h.name), "timber": place.houses.timber, "known": known.keys(), "known_at": known.keys().map(_at_home), "been": scout.been.keys(), "first": first, "on": on,
		"pos": g.pos, "yaw": g.yaw, "freight": g.freight, "boxes": s.crates.kept(), "got": place.houses.all.map(func(h: Dictionary) -> float: return h.got), "homes": _homes(), "finds": finds.kept()})
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(file + ".new"), ProjectSettings.globalize_path(file)) == OK


func _at_home(h: int) -> Vector2: return Vector2(s.homes[h * 6], s.homes[h * 6 + 1])


## as it was left; false: there is nothing kept, or it is of another map
func load_(file: String) -> bool:
	if not FileAccess.file_exists(file): return false
	var f := FileAccess.open(file, FileAccess.READ)
	var d: Variant = f.get_var()
	if not d is Dictionary or d.get("v") != 1 or d.trees != place.wood.count or d.homes != _homes() and not (tiled and d.has("known_at")) or d.names != place.houses.all.map(func(h: Dictionary) -> String: return h.name): return false
	if place.wood.count: place.wood.restore(d.up.decompress(place.wood.count, FileAccess.COMPRESSION_DEFLATE))
	place.done.clear()
	for k: Vector2i in d.roads:
		var im := Image.create_from_data(place.DONE, place.DONE, false, Image.FORMAT_RG8, d.roads[k])
		place.done[k] = [im, ImageTexture.create_from_image(im)]
		if place.laid.get(k) != null: place.laid[k].mat.set_shader_parameter("done_t", place.done[k][1])
	for i in d.stages.size(): place.houses.put(i, d.stages[i])
	if d.has("got"): for i in d.got.size(): place.houses.all[i].got = d.got[i]
	place.houses.timber = d.timber
	known.clear()
	if d.homes == _homes():
		for h: int in d.known: known[h] = -99.0
	else:                                                        # (tiles came to the map since: the houses found, by where they stand)
		var there := {}
		for h in _homes() / 6: there[Vector2i((_at_home(h) * 4.0).round())] = h
		for q: Vector2 in d.known_at:
			var k := Vector2i((q * 4.0).round())
			if there.has(k): known[there[k]] = -99.0
	scout.been.clear()
	for c: Vector2i in d.been: scout.been[c] = true
	first = d.first
	order_for = -2
	on = d.on
	g.pos = d.pos
	g.yaw = d.yaw
	g.vel = Vector2.ZERO
	g.freight = d.freight
	s.crates.again(d.get("boxes"))
	finds.again(d.get("finds"))
	s.load_()
	s.balls.reset()
	s.balls.middle = Vector2.INF
	scout.reset()
	s.round_at = Vector2.INF
	s.put()
	place.again()
	return true


## all as at the first
func anew() -> void:
	place.done.clear()
	for k: Vector2i in place.laid: if place.laid[k] != null: place.laid[k].mat.set_shader_parameter("done_t", null)
	place.lose(true)
	place.wood.stand(true)
	place.houses.ruin(true)
	s.crates.only()
	s.crates.fill(s.crates.MOST)
	finds.forget()
	bunker.forget()
	place.again()
	forget()


## where a game begins: at the forest's edge, by the first parcels (Adrian: "why am I so far from the parcels, it takes me 100 years to test"); far: on the
## old road from Zarnesti, where the zone does (place.json: "gate"), towards the village
func gate(far := false) -> void:
	if far and place.d.has("gate"):
		var i := int(place.d.gate)
		g.yaw = (place.loop[i - 6] - place.loop[i]).angle()
		_set_down(place.loop[i])
		return
	if place.d.has("begin"):
		g.yaw = place.d.begin[2]
		_set_down(Vector2(place.d.begin[0], place.d.begin[1]))
		return
	var i: int = place.wood.edge(place.loop, int(place.d.start))
	g.yaw = (place.loop[(i + 2) % place.loop.size()] - place.loop[i]).angle()
	_set_down(place.loop[i])


func _set_down(p: Vector2) -> void:
	g.pos = p
	g.vel = Vector2.ZERO
	s.balls.reset()
	s.balls.middle = Vector2.INF
	scout.reset()
	s.round_at = Vector2.INF
	s.put()


func forget() -> void:
	known.clear()
	scout.been.clear()
	scout.reset()
	s.balls.reset()
	s.balls.middle = Vector2.INF
	first = -1
	order_for = -2
	on = false


# --- what is shown

func key(k: int) -> bool:                                    # (drive.gd: is it one of these?)
	if bunker.key(k): return true
	match k:
		KEY_Z: scout.change()
		KEY_L: finds.listen()
		KEY_E: return finds.take()
		KEY_P: change()
		KEY_TAB:
			map.visible = not map.visible
			finds.card.visible = false
			bunker._close()
		KEY_N:
			if not map.visible: return false
			if clock - asked < 4.0:
				asked = -99.0
				anew()
				gate()
				s.rolls.tell("A new game")
			else:
				asked = clock
				s.rolls.tell("N once more: all begins anew")
		_: return false
	return true


func draw() -> void:
	scout.draw()
	finds.draw()
	bunker.draw()
	var c := census()
	var say := PackedStringArray()
	if scout.now != Scout.IN: say.append("Scout: %d m left" % maxf(scout.left, 0.0) if scout.now == Scout.OUT else "Scout: on its way back")
	say.append("Census: %d houses" % c[0] if c[0] else "No census yet")
	if total > 0: say.append("Forest: %d of %d parcels felled%s" % [felled(), total, "" if on else ", the plan waits (P)"])
	if place.houses.timber > 0.0: say.append("Timber: %d m³" % roundi(place.houses.timber))
	line.visible = not map.visible
	line.text = "   ·   ".join(say) + "\n" + finds.line()
	marks.queue_redraw()
	if map.visible: map.queue_redraw()


func _status(h: int) -> Array:                               # a house's colour, what it is
	if not of.has(h): return [Color(0.62, 0.68, 0.70), ""]
	var st: int = place.houses.all[of[h]].stage
	return [[Color(0.88, 0.34, 0.24), Color(0.94, 0.50, 0.26), Color(0.98, 0.76, 0.30), Color(0.96, 0.90, 0.48), Color(0.45, 0.86, 0.50)][st], place.houses.STAGES[st]]


func _corners(h: int, more := 0.6) -> PackedVector2Array:
	var got := PackedVector2Array()
	var c := Vector2(s.homes[h * 6], s.homes[h * 6 + 1])
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
		got.append(c + (q * Vector2(s.homes[h * 6 + 2] + more, s.homes[h * 6 + 3] + more)).rotated(s.homes[h * 6 + 4]))
	return got


## on the game's own picture: what the scout sees now, the house chosen
func _marks() -> void:
	if map.visible: return
	var pt := func(p: Vector2, z: float) -> Vector2: return g.cam.unproject_position(g._w(p, z))
	if scout.now == Scout.OUT:
		var ring := PackedVector2Array()
		for i in 49:
			var p: Vector2 = scout.pos + Vector2.from_angle(TAU * i / 48.0) * Scout.SEES * 0.8
			ring.append(pt.call(p, place.z_at(p)))
		marks.draw_polyline(ring, Color(AMBER, 0.35), 1.5, true)
	for h: int in known:
		var age: float = clock - known[h]
		var mine: bool = of.has(h) and of[h] == first and place.houses.all[first].stage < place.houses.DONE
		if age > 7.0 and not mine: continue
		var a := 0.9 if mine else clampf((7.0 - age) / 2.0, 0.0, 1.0)
		var box := PackedVector2Array()
		for p in _corners(h, 1.0 + 6.0 * maxf(0.0, 1.0 - age * 2.5)): box.append(pt.call(p, place.z_at(p)))
		var col: Color = _status(h)[0]
		marks.draw_polyline(box, Color(0, 0, 0, a * 0.5), 5.0, true)
		marks.draw_polyline(box, Color(col, a), 2.2, true)
		if mine: _text(marks, pt.call(Vector2(s.homes[h * 6], s.homes[h * 6 + 1]), place.z_at(Vector2(s.homes[h * 6], s.homes[h * 6 + 1])) + 14.0), "first", 15, Color(col, a), true)
	for b: Dictionary in s.crates.standing():                # (what is left in a container)
		if b.has > 0.0: _text(marks, pt.call(b.pos, place.z_at(b.pos) + 5.5), "%.1f t" % b.has, 15, AMBER, true)
	finds.marks(marks, pt)
	bunker.marks(marks, pt)


func _text(on_: Control, p: Vector2, t: String, size: int, col: Color, mid := false) -> void:
	if mid: p.x -= font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	on_.draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.75 * col.a))
	on_.draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _frame() -> Array:                                      # the map on the screen: its rectangle, what of the place it shows (u, v: its south-west), px a metre
	var all := map.get_viewport_rect().size
	var h := all.y - 120.0
	var w := minf(all.x - 120.0 - 330.0, h * 1.5)
	var r := Rect2((all.x - w - 330.0) / 2.0, 60.0, w, h)
	var me: Vector2 = g._uv(g.pos)
	var there: Vector2 = g._uv(Vector2(place.wood.round_.x, place.wood.round_.y)) if place.wood.count else me
	var hold := Rect2(me, Vector2.ZERO).expand(there).grow_individual(210, 150, 210, 150)      # (the machine and the forest, both, and what was heard or found)
	for q: Vector2 in finds.spread(): hold = hold.merge(Rect2(q, Vector2.ZERO).grow(90))
	var c := hold.get_center()
	var across := maxf(760.0, maxf(hold.size.x, hold.size.y * w / h))
	return [r, c - Vector2(across, across * h / w) / 2.0, w / across]


func _on_map(f: Array, p: Vector2) -> Vector2:
	var q: Vector2 = (g._uv(p) - f[1]) * f[2]
	return Vector2(f[0].position.x + q.x, f[0].end.y - q.y)


func _map() -> void:
	if pic == null: pic = ImageTexture.create_from_image(place._image(place.d.dir + "/far.webp"))
	var f := _frame()
	var r: Rect2 = f[0]
	map.draw_rect(Rect2(Vector2.ZERO, map.get_viewport_rect().size), Color(0.02, 0.03, 0.03, 0.62))
	var k := float(pic.get_width()) / float(place.d.far[2])
	var src := Rect2((f[1].x - place.d.far[0]) * k, (place.d.far[1] + place.d.far[3] - f[1].y - r.size.y / f[2]) * k, r.size.x / f[2] * k, r.size.y / f[2] * k)
	map.draw_texture_rect_region(pic, r, src, Color(0.42, 0.50, 0.48))
	map.draw_rect(r, Color(AMBER, 0.5), false, 1.5)
	var inside := r.grow(-3)
	# the forest, by parcels
	var size: float = place.wood.PARCEL
	if order_for != first or order.is_empty(): _reckon()
	var n := 0
	var busy: Variant = s.balls.job.get("parcel")
	for c in order:
		var left: int = place.wood.parcels[c]
		if left <= 0: continue
		n += 1
		var box := PackedVector2Array()
		for q: Vector2 in [Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.98, 0.98), Vector2(0.02, 0.98)]: box.append(_on_map(f, (Vector2(c) + q) * size))
		if not inside.has_point(box[0]) or not inside.has_point(box[2]): continue
		map.draw_colored_polygon(box, Color(0.16, 0.42, 0.20, 0.15 + 0.35 * minf(1.0, left / 120.0)))
		box.append(box[0])
		map.draw_polyline(box, Color(AMBER, 0.95) if busy != null and busy == c else Color(0.45, 0.75, 0.45, 0.35), 2.5 if busy != null and busy == c else 1.0)
		if known.size() and n <= 99: _text(map, (box[0] + box[2]) / 2.0 + Vector2(0, 5), str(n), 14, Color(0.80, 0.95, 0.80, 0.75), true)
	# the roads: the archive's, and what the scout has seen of them
	for road: Array in place.d.roads:
		var was := Vector2.INF
		for q: Array in road:
			var p := Vector2(q[0], q[1])
			var a := _on_map(f, p)
			if was != Vector2.INF and inside.has_point(a) and inside.has_point(_on_map(f, was)):
				var seen: bool = scout.been.has(scout._cell(p)) or scout.been.has(scout._cell(was))
				var st: int = place.state_at((p + was) / 2.0) if seen else 0
				if seen: map.draw_line(_on_map(f, was), a, [AMBER, AMBER, Color(0.80, 0.55, 0.38), PALE][st], 3.0, true)
				else: map.draw_dashed_line(_on_map(f, was), a, Color(PALE, 0.32), 1.2, 5.0)
			was = p
	for h: int in known:
		var box := PackedVector2Array()
		for p in _corners(h, 1.5): box.append(_on_map(f, p))
		if not inside.has_point(box[0]) or not inside.has_point(box[2]): continue
		map.draw_colored_polygon(box.slice(0, 4), _status(h)[0])
		if of.has(h) and of[h] == first: map.draw_arc(_on_map(f, Vector2(s.homes[h * 6], s.homes[h * 6 + 1])), 17.0, 0, TAU, 32, AMBER, 2.5, true)
	var me := _on_map(f, g.pos)
	var to := (_on_map(f, g.pos + Vector2.from_angle(g.yaw) * 10.0) - me).normalized()
	map.draw_colored_polygon(PackedVector2Array([me + to * 13, me - to * 8 + to.orthogonal() * 8, me - to * 8 - to.orthogonal() * 8]), Color(1.0, 0.45, 0.12))
	for b: Dictionary in s.crates.standing(): map.draw_rect(Rect2(_on_map(f, b.pos) - Vector2(5, 4), Vector2(10, 8)), AMBER)
	for b: Dictionary in s.balls.balls: if b.now != s.balls.IN: map.draw_circle(_on_map(f, b.pos), 4.0, Color(1.0, 0.62, 0.10))
	if scout.now != Scout.IN: map.draw_circle(_on_map(f, scout.pos), 5.0, Color(1, 1, 1))
	finds.on_map(map, f)
	bunker.on_map(map, f)
	# beside it
	var x := r.end.x + 28.0
	var y := r.position.y + 22.0
	var c := census()
	_text(map, Vector2(x, y), "MAGURA" if place.houses.all.size() else "THE DAM", 26, PALE)
	y += 34
	for t: Array in [["Census", "%d houses found" % c[0]], ["", "%d with building plans, %d finished" % [c[1], c[2]]], ["Forest", "%d of %d parcels felled" % [felled(), total]], ["Timber", "%d m³" % roundi(place.houses.timber)],
			["Plan", "being carried out" if on else "waits"], ["First", place.houses.STAGES[place.houses.all[first].stage] if first >= 0 else "click a house"]]:
		_text(map, Vector2(x, y), t[0], 16, AMBER)
		_text(map, Vector2(x + 72, y), t[1], 16, PALE)
		y += 25
	if finds.all.size():
		_text(map, Vector2(x, y), "Found", 16, AMBER)
		_text(map, Vector2(x + 72, y), "%d of %d; click one to read it" % [finds.all.size() - finds.left().size(), finds.all.size()], 16, PALE)
		y += 25
	y += 16
	for i in 5:
		map.draw_rect(Rect2(x, y - 11, 13, 13), [Color(0.88, 0.34, 0.24), Color(0.94, 0.50, 0.26), Color(0.98, 0.76, 0.30), Color(0.96, 0.90, 0.48), Color(0.45, 0.86, 0.50)][i])
		_text(map, Vector2(x + 24, y), place.houses.STAGES[i], 15, PALE)
		y += 22
	map.draw_rect(Rect2(x, y - 11, 13, 13), Color(0.62, 0.68, 0.70))
	_text(map, Vector2(x + 24, y), "no building plans yet", 15, PALE)
	y += 40
	for t: String in ["Z   the scout, along the roads", "L   listen for what calls", "P   the clearing plan, on and off", "click   this house first", "N   a new game", "Tab   close"]:
		_text(map, Vector2(x, y), t, 15, Color(PALE, 0.75))
		y += 22


func click(p: Vector2) -> bool:
	if not map.visible: return false
	var f := _frame()
	if finds.click(f, p): return true
	var best := -1
	var least := 26.0
	for i in place.houses.all.size():
		var d := _on_map(f, place.houses.all[i].at).distance_to(p)
		if _seen(i) and d < least: least = d; best = i
	if best >= 0: choose(best)
	return true
