extends Control
## The map as a whole, the way real-time strategy games show theirs: the land seen obliquely by a parallel camera
## (tools/map_render.py: every pixel as wide on the ground, the same detail all over the map). The view moves when
## the pointer is at the window's edge or when dragged. The wheel zooms about the pointer, from the whole map to
## ZOOM_MAX screen pixels for each of the map's. A small map sits in the corner with the view's frame on it; a click
## there takes the view to that place. M opens it and closes it; Esc closes it too.
## The flight goes on while it is open (its keys fly the probe as ever; the cockpit view's window stays over the map):
## the probe is on it, a mark pointing its way at its height, a dashed line down to its place on the ground, the way
## it has flown behind it; the strip and the thermals' feet (T) laid on the ground. F follows the probe. A click on
## the land picks a target (a right click: none): the place on the ground under the pointer (the ray from the eye,
## followed down to where it meets the ground), shown in the cockpit view (cockpit.gd) and on the instruments.
## The map's pixels and the scene's metres are one frame (map.json: the source project's local metres): a place
## (x east, y north, z up) is at ((x - u0) / mpp, (v0 + size sin(pitch) - (y sin(pitch) + z cos(pitch))) / mpp).
## The pieces are read when it is first opened: they are large and a flight may never ask for them.

signal closed
signal target_set(where: Variant)   # a place on the ground (the scene's x, y, z) picked by a click; null: none

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")

const EDGE := 14.0              # px: the pointer this near the window's edge moves the view
const SCROLL := 1200.0          # px a second the view moves then (the screen's, whatever the zoom)
const ZOOM_MAX := 2.0           # screen pixels for one of the map's, at most (the render's own pixels, enlarged)
const STEP := 1.2               # a notch of the wheel: this much nearer or farther
const MINI := 280.0             # px: the small map's width
const PAD := 14.0
const CLICK := 5.0              # px: a press let go this near where it was is a click, not a drag
const FOLLOW := 5.0             # 1/s: how fast the view comes to the probe when following it
const TRAIL_STEP := 25.0        # m between the points of the way flown
const TRAIL_MOST := 4000        # the points kept (100 km of it)
const RAY_TOP := 3500.0         # m: a click's ray is followed down from this height (over every summit)
const RAY_STEP := 4.0           # m down at a time, then halved to the ground
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const BACK := Color(0.04, 0.05, 0.06)
const PROBE := Color("9ad8ff")
const THERMAL := Color(1.0, 0.91, 0.51)
const TARGET := Color(1.0, 0.45, 0.85)
const WARN := Color("ffcf5a")

var ready_to_show := false      # map.json read
var info := {}                  # map.json: the window on the land (u0, v0, size, pitch, mpp), the pieces
var W := 1                      # the map's pixels
var H := 1
var view_s := 1.0               # screen px for one of the map's
var view_o := Vector2.ZERO      # where the map's top left corner is on the screen
var fit := 1.0                  # view_s with the whole map in the window
var zoom_max := ZOOM_MAX
var title := ""
var font: Font
var world: Node2D               # the pieces
var top: Node2D                 # the small map and the lines of text, over them
var small: ImageTexture
var mouse_in := true            # the pointer in the window (out of it, its edge does not move the view)
var _dir := ""
var _loaded := false
var _drag := false
var _drag_from := Vector2.ZERO
var _drag_o := Vector2.ZERO
var _mini_drag := false
var scene: SceneData            # the flight: its ground (a click laid on it), its strip, its thermals; the probe
var glider: Glider
var show_air := true            # the thermals shown (T)
var follow := false             # the view kept on the probe (F)
var target: Variant = null      # the place picked (the scene's x, y, z), or null
var trail := PackedVector2Array()          # the way flown, at its height (the map's pixels)
var trail_ground := PackedVector2Array()   # and under it, on the ground
var _last := Vector3.INF        # the trail's last point (m)
var _sin := 0.0                 # the map's pitch
var _cos := 1.0
var _strip_px := PackedVector2Array()      # the strip's outline (the map's pixels)
var _thermals_px: Array[Dictionary] = []   # the thermals on the map: their feet's outline, the label's place, the rise
var _press := Vector2.INF       # where the left button went down (a click if it comes up there)


