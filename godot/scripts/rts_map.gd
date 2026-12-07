extends Control
## The map as a whole, the way real-time strategy games show theirs: the land seen obliquely by a parallel camera
## (tools/map_render.py: every pixel as wide on the ground, the same detail all over the map). The view moves when
## the pointer is at the window's edge, when dragged, or with the arrows. The wheel zooms about the pointer, from the
## whole map to ZOOM_MAX screen pixels for each of the map's. A small map sits in the corner with the view's frame
## on it; a click there takes the view to that place. M opens it and closes it; Esc closes it too. While it is open
## the flight waits (main.gd).
## The pieces are read when it is first opened: they are large and a flight may never ask for them.

signal closed

const EDGE := 14.0              # px: the pointer this near the window's edge moves the view
const SCROLL := 1200.0          # px a second the view moves then (the screen's, whatever the zoom)
const ZOOM_MAX := 2.0           # screen pixels for one of the map's, at most (the render's own pixels, enlarged)
const STEP := 1.2               # a notch of the wheel: this much nearer or farther
const MINI := 280.0             # px: the small map's width
const PAD := 14.0
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const BACK := Color(0.04, 0.05, 0.06)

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
	ready_to_show = true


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
	var d := Vector2(
			int(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)),
			int(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	if get_window().has_focus() and not (_drag or _mini_drag):
		d += edge_push(get_local_mouse_position())
	if d != Vector2.ZERO:
		move(d.limit_length(1.0) * SCROLL * minf(delta, 0.1))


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
		elif e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_MIDDLE:
			if e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _mini_rect().has_point(e.position):
				_mini_drag = true
				_mini_go(e.position)
			elif e.pressed:
				_drag = true
				_drag_from = e.position
				_drag_o = view_o
			else:
				_drag = false
				_mini_drag = false
	elif e is InputEventMouseMotion:
		if _mini_drag:
			_mini_go(e.position)
		elif _drag:
			view_o = _drag_o + (e.position - _drag_from)
			_clamp()
	elif e is InputEventMagnifyGesture:
		zoom(e.factor, e.position)
	elif e is InputEventPanGesture:
		zoom(pow(1.1, -e.delta.y), e.position)


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey):
		return
	get_viewport().set_input_as_handled()   # (the flight's keys rest while the map is open)
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_M, KEY_ESCAPE:
			closed.emit()
		KEY_HOME, KEY_0:
			view_s = fit
			_clamp()
		KEY_EQUAL, KEY_KP_ADD:
			zoom(STEP, size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom(1.0 / STEP, size / 2.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)


func _text_box(at: Vector2, lines: Array) -> void:   # lines of text on a dark ground, from a top left corner
	var px := 13
	var w := 0.0
	for l: String in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var lh := font.get_height(px) + 2.0
	top.draw_rect(Rect2(at, Vector2(w + 20.0, lh * lines.size() + 12.0)), Color(0, 0, 0, 0.6))
	for k in lines.size():
		top.draw_string(font, at + Vector2(10.0, 6.0 + font.get_ascent(px) + lh * k), lines[k],
				HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK if k == 0 else DIM)


func _draw_top() -> void:
	if not ready_to_show:
		return
	_text_box(Vector2(PAD, PAD), [
			"MAP  ·  %s from the south, %d degrees down  ·  %s m a pixel" % [title, roundi(info.pitch), str(info.mpp)],
			"move: the window's edges, dragging or the arrows  ·  zoom: the wheel  ·  Home: all of it  ·  M or Esc: back"])
	var m := _mini_rect()
	top.draw_rect(m.grow(3.0), Color(0, 0, 0, 0.75))
	if small != null:
		top.draw_texture_rect(small, m, false)
	var a := to_map(Vector2.ZERO).max(Vector2.ZERO)
	var b := to_map(size).min(Vector2(W, H))
	var k := m.size / Vector2(W, H)
	top.draw_rect(Rect2(m.position + a * k, (b - a) * k), Color.WHITE, false, 1.5)
	top.draw_rect(m.grow(3.0), Color(1, 1, 1, 0.3), false, 1.0)
