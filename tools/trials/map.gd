extends RefCounted
## A trial of the map as a whole (M), handled by keys and a mouse that are not there: opened, the whole map in the
## window; zoomed by the wheel about the pointer; dragged; held within its edges; moved by the pointer at the
## window's edge; taken somewhere by a click on the small map; closed, the flight's window as it was. The flight goes
## on under it, the cockpit view's window over it. It prints the lines, then quits (exit code 1 when something is
## off). With --out <folder>: pictures of it on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed for the mouse: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var m: Control
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
var glider_x := 0.0


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func send(e: InputEvent) -> void:
	if e is InputEventMouse:        # (the window takes the screen's pixels: the game's times its scale)
		e.position *= game.ui_scale
		e.global_position = e.position
	game.get_viewport().push_input(e)


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		send(e)


func button(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = at
	send(e)


func drag(from: Vector2, by: Vector2) -> void:
	button(from, true)
	for k in range(1, 9):
		var e := InputEventMouseMotion.new()
		e.relative = by / 8.0 * game.ui_scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from + by * k / 8.0
		send(e)
	button(from + by, false)


func wheel(at: Vector2, up := true) -> void:   # a notch: pressed and let go, as a real wheel reports it
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = pressed
		e.position = at
		send(e)


func shot(name: String) -> void:        # (a picture, two frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
		wait = 2


func near(a: Vector2, b: Vector2, by := 1.0) -> bool:
	return a.distance_to(b) <= by


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	m = game.rts_map
	steps = [opened, zoomed, dragged, edges, small_map, closed]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:                      # (the window laid out first)
		return false
	if wait > 0:
		wait -= 1
		return false
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return false


func opened() -> void:
	print("the map as a whole (the window %s, the map %d x %d px)" % [str(m.size), m.W, m.H])
	game._reset(true)                   # (flying: the flight goes on while the map is open)
	says("its map.json read", m.ready_to_show)
	var was_cockpit: bool = game.cockpit.visible
	key(KEY_M)
	says("M opens it", m.visible)
	var n := 0
	for row: Array in m.info.pieces:
		n += row.size()
	says("its pieces read, each with its mipmaps", m.world.get_child_count() == n
			and m.world.get_children().all(func(s: Sprite2D) -> bool: return s.texture.get_image().has_mipmaps()),
			"%d of %d" % [m.world.get_child_count(), n])
	var r := Rect2(m.view_o, Vector2(m.W, m.H) * m.view_s)
	says("the whole map in the window, in its middle", Rect2(Vector2.ZERO, m.size).grow(0.5).encloses(r)
			and (absf(r.position.x * 2.0 + r.size.x - m.size.x) < 1.0 or absf(r.position.y * 2.0 + r.size.y - m.size.y) < 1.0), str(r))
	says("the cockpit view's window over it, as it was", game.cockpit.visible == was_cockpit
			and game.cockpit.get_index() > m.get_index(), "shown: %s, was: %s" % [game.cockpit.visible, was_cockpit])
	says("the flight's picture and panel not drawn under it", not game.picture.visible and not game.panel.visible)
	glider_x = game.glider.x
	shot("map_1_all")


func zoomed() -> void:
	says("the flight goes on while it is open (the glider further on, frames later)", game.glider.x != glider_x)
	var at := m.size * Vector2(0.62, 0.4)
	var p: Vector2 = m.to_map(at)
	var s0: float = m.view_s
	wheel(at)
	says("a notch of the wheel: nearer by its step", is_equal_approx(m.view_s, s0 * m.STEP), "%.4f -> %.4f" % [s0, m.view_s])
	says("the map's pixel under the pointer stays under it", near(m.to_map(at), p, 0.5), "%s -> %s" % [p, m.to_map(at)])
	for k in 40:
		wheel(at)
	says("it stops at its nearest (%.1f screen px for a map's)" % m.zoom_max, is_equal_approx(m.view_s, m.zoom_max), str(m.view_s))
	shot("map_2_nearest")


func dragged() -> void:
	wheel(m.size / 2.0, false)
	m.centre_on(Vector2(m.W, m.H) / 2.0)
	var o: Vector2 = m.view_o
	drag(m.size / 2.0, Vector2(-200, -120))
	says("dragged 200 left and 120 up: the map went with it", near(m.view_o, o + Vector2(-200, -120)), "%s -> %s" % [o, m.view_o])
	drag(m.size / 2.0, Vector2(9000, 9000))
	says("dragged far past its corner: the corner stops at the window's", near(m.view_o, Vector2.ZERO), str(m.view_o))
	drag(m.size / 2.0, Vector2(-90000, -90000))
	says("and the other way: its far corner at the window's", near(m.view_o + Vector2(m.W, m.H) * m.view_s, m.size),
			str(m.view_o + Vector2(m.W, m.H) * m.view_s))


func edges() -> void:
	m.centre_on(Vector2(m.W, m.H) / 2.0)
	says("the pointer at the right edge moves the view right", m.edge_push(Vector2(m.size.x - 3, m.size.y / 2)) == Vector2(1, 0))
	says("in the upper left corner: up and left", m.edge_push(Vector2(2, 2)) == Vector2(-1, -1))
	says("in the middle: still", m.edge_push(m.size / 2.0) == Vector2.ZERO)
	m.mouse_in = false
	says("out of the window: still", m.edge_push(Vector2(m.size.x - 3, m.size.y / 2)) == Vector2.ZERO)
	m.mouse_in = true
	var p: Vector2 = m.to_map(m.size / 2.0)
	m.move(Vector2(m.SCROLL * 0.25, 0))
	says("a quarter of a second at the right edge: the map's middle %d px further east" % roundi(m.SCROLL * 0.25 / m.view_s),
			near(m.to_map(m.size / 2.0), p + Vector2(m.SCROLL * 0.25 / m.view_s, 0)))


func small_map() -> void:
	var r: Rect2 = m._mini_rect()
	button(r.position + r.size * Vector2(0.25, 0.75), true)
	button(r.position + r.size * Vector2(0.25, 0.75), false)
	var want := Vector2(m.W, m.H) * Vector2(0.25, 0.75)
	var got: Vector2 = m.to_map(m.size / 2.0)
	var half: Vector2 = m.size / 2.0 / m.view_s
	var expect := want.clamp(half, Vector2(m.W, m.H) - half)     # (no further than the map's edges let it)
	says("a click on the small map: the view there", near(got, expect, 1.0), "%s, wanted %s" % [got, expect])
	key(KEY_HOME)
	says("Home: the whole map again", is_equal_approx(m.view_s, m.fit))
	wheel(m.size * Vector2(0.5, 0.45))
	wheel(m.size * Vector2(0.5, 0.45))
	shot("map_3_nearer")


func closed() -> void:
	key(KEY_M)
	says("M again closes it, the cockpit view as it was, the picture and panel back", not m.visible
			and game.cockpit.visible == game.show_cockpit and game.picture.visible and game.panel.visible,
			"the cockpit: %s, wanted %s" % [game.cockpit.visible, game.show_cockpit])
	key(KEY_M)
	key(KEY_ESCAPE)
	says("Esc closes it too", not m.visible)