func setup(dir: String, a_font: Font, ui: float, a_title: String) -> void:
	_dir = dir
	font = a_font
	title = a_title
	zoom_max = ZOOM_MAX / ui            # (the window's scaled text: a screen pixel is ui of ours)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world = Node2D.new()
	add_child(world)
	top = Node2D.new()
	top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	top.draw.connect(_draw_top)
	add_child(top)
	resized.connect(_on_resized)
	get_window().mouse_entered.connect(func() -> void: mouse_in = true)
	get_window().mouse_exited.connect(func() -> void: mouse_in = false)
	var text := FileAccess.get_file_as_string(dir.path_join("map.json"))
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if not (data is Dictionary) or not data.has("pieces"):
		return
	info = data
	W = int(info.width)
	H = int(info.height)
	_sin = sin(deg_to_rad(float(info.pitch)))
	_cos = cos(deg_to_rad(float(info.pitch)))
	ready_to_show = true


## The flight it shows: the probe, its scene (the ground a click is laid on, the strip, the thermals).
func attach(a_scene: SceneData, a_glider: Glider) -> void:
	scene = a_scene
	glider = a_glider
	if not ready_to_show:
		return
	if not scene.strip.is_empty():
		var st := scene.strip
		var h := deg_to_rad(st.heading)
		var along := Vector2(sin(h), cos(h))
		var across := Vector2(along.y, -along.x) * maxf(float(st.width) / 2.0, 4.0)
		var half: float = st.length / 2.0
		for c: Vector2 in [along * half + across, along * half - across, -along * half - across, -along * half + across]:
			var q := Vector2(st.x, st.y) + c
			_strip_px.append(map_px(q.x, q.y, scene.ground_at(q.x, q.y)))
	for t in scene.thermals:
		var mid := map_px(t.x, t.y, scene.ground_at(t.x, t.y))
		if not Rect2(0, 0, W, H).grow(t.r).has_point(mid):
			continue
		var foot := PackedVector2Array()
		for n in 24:
			var a := n / 24.0 * TAU
			var x: float = t.x + t.r * cos(a)
			var y: float = t.y + t.r * sin(a)
			foot.append(map_px(x, y, scene.ground_at(x, y)))
		_thermals_px.append({foot = foot, mid = mid, label = "+%.1f" % t.w, strong = clampf((t.w - 1.2) / 3.0, 0.0, 1.0)})


## A place (the scene's metres: x east, y north, z up) as the map's pixel.
func map_px(x: float, y: float, z: float) -> Vector2:
	var mpp := float(info.mpp)
	return Vector2((x - float(info.u0)) / mpp,
			(float(info.v0) + float(info.size) * _sin - (y * _sin + z * _cos)) / mpp)


## The ground the map shows at a pixel of it (the scene's x, y, z): the ray from the eye through it, followed down
## from over every summit to where it first meets the ground. Null outside the map.
func ground_of(p: Vector2) -> Variant:
	if scene == null or not Rect2(0, 0, W, H).has_point(p):
		return null
	var mpp := float(info.mpp)
	var x := float(info.u0) + p.x * mpp
	var v := float(info.v0) + float(info.size) * _sin - p.y * mpp     # y sin(pitch) + z cos(pitch), along the ray
	var z := RAY_TOP
	while z > -500.0:
		if z <= scene.ground_at(x, (v - z * _cos) / _sin):
			var above := z + RAY_STEP
			var below := z
			for n in 12:
				var m := (above + below) / 2.0
				if m <= scene.ground_at(x, (v - m * _cos) / _sin):
					below = m
				else:
					above = m
			var y := (v - below * _cos) / _sin
			return Vector3(x, y, scene.ground_at(x, y))
		z -= RAY_STEP
	return null


