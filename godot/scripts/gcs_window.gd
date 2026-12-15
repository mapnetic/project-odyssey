extends Control
## A window of the ground station (desk.gd; Adrian, 14 Dec 2026: "everything is on a remote desktop, so the windows
## can be interactive, move"; docs/ground_station/GROUND_STATION.md): square and grey, a title bar with its name and
## its source, moved by its title, resized by its edges, snapped to the desk's edges and to the other windows, filled
## over the desk (its square, or a double click on its title) and back, put away to the taskbar (its line). What it
## shows lies in its body.

signal put_away                         # its line was clicked: hidden, to the taskbar
signal changed                          # moved, resized, filled or back (the desk keeps the layout)

const TITLE := 24.0                     # px: its title bar
const EDGE := 4.0                       # px: its frame round the body (pulled to resize it)
const GRIP := 6.0                       # px: a press this near an edge pulls it
const SNAP := 10.0                      # px: an edge this near another (the desk's, another window's) goes to it
const SMALLEST := Vector2(260.0, 160.0)
const BUTTON := 30.0                    # px: a title bar button's width
const BACK := Color("17191d")
const BAR := Color("202328")
const LINE := Color("3d424a")
const LINE_DIM := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const SELECTED := Color("4ea3e0")
const LEFT := 1
const RIGHT := 2
const TOP := 4
const BOTTOM := 8
const MOVE := 16

var title := ""                         # its name (capitals), and where what it shows comes from
var source := ""
var body: Control                       # what it shows
var desk: Control                       # (its area, the others to snap to)
var maxed := false                      # filling the desk
var fixed := false                      # where it is for good (the map's screen's map): no buttons, not filled, not moved
var active := false                     # the one in front: its title bar marked
var font: Font
var _before := Rect2()                  # where it was before it filled the desk
var _grab := 0
var _grab_from := Vector2.ZERO
var _grab_rect := Rect2()
var _hover := ""


func _init(a_title: String, a_source := "") -> void:
	title = a_title
	source = a_source
	mouse_filter = Control.MOUSE_FILTER_STOP
	body = Control.new()
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(body)
	resized.connect(_lay_body)
	font = ThemeDB.fallback_font


func _lay_body() -> void:
	body.position = Vector2(EDGE, TITLE)
	body.size = (size - Vector2(2.0 * EDGE, TITLE + EDGE)).max(Vector2.ONE)
	queue_redraw()


## Put at a place on the desk, kept inside its area, on whole screen pixels.
func set_rect(r: Rect2) -> void:
	var area: Rect2 = desk.work_area()
	var s := r.size.clamp(SMALLEST.min(area.size), area.size)
	var p := r.position.clamp(area.position, area.end - s)
	var ui: float = desk.ui
	position = (p * ui).round() / ui
	size = (s * ui).round() / ui
	_lay_body()


func set_maxed(on: bool) -> void:
	if on == maxed:
		return
	maxed = on
	if on:
		_before = Rect2(position, size)
		set_rect(desk.work_area())
	else:
		set_rect(_before)
	changed.emit()


func refit() -> void:                   # the desk's area changed (the game's window resized)
	set_rect(desk.work_area() if maxed else Rect2(position, size))


func _draw() -> void:
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_rect(Rect2(0, 0, w, TITLE), BAR)
	draw_line(Vector2(0, TITLE - 0.5), Vector2(w, TITLE - 0.5), LINE_DIM, 1.0)
	if active:
		draw_rect(Rect2(0, 0, w, 2), SELECTED)
	var x := 10.0
	draw_rect(Rect2(x, TITLE / 2.0 - 4.0, 8, 8), SELECTED if active else DIM, false, 1.0)
	x += 16.0
	draw_string(font, Vector2(x, TITLE / 2.0 + 4.5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	x += font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	var room := w - (0.0 if fixed else 2.0 * BUTTON) - x - 8.0
	if source != "" and room > 30.0:
		draw_string(font, Vector2(x, TITLE / 2.0 + 4.5), source, HORIZONTAL_ALIGNMENT_LEFT, room, 11, DIM)
	for k in 2:                         # the buttons: fill (or back), put away
		if fixed:
			break
		var bx := w - BUTTON * (2 - k)
		var which: String = ["fill", "away"][k]
		if _hover == which:
			draw_rect(Rect2(bx, 0, BUTTON, TITLE - 1), Color(1, 1, 1, 0.07))
		draw_line(Vector2(bx + 0.5, 0), Vector2(bx + 0.5, TITLE - 1), LINE_DIM, 1.0)
		var c := Vector2(bx + BUTTON / 2.0, TITLE / 2.0)
		if which == "away":
			draw_line(c + Vector2(-5, 0.5), c + Vector2(5, 0.5), DIM, 1.0)
		elif maxed:
			draw_rect(Rect2(c + Vector2(-5, -2), Vector2(7, 7)), DIM, false, 1.0)
			draw_polyline(PackedVector2Array([c + Vector2(-2, -2), c + Vector2(-2, -5), c + Vector2(5, -5),
					c + Vector2(5, 2), c + Vector2(2, 2)]), DIM, 1.0)
		else:
			draw_rect(Rect2(c + Vector2(-5, -5), Vector2(10, 10)), DIM, false, 1.0)
	draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1, 1)), Color("58606b") if active else LINE, false, 1.0)
	if not maxed:                       # (the corner that resizes it)
		for k in 3:
			var o := 3.0 + 3.0 * k
			draw_line(Vector2(w - o, size.y - 2), Vector2(w - 2, size.y - o), LINE, 1.0)


