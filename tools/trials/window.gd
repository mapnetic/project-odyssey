extends RefCounted
## A trial of the cockpit view's window, handled by a mouse that is not there: dragged by its title (by its view it
## stays: the eye turns), pulled by a corner and by an edge, filled over the map and back, closed and opened
## again; the map beside it still answering the wheel; its steps plainer and finer as its frames come slow or fast.
## It prints the lines, then quits (exit code 1 when something is off).
##   godot --path godot -- --trial <this file's full path>
## (a screen is needed for the mouse: on a machine without one, under xvfb-run with --rendering-driver opengl3)

var bad := 0
var game: Node
var frames := 0


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func send(e: InputEventMouse, at: Vector2) -> void:   # (the window takes the screen's pixels: the game's times its scale)
	e.position = at * game.ui_scale
	e.global_position = e.position
	game.get_viewport().push_input(e)


func button(at: Vector2, pressed: bool, double := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.double_click = double
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	send(e, at)


func drag(from: Vector2, by: Vector2) -> void:
	button(from, true)
	for k in range(1, 9):
		var e := InputEventMouseMotion.new()
		e.relative = by / 8.0 * game.ui_scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		send(e, from + by * k / 8.0)
	button(from + by, false)


func wheel(at: Vector2) -> void:         # a notch up: pressed and let go, as a real wheel reports it
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP
		e.pressed = pressed
		send(e, at)


func start(a_game: Node) -> void:
	game = a_game


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:                      # (the window laid out first)
		return false
	var c: Control = game.cockpit
	var area: Rect2 = game.desk.work_area()
	var near := func(a: Vector2, b: Vector2) -> bool: return a.distance_to(b) < 1.5
	print("the cockpit view's window, by the mouse (the desk's room for windows: %s)" % area)
	var r := Rect2(c.position, c.size)
	says("it starts where the standard layout puts it: the desk's upper right", near.call(r.position,
			game.desk.standard_rects().camera.position) and near.call(r.size, game.desk.standard_rects().camera.size), str(r))

	drag(r.position + Vector2(120, 11), Vector2(-300, 200))
	says("dragged by its title 300 left and 200 down: it went there, its size kept",
			near.call(c.position, r.position + Vector2(-300, 200)) and near.call(c.size, r.size), str(Rect2(c.position, c.size)))
	r = Rect2(c.position, c.size)
	drag(r.position + r.size / 2.0, Vector2(40, 30))
	says("dragged by its view: it stays, the eye turns instead", near.call(c.position, r.position) and c.look_yaw < 0.0,
			"%s, the eye turned %.1f degrees left" % [str(c.position), -rad_to_deg(c.look_yaw)])
	c.look_yaw = 0.0
	c.look_pitch = 0.0
	r = Rect2(c.position, c.size)
	drag(r.end - Vector2(2, 2), Vector2(90, 60))
	says("its lower right corner pulled 90 by 60: that much larger, its upper left corner where it was",
			near.call(c.size, r.size + Vector2(90, 60)) and near.call(c.position, r.position), str(c.size))
	r = Rect2(c.position, c.size)
	drag(Vector2(r.position.x + 2, r.position.y + r.size.y / 2.0), Vector2(-50, 0))
	var room := minf(50.0, r.position.x - area.position.x)      # (no further than the map's own edge)
	says("its left edge pulled 50 left: wider by that much, its right edge where it was",
			near.call(c.size, r.size + Vector2(room, 0)) and absf(c.position.x + c.size.x - r.end.x) < 1.5, str(c.size))
	r = Rect2(c.position, c.size)
	drag(r.end - Vector2(2, 2), Vector2(-2000, -2000))
	says("pulled smaller than it may be: it stops at its smallest", near.call(c.size, c.SMALLEST), str(c.size))
	says("the view is drawn at the window's own size",
			near.call(Vector2(c.sub.size), (c.size - Vector2(0, c.TITLE)) * game.ui_scale), str(c.sub.size))
	drag(c.position + Vector2(60, 11), Vector2(-5000, -5000))
	says("dragged off the desk: it stays on it", near.call(c.position, area.position), str(c.position))
	drag(c.position + c.size - Vector2(2, 2), Vector2(300, 200))
	r = Rect2(c.position, c.size)

	button(r.position + Vector2(60, 11), true, true)
	button(r.position + Vector2(60, 11), false)
	says("a double click on its title: it fills the desk", c.full and near.call(c.size, area.size), str(c.size))
	button(Vector2(area.end.x - 45, area.position.y + 11), true)
	button(Vector2(area.end.x - 45, area.position.y + 11), false)
	says("its square button: back where it was", not c.full and near.call(c.position, r.position) and near.call(c.size, r.size),
			str(Rect2(c.position, c.size)))

	var zoom: float = game.rts_map.view_s
	wheel(c.position + c.size / 2.0)
	says("the wheel over it leaves the map alone and zooms its camera in", is_equal_approx(game.rts_map.view_s, zoom)
			and c.view_fov < c.FOV * 0.9 and is_equal_approx(c.camera.fov, c.view_fov), "%.1f degrees" % c.view_fov)
	for k in 30:
		c.zoom_by(1.0)
	says("at most x8", is_equal_approx(c.view_fov, c.FOV / 8.0), "%.1f degrees" % c.view_fov)
	c.zoom_by(-30.0)
	c.view_fov = c.FOV
	c.camera.fov = c.FOV
	var map_area: Rect2 = game._area()
	wheel(map_area.get_center())
	says("the wheel beside it zooms the map", game.rts_map.view_s > zoom * 1.05, "%.3f -> %.3f" % [zoom, game.rts_map.view_s])

	# the steps that keep the game fluid on a weak graphics card (the frames' times given here by hand)
	var steps := func() -> String: return "step %d, MSAA %d, %s px" % [c.quality, c.sub.msaa_3d, str(c.sub.size)]
	c.set_full(true)
	var full_px := Vector2(c.sub.size)
	c.judge(1.0 / 30.0, 1.0)
	says("a slow second (30 frames): a step plainer, its edges smoothed less first, every pixel kept",
			c.quality == 1 and c.sub.msaa_3d == Viewport.MSAA_2X and near.call(Vector2(c.sub.size), full_px), steps.call())
	c.judge(1.0 / 30.0, 1.0)
	c.judge(1.0 / 30.0, 1.0)
	says("two more: not smoothed, drawn at 0.8 of its pixels (stretched over the window)", c.quality == 3
			and c.sub.msaa_3d == Viewport.MSAA_DISABLED and near.call(Vector2(c.sub.size), full_px * 0.8), steps.call())
	for k in 8:
		c.judge(1.0 / 60.0, 1.0)
	says("fast again at that size: it stays (the finer step was too slow at that size)", c.quality == 3, steps.call())
	c.set_full(false)
	for k in 5:
		c.judge(1.0 / 60.0, 1.0)
	says("back at its own size, fast for 5 s: a step finer", c.quality == 2, steps.call())
	for k in 10:
		c.judge(1.0 / 60.0, 1.0)
	says("10 s more: the finest again", c.quality == 0 and c.sub.msaa_3d == Viewport.MSAA_4X
			and near.call(Vector2(c.sub.size), (c.size - Vector2(0, c.TITLE)) * game.ui_scale), steps.call())
	c.set_full(true)
	says("filling the desk again: at once the step that was fluid there", c.quality == 3, steps.call())
	c.set_full(false)

	button(Vector2(c.position.x + c.size.x - 15, c.position.y + 11), true)
	button(Vector2(c.position.x + c.size.x - 15, c.position.y + 11), false)
	says("its put-away button: it is put away, the panel's box unticked", not c.visible and not game.show_cockpit and not game.cockpit_box.button_pressed,
			"shown %s, the game's %s, the box %s" % [c.visible, game.show_cockpit, game.cockpit_box.button_pressed])
	game._set_cockpit(true)
	says("C brings it back where it was", c.visible and near.call(c.position, r.position) and near.call(c.size, r.size))

	print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
	game.get_tree().quit(1 if bad > 0 else 0)
	return true