## The probe as it is now: its way flown grows (a point every TRAIL_STEP m), the view follows it; drawn again.
func note() -> void:
	if glider == null or not ready_to_show:
		return
	var at := Vector3(glider.x, glider.y, glider.z)
	if _last == Vector3.INF or at.distance_to(_last) >= TRAIL_STEP:
		_last = at
		trail.append(map_px(at.x, at.y, at.z))
		trail_ground.append(map_px(at.x, at.y, scene.ground_at(at.x, at.y)))
		if trail.size() > TRAIL_MOST:
			trail = trail.slice(trail.size() - TRAIL_MOST)
			trail_ground = trail_ground.slice(trail_ground.size() - TRAIL_MOST)
	if visible:
		top.queue_redraw()


func clear_trail() -> void:             # (a new flight: its own way)
	trail.clear()
	trail_ground.clear()
	_last = Vector3.INF


func probe_px() -> Vector2:
	return map_px(glider.x, glider.y, glider.z)


func set_follow(on: bool) -> void:      # the view kept on the probe; turned on, zoomed in if it shows the whole map
	follow = on and glider != null
	if follow:
		if view_s < fit * 1.5:
			view_s = clampf(0.5 * zoom_max, fit, maxf(fit, zoom_max))
		centre_on(probe_px())
	top.queue_redraw()


func set_target(where: Variant) -> void:
	target = where
	target_set.emit(where)
	top.queue_redraw()


func _read() -> void:
	for row: Array in info.pieces:
		for p: Dictionary in row:
			var img := Image.load_from_file(ProjectSettings.globalize_path(_dir.path_join(p.file)))
			if img == null or img.is_empty():
				push_error("the map's piece %s could not be read" % p.file)
				continue
			img.generate_mipmaps()
			var s := Sprite2D.new()
			s.texture = ImageTexture.create_from_image(img)
			s.centered = false
			s.position = Vector2(p.i, p.j)
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			world.add_child(s)
	var img := Image.load_from_file(ProjectSettings.globalize_path(_dir.path_join(info.small)))
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		small = ImageTexture.create_from_image(img)
	_loaded = true


func show_map(on: bool) -> void:
	if on and not ready_to_show:
		return
	if on and not _loaded:
		_read()
		_on_resized()
		view_s = fit                    # the whole map, the first time
		_clamp()
	visible = on
	_drag = false
	_mini_drag = false
	_press = Vector2.INF
	if on and follow:
		centre_on(probe_px())


func _on_resized() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var was := fit
	fit = minf(size.x / W, size.y / H)  # the whole map in the window
	if is_equal_approx(view_s, was) or view_s < fit:
		view_s = fit
	_clamp()


func _clamp() -> void:                  # within the map; where the map is smaller than the window, in its middle
	view_s = clampf(view_s, fit, maxf(fit, zoom_max))
	var room := size - Vector2(W, H) * view_s
	view_o.x = room.x / 2.0 if room.x >= 0.0 else clampf(view_o.x, room.x, 0.0)
	view_o.y = room.y / 2.0 if room.y >= 0.0 else clampf(view_o.y, room.y, 0.0)
	world.position = view_o
	world.scale = Vector2(view_s, view_s)
	top.queue_redraw()


func zoom(k: float, at: Vector2) -> void:   # about a point of the screen: the map's pixel there stays there
	var s0 := view_s
	view_s = clampf(view_s * k, fit, maxf(fit, zoom_max))
	view_o = at - (at - view_o) * view_s / s0
	_clamp()


func move(by: Vector2) -> void:         # the view moved this many screen px (the map the other way)
	view_o -= by
	_clamp()


func centre_on(p: Vector2) -> void:     # a pixel of the map in the window's middle (as near as the map's edges allow)
	view_o = size / 2.0 - p * view_s
	_clamp()


func to_map(at: Vector2) -> Vector2:    # a point of the screen as the map's pixel
	return (at - view_o) / view_s


func edge_push(pointer: Vector2) -> Vector2:   # which way the pointer at the window's edge moves the view
	var d := Vector2.ZERO
	if not mouse_in or not Rect2(Vector2.ZERO, size).grow(1.0).has_point(pointer):
		return d
	if pointer.x < EDGE:
		d.x = -1.0
	elif pointer.x > size.x - EDGE:
		d.x = 1.0
	if pointer.y < EDGE:
		d.y = -1.0
	elif pointer.y > size.y - EDGE:
		d.y = 1.0
	return d