func _edges_at(p: Vector2) -> int:
	if maxed:
		return 0
	var e := 0
	if p.x < GRIP:
		e |= LEFT
	elif p.x > size.x - GRIP:
		e |= RIGHT
	if p.y < 3.0:
		e |= TOP
	elif p.y > size.y - GRIP:
		e |= BOTTOM
	return e


func _button_at(p: Vector2) -> String:
	if fixed or p.y > TITLE or p.y < 3.0:
		return ""
	if p.x > size.x - BUTTON:
		return "away"
	if p.x > size.x - 2.0 * BUTTON:
		return "fill"
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			if _grab != 0:
				_grab = 0
				changed.emit()
		elif _button_at(e.position) == "away":
			put_away.emit()
		elif _button_at(e.position) == "fill" or (e.double_click and e.position.y <= TITLE and not fixed):
			set_maxed(not maxed)
		elif _edges_at(e.position) != 0:
			_grab = _edges_at(e.position)
		elif e.position.y <= TITLE and not maxed:
			_grab = MOVE
		if _grab != 0 and e.pressed:
			_grab_from = e.global_position
			_grab_rect = Rect2(position, size)
		accept_event()
	elif e is InputEventMouseMotion:
		if _grab == 0:
			var edges := _edges_at(e.position)
			var shape := Control.CURSOR_ARROW
			if edges in [LEFT | TOP, RIGHT | BOTTOM]:
				shape = Control.CURSOR_FDIAGSIZE
			elif edges in [RIGHT | TOP, LEFT | BOTTOM]:
				shape = Control.CURSOR_BDIAGSIZE
			elif edges & (LEFT | RIGHT):
				shape = Control.CURSOR_HSIZE
			elif edges & (TOP | BOTTOM):
				shape = Control.CURSOR_VSIZE
			mouse_default_cursor_shape = shape
			var h := _button_at(e.position)
			if h != _hover:
				_hover = h
				queue_redraw()
			return
		set_rect(_snapped(_dragged(e.global_position - _grab_from)))
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != "":
		_hover = ""
		queue_redraw()


func _dragged(d: Vector2) -> Rect2:     # the rect as the pointer has pulled it
	var r := _grab_rect
	if _grab == MOVE:
		r.position += d
		return r
	var small := SMALLEST
	if _grab & LEFT:
		var x := minf(r.position.x + d.x, r.end.x - small.x)
		r = Rect2(x, r.position.y, r.end.x - x, r.size.y)
	elif _grab & RIGHT:
		r.size.x = maxf(r.size.x + d.x, small.x)
	if _grab & TOP:
		var y := minf(r.position.y + d.y, r.end.y - small.y)
		r = Rect2(r.position.x, y, r.size.x, r.end.y - y)
	elif _grab & BOTTOM:
		r.size.y = maxf(r.size.y + d.y, small.y)
	return r


func _snapped(r: Rect2) -> Rect2:       # its moving edges to the desk's and the other windows' near them
	var xs: Array[float] = []
	var ys: Array[float] = []
	var a: Rect2 = desk.work_area()
	xs.append_array([a.position.x, a.end.x])
	ys.append_array([a.position.y, a.end.y])
	for o: Rect2 in desk.other_rects(self):
		xs.append_array([o.position.x, o.end.x, o.position.x - 6.0, o.end.x + 6.0])
		ys.append_array([o.position.y, o.end.y, o.position.y - 6.0, o.end.y + 6.0])
	var near := func(v: float, at: Array[float]) -> float:
		var best := INF
		var to := v
		for t in at:
			if absf(t - v) < SNAP and absf(t - v) < best:
				best = absf(t - v)
				to = t
		return to
	if _grab == MOVE:
		var x0: float = near.call(r.position.x, xs)
		var x1: float = near.call(r.end.x, xs)
		r.position.x = x0 if absf(x0 - r.position.x) <= absf(x1 - r.end.x) or x1 == r.end.x else x1 - r.size.x
		var y0: float = near.call(r.position.y, ys)
		var y1: float = near.call(r.end.y, ys)
		r.position.y = y0 if absf(y0 - r.position.y) <= absf(y1 - r.end.y) or y1 == r.end.y else y1 - r.size.y
		return r
	if _grab & LEFT:
		var x: float = near.call(r.position.x, xs)
		r = Rect2(x, r.position.y, r.end.x - x, r.size.y)
	elif _grab & RIGHT:
		r.size.x = near.call(r.end.x, xs) - r.position.x
	if _grab & TOP:
		var y: float = near.call(r.position.y, ys)
		r = Rect2(r.position.x, y, r.size.x, r.end.y - y)
	elif _grab & BOTTOM:
		r.size.y = near.call(r.end.y, ys) - r.position.y
	return r