func _process(delta: float) -> void:
	if not visible:
		return
	if (_drag or _mini_drag) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_drag = false
		_mini_drag = false
	var d := Vector2.ZERO               # (the arrows and W S fly the probe: the view moves by the edges and the hand)
	if get_window().has_focus() and not (_drag or _mini_drag):
		d = edge_push(get_local_mouse_position())
	if d != Vector2.ZERO:
		follow = false
		move(d.limit_length(1.0) * SCROLL * minf(delta, 0.1))
	elif follow and glider != null:
		view_o += (size / 2.0 - (view_o + probe_px() * view_s)) * (1.0 - exp(-FOLLOW * minf(delta, 0.1)))
		_clamp()


func _mini_rect() -> Rect2:             # the small map: in the lower left corner
	var w := minf(MINI, size.x * 0.3)
	var h := w * H / W
	return Rect2(PAD, size.y - PAD - h, w, h)


func _mini_go(at: Vector2) -> void:
	var m := _mini_rect()
	centre_on(((at - m.position) / m.size).clamp(Vector2.ZERO, Vector2.ONE) * Vector2(W, H))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		mouse_in = true
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(STEP, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.0 / STEP, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			set_target(null)
		elif e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_MIDDLE:
			if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _mini_rect().has_point(e.position):
				_mini_drag = true
				follow = false
				_mini_go(e.position)
			elif e.pressed:
				_drag = true
				_drag_from = e.position
				_drag_o = view_o
				_press = e.position if e.button_index == MOUSE_BUTTON_LEFT else Vector2.INF
			else:
				if e.button_index == MOUSE_BUTTON_LEFT and _press != Vector2.INF \
						and e.position.distance_to(_press) <= CLICK:     # a click, not a drag: the target there
					var g: Variant = ground_of(to_map(e.position))
					if g != null:
						set_target(g)
				_press = Vector2.INF
				_drag = false
				_mini_drag = false
	elif e is InputEventMouseMotion:
		if _mini_drag:
			_mini_go(e.position)
		elif _drag:
			view_o = _drag_o + (e.position - _drag_from)
			if (e.position - _drag_from).length() > CLICK:
				follow = false
			_clamp()
	elif e is InputEventMagnifyGesture:
		zoom(e.factor, e.position)
	elif e is InputEventPanGesture:
		zoom(pow(1.1, -e.delta.y), e.position)


func _unhandled_key_input(e: InputEvent) -> void:   # its own keys; the others are the flight's, as ever
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_M, KEY_ESCAPE:
			closed.emit()
		KEY_HOME, KEY_0:
			follow = false
			view_s = fit
			_clamp()
		KEY_EQUAL, KEY_KP_ADD:
			zoom(STEP, size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom(1.0 / STEP, size / 2.0)
		KEY_F:
			set_follow(not follow)
		_:
			return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)


func _text_box(at: Vector2, lines: Array, right := false, cols := []) -> Rect2:   # lines of text on a dark ground,
	var px := 13                                                                   # from a top corner (left or right)
	var w := 0.0
	for l: String in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var lh := font.get_height(px) + 2.0
	var r := Rect2(at - Vector2(w + 20.0 if right else 0.0, 0.0), Vector2(w + 20.0, lh * lines.size() + 12.0))
	top.draw_rect(r, Color(0, 0, 0, 0.6))
	for k in lines.size():
		var col: Color = cols[k] if k < cols.size() else (INK if k == 0 else DIM)
		top.draw_string(font, r.position + Vector2(10.0, 6.0 + font.get_ascent(px) + lh * k), lines[k],
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	return r


func _on_screen(p: Vector2) -> Vector2:  # the map's pixel on the screen
	return view_o + p * view_s


func _label(at: Vector2, text: String, col: Color, px := 12) -> void:   # centred on a point, a dark edge
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at - Vector2(w / 2.0, 0.0)
	top.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.7))
	top.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


func _ellipse(at: Vector2, r: Vector2, col: Color, width := 1.5) -> void:
	var pts := PackedVector2Array()
	for n in 25:
		pts.append(at + Vector2(cos(n / 24.0 * TAU) * r.x, sin(n / 24.0 * TAU) * r.y))
	top.draw_polyline(pts, col, width, true)


func _draw_flight() -> void:            # the strip, the thermals, the target, the way flown, the probe
	var xf := Transform2D(0.0, Vector2(view_s, view_s), 0.0, view_o)
	if _strip_px.size() == 4:
		var st := xf * _strip_px
		top.draw_colored_polygon(st, Color(0.85, 0.92, 0.65, 0.5))
		var edge := st.duplicate()
		edge.append(st[0])
		top.draw_polyline(edge, Color(1, 1, 1, 0.9), 1.5, true)
		if view_s < 0.6:
			_label((st[0] + st[2]) / 2.0 + Vector2(0, 22), "strip", Color.WHITE, 11)
	if show_air:
		for t in _thermals_px:
			var foot: PackedVector2Array = xf * t.foot
			top.draw_colored_polygon(foot, Color(THERMAL, 0.14 + 0.12 * t.strong))
			var ring := foot.duplicate()
			ring.append(foot[0])
			top.draw_polyline(ring, Color(THERMAL, 0.75), 1.0 + t.strong, true)
			_label(_on_screen(t.mid) + Vector2(0, 4), t.label, THERMAL, 11)
	var me := _on_screen(probe_px())
	var under := _on_screen(map_px(glider.x, glider.y, scene.ground_at(glider.x, glider.y)))
	if target != null:                  # the target: a pin on its place; a faint line to it from under the probe
		var tp := _on_screen(map_px(target.x, target.y, target.z))
		top.draw_dashed_line(under, tp, Color(TARGET, 0.45), 1.5, 6.0, true, true)
		_ellipse(tp, Vector2(7, 3.5), TARGET, 2.0)
		var head := tp + Vector2(0, -30)
		top.draw_line(tp, head, Color(0, 0, 0, 0.5), 4.0, true)
		top.draw_line(tp, head, TARGET, 2.0, true)
		var dia := PackedVector2Array([head + Vector2(0, -7), head + Vector2(6, 0), head + Vector2(0, 7), head + Vector2(-6, 0)])
		top.draw_colored_polygon(dia, TARGET)
		dia.append(dia[0])
		top.draw_polyline(dia, Color(0, 0, 0, 0.6), 1.0, true)
		var d := Vector2(target.x - glider.x, target.y - glider.y).length()
		_label(head + Vector2(0, -12), "target  ·  " + _far(d), TARGET)
	if trail.size() >= 1:               # the way flown: its track on the ground, faint; at its height, bright
		var tg := xf * trail_ground
		tg.append(under)
		if tg.size() >= 2:
			top.draw_polyline(tg, Color(0, 0, 0, 0.35), 2.0, true)
		var tr := xf * trail
		tr.append(me)
		if tr.size() >= 2:
			top.draw_polyline(tr, Color(0.02, 0.05, 0.08, 0.6), 4.0, true)
			top.draw_polyline(tr, Color(PROBE, 0.9), 2.0, true)
	if glider.agl() > 3.0:              # straight down to its place on the ground (upright on the map, as all that is)
		top.draw_dashed_line(me, under, Color(1, 1, 1, 0.8), 1.5, 5.0, true, true)
		_ellipse(under, Vector2(6, 3), Color(1, 1, 1, 0.85))
	var ahead := _on_screen(map_px(glider.x + sin(glider.hdg) * 50.0, glider.y + cos(glider.hdg) * 50.0, glider.z)) - me
	var turn := ahead.angle() if ahead.length() > 0.01 else -PI / 2.0
	var shape := PackedVector2Array([Vector2(15, 0), Vector2(-9, 9), Vector2(-4, 0), Vector2(-9, -9)])
	top.draw_set_transform(me, turn, Vector2.ONE)
	var rim := shape.duplicate()
	rim.append(shape[0])
	top.draw_polyline(rim, Color(0, 0, 0, 0.7), 4.0, true)
	top.draw_colored_polygon(shape, PROBE if glider.state != Glider.CRASHED else WARN)
	top.draw_polyline(rim, Color.WHITE, 1.2, true)
	top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var tag := "probe 45" if glider.agl() <= 3.0 else "probe 45  ·  %d m" % roundi(glider.agl())
	_label(me + Vector2(0, -18), tag, Color.WHITE)
	if not Rect2(Vector2.ZERO, size).has_point(me):   # out of the view: an arrow at its edge, its way
		var e := Vector2(clampf(me.x, 22.0, size.x - 22.0), clampf(me.y, 22.0, size.y - 22.0))
		top.draw_set_transform(e, (me - e).angle(), Vector2.ONE)
		top.draw_colored_polygon(PackedVector2Array([Vector2(13, 0), Vector2(-8, 9), Vector2(-8, -9)]), PROBE)
		top.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_label(e + (Vector2(0, 26) if e.y < size.y / 2.0 else Vector2(0, -16)), "probe", PROBE, 11)


func _probe_lines() -> Array:           # the probe's state, for the box in the upper right corner
	var g := glider
	var state := "in the air"
	if g.state == Glider.CRASHED:
		state = "lost: " + g.why
	elif g.state != Glider.AIR:
		state = "on the ground"
	var lines := ["PROBE 45  ·  " + state,
			"%d m  ·  %d m above the ground" % [roundi(g.z), roundi(g.agl())],
			"%d km/h  ·  climb %s%.1f m/s  ·  heading %03d°" % [roundi(g.v * Glider.KMH), "+" if g.vz >= 0.0 else "−",
					absf(g.vz), roundi(rad_to_deg(g.hdg)) % 360]]
	if target != null:
		var d := Vector2(target.x - g.x, target.y - g.y)
		var bearing := fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)
		var over: float = g.z - target.z
		var glide := "below it" if over <= 0.0 else "glide 1:%d" % mini(999, roundi(d.length() / over))
		lines.append("target %s at %03d°  ·  %s" % [_far(d.length()), roundi(bearing) % 360, glide])
	return lines


func _draw_top() -> void:
	if not ready_to_show:
		return
	if glider != null and scene != null:
		_draw_flight()
	_text_box(Vector2(PAD, PAD), [
			"MAP  ·  %s from the south, %d degrees down  ·  %s m a pixel  ·  the flight goes on" % [title,
					roundi(info.pitch), str(info.mpp)],
			"click: the target (right click: none)  ·  F: follow the probe%s  ·  G: the cockpit view on the target" % [
					" (on)" if follow else ""],
			"move: dragging, the window's edges  ·  zoom: the wheel  ·  Home: all of it  ·  M or Esc: back"])
	if glider != null:
		var lines := _probe_lines()
		var cols := [PROBE, INK, INK, TARGET]
		_text_box(Vector2(size.x - PAD, PAD), lines, true, cols)
	var m := _mini_rect()
	top.draw_rect(m.grow(3.0), Color(0, 0, 0, 0.75))
	if small != null:
		top.draw_texture_rect(small, m, false)
	var a := to_map(Vector2.ZERO).max(Vector2.ZERO)
	var b := to_map(size).min(Vector2(W, H))
	var k := m.size / Vector2(W, H)
	top.draw_rect(Rect2(m.position + a * k, (b - a) * k), Color.WHITE, false, 1.5)
	top.draw_rect(m.grow(3.0), Color(1, 1, 1, 0.3), false, 1.0)
	if target != null:
		var tp := m.position + map_px(target.x, target.y, target.z).clamp(Vector2.ZERO, Vector2(W, H)) * k
		top.draw_circle(tp, 3.5, TARGET)
	if glider != null:
		var pp := m.position + probe_px().clamp(Vector2.ZERO, Vector2(W, H)) * k
		top.draw_circle(pp, 4.5, Color(0, 0, 0, 0.7))
		top.draw_circle(pp, 3.0, PROBE)
