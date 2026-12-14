extends RefCounted
## A trial of the flight's view, the map as a whole (rts_map.gd), with keys and a mouse that are not there: the map
## beside the panel, the cockpit view's window over it, following the glider (on the strip, in the air), the glider
## drawn larger than life; zoomed by the wheel about the pointer; M: the whole map and back to the glider; dragged
## (the following stops), held within the land's edges; moved by the pointer at the window's edge; a click on the
## small map; the glider behind a crest (faint, and the panel says so); on the block beside the first (when there is
## one); beyond the detailed map (the land from above laid round it, a target picked there); the whole land. It prints the lines, then quits (exit code 1 when something
## is off). With --out <folder>: pictures of it on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed for the mouse: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var m: Control
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
var was := Vector3.ZERO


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


func button(at: Vector2, pressed: bool) -> void:   # (at: the map's own point; sent as the window's)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.position = m.global_position + at
	send(e)


func drag(from: Vector2, by: Vector2) -> void:
	button(from, true)
	for k in range(1, 9):
		var e := InputEventMouseMotion.new()
		e.relative = by / 8.0 * game.ui_scale
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = m.global_position + from + by * k / 8.0
		send(e)
	button(from + by, false)


func wheel(at: Vector2, up := true) -> void:   # a notch: pressed and let go, as a real wheel reports it
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = pressed
		e.position = m.global_position + at
		send(e)


func shot(name: String) -> void:        # (a picture, two frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
		wait = 2


func near(a: Vector2, b: Vector2, by := 1.0) -> bool:
	return a.distance_to(b) <= by


func on_screen(p: Vector2) -> Vector2:  # a map's pixel on the map's own part of the window
	return m.view_o + p * m.view_s


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	m = game.rts_map
	steps = [shown, in_the_air, flown, zoomed, whole, dragged, edges, small_map, behind, other_block, beyond, beyond_target,
			beyond_all, all_of_it]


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


func put(x: float, y: float, agl: float, hdg_deg: float) -> void:   # the glider put somewhere, flying
	var g: Object = game.glider
	game._reset(true)
	g.x = x
	g.y = y
	g.z = game.scene.ground_at(x, y) + agl
	g.hdg = deg_to_rad(hdg_deg)
	m.set_follow(true)
	game.refresh()


func shown() -> void:
	print("the flight's view (the window %s, the detailed map %s px in %d blocks, its part %s)" % [str(game.size),
			str(m.detail), m.blocks.size(), str(m.size)])
	says("the map read, shown", m.ready_to_show and m.visible)
	var r: Dictionary = game.desk.standard_rects()
	says("in its window in the desk's middle: the flight's window left of it, the camera's right",
			game.map_win.visible and game.flight_win.visible and game.map_win.position.x > game.flight_win.position.x
			and game.map_win.position.x + game.map_win.size.x < game.cockpit.position.x + 1.0
			and is_equal_approx(game.map_win.position.x, r.map.position.x), str(Rect2(game.map_win.position, game.map_win.size)))
	says("the cockpit view's window shown", game.cockpit.visible)
	var g: Object = game.glider
	says("on the strip: the glider in the view's middle, following it", m.follow
			and near(on_screen(m.probe_px()), m.size / 2.0, 2.0), str(on_screen(m.probe_px())))
	says("the land beyond the map laid round it (%d pieces)" % m._beyond_meshes.size(), m._beyond_meshes.size() >= 1)
	var first: Dictionary = m.block("0_0")
	for b: Dictionary in m.blocks:
		if b.name == "0_0":
			continue
		if b.k != 1.0:                  # a coarser level: under the blocks, all of them in it
			var holds := true
			for f: Dictionary in m.blocks:
				holds = holds and (f.k != 1.0 or (b.at as Rect2).encloses(f.at))
			says("the coarser level %s (%d m a pixel) under the blocks, %.0f x %.0f km, holding them" % [b.name,
					roundi(b.info.mpp), b.at.size.x / 1000.0, b.at.size.y / 1000.0 / m._sin], holds)
			continue
		var over: Rect2 = (b.at as Rect2).intersection(first.at)
		var narrow := minf(over.size.x, over.size.y)
		says("the block %s beside the first, at %s, over it by %d px" % [b.name, str((b.at as Rect2).position), roundi(narrow)],
				over.has_area() and narrow <= 256.0)
	print("    on the strip at %d, %d (the map's pixel %s)" % [roundi(g.x), roundi(g.y), m.probe_px()])
	shot("map_1_strip")


func in_the_air() -> void:
	game._reset(true)
	var g: Object = game.glider
	says("in the air (A): on the detailed map", m.in_detail(m.probe_px()), str(m.probe_px()))
	says("the glider in sight of the eye", is_equal_approx(m.seen_part, 1.0), "%.2f" % m.seen_part)
	says("drawn larger than life: its wing %d px at least" % roundi(m.WING_PX),
			m._larger() * m.SPAN * m.view_s / float(m.info.mpp) >= m.WING_PX - 0.5)
	was = Vector3(g.x, g.y, g.z)
	wait = 60


func flown() -> void:
	var g: Object = game.glider
	says("a second on: it flew, and the view kept it in its middle", Vector2(g.x - was.x, g.y - was.y).length() > 15.0
			and near(on_screen(m.probe_px()), m.size / 2.0, 30.0), str(on_screen(m.probe_px())))
	says("the panel: in the air, in sight", game.hud["Glider"].text.begins_with("in the air  ·"), game.hud["Glider"].text)
	shot("map_2_air")


func zoomed() -> void:
	var at := m.size * Vector2(0.4, 0.4)
	m.follow = false
	var p: Vector2 = m.to_map(at)
	var s0: float = m.view_s
	wheel(at)
	says("a notch of the wheel: nearer by its step", is_equal_approx(m.view_s, s0 * m.STEP), "%.4f -> %.4f" % [s0, m.view_s])
	says("the map's pixel under the pointer stays under it", near(m.to_map(at), p, 0.5), "%s -> %s" % [p, m.to_map(at)])
	for k in 40:
		wheel(at)
	says("it stops at its nearest (%.1f screen px for a map's)" % m.zoom_max, is_equal_approx(m.view_s, m.zoom_max), str(m.view_s))
	shot("map_3_nearest")


func whole() -> void:
	key(KEY_M)
	var whole_on := Rect2(on_screen(m.detail.position), m.detail.size * m.view_s)    # (as near the middle as the land allows)
	says("M: the whole map, in the middle, not following", is_equal_approx(m.view_s, m.fit) and not m.follow
			and absf(whole_on.get_center().x - m.size.x / 2.0) < 1.0 and Rect2(Vector2.ZERO, m.size).grow(1.0).encloses(whole_on),
			str(whole_on))
	key(KEY_M)
	says("M again: back to the glider, following it", m.follow and is_equal_approx(m.view_s, m.follow_zoom)
			and near(on_screen(m.probe_px()), m.size / 2.0, 2.0))
	key(KEY_HOME)
	says("Home: the whole map", is_equal_approx(m.view_s, m.fit))
	key(KEY_F)
	says("F: following the glider again", m.follow and near(on_screen(m.probe_px()), m.size / 2.0, 2.0))


func dragged() -> void:
	m.centre_on(m.detail.get_center())
	var o: Vector2 = m.view_o
	drag(m.size / 2.0, Vector2(-200, -120))
	says("dragged 200 left and 120 up: the map went with it, no longer following", near(m.view_o, o + Vector2(-200, -120))
			and not m.follow, "%s -> %s" % [o, m.view_o])
	drag(m.size / 2.0, Vector2(90000, 90000))
	var corner: Vector2 = on_screen(m._bounds.position)
	says("dragged far: the land's corner stops at the window's", near(corner, Vector2.ZERO), str(corner))
	drag(m.size / 2.0, Vector2(-900000, -900000))
	corner = on_screen(m._bounds.end)
	says("and the other way: its far corner at the window's", near(corner, m.size), str(corner))


func edges() -> void:
	m.centre_on(m.detail.get_center())
	says("the pointer at the right edge moves the view right", m.edge_push(Vector2(m.size.x - 3, m.size.y / 2)) == Vector2(1, 0))
	says("in the upper left corner: up and left", m.edge_push(Vector2(2, 2)) == Vector2(-1, -1))
	says("in the middle: still", m.edge_push(m.size / 2.0) == Vector2.ZERO)
	m.mouse_in = false
	says("out of the window: still", m.edge_push(Vector2(m.size.x - 3, m.size.y / 2)) == Vector2.ZERO)
	m.mouse_in = true


func small_map() -> void:
	var r: Rect2 = m._mini_rect()
	button(r.position + r.size * Vector2(0.25, 0.75), true)
	button(r.position + r.size * Vector2(0.25, 0.75), false)
	var want: Vector2 = m.detail.position + m.detail.size * Vector2(0.25, 0.75)
	says("a click on the small map: the view there", near(m.to_map(m.size / 2.0), want, 1.0),
			"%s, wanted %s" % [m.to_map(m.size / 2.0), want])


func behind() -> void:                  # the glider where the land hides it most from the eye, 60 m over the ground
	var best := Vector3.ZERO
	var most := 0.0
	var sc: Object = game.scene
	var y := -4000.0
	while y < 6000.0:
		var x := -6000.0
		while x < 8000.0:
			var z: float = sc.ground_at(x, y) + 60.0
			var c: float = m.cover(x, y, z)
			if c > most:
				most = c
				best = Vector3(x, y, z)
			x += 200.0
		y += 200.0
	put(best.x, best.y, 60.0, 90.0)
	game.glider.vset = 25.0
	steps.push_front(func() -> void:
		says("behind a crest (%d m of land between it and the eye): faint, the panel says so" % roundi(most),
				m.seen_part < 0.05 and game.hud["Glider"].text.begins_with("behind the mountain  ·"),
				"seen %.2f, \"%s\"" % [m.seen_part, game.hud["Glider"].text])
		shot("map_4_behind"))
	wait = 3


func other_block() -> void:             # along the north-western wall: on the block west of the first, if there is one
	if m.blocks.size() < 2:
		return
	put(-4700.0, -2200.0, 500.0, 215.0)
	steps.push_front(func() -> void:
		says("on the block west of the first: the detailed map, in the view's middle", m.in_detail(m.probe_px())
				and not (m.block("0_0").at as Rect2).has_point(m.probe_px()) and near(on_screen(m.probe_px()), m.size / 2.0, 30.0),
				str(m.probe_px()))
		shot("map_5_west_block"))
	wait = 3


func beyond() -> void:                  # south of the first block, east of the ridge's southern one: off the detailed map
	put(4000.0, -5200.0, 500.0, 215.0)
	steps.push_front(func() -> void:
		var here: float = m.mpp_at(m.probe_px())
		says("off the detailed map (%s): still followed, in the view's middle" % ("beyond the maps" if here == 0.0
				else "on the coarser map, %d m a pixel" % roundi(here)), not m.in_detail(m.probe_px())
				and near(on_screen(m.probe_px()), m.size / 2.0, 30.0), "%s on %s" % [m.probe_px(), on_screen(m.probe_px())])
		shot("map_6_beyond"))
	wait = 3


func beyond_all() -> void:              # east of Zarnesti, beyond every map: the land from above
	put(16000.0, -5000.0, 500.0, 90.0)
	steps.push_front(func() -> void:
		says("beyond every map: the land from above, still followed", m.mpp_at(m.probe_px()) == 0.0
				and near(on_screen(m.probe_px()), m.size / 2.0, 30.0), "%s" % m.probe_px())
		shot("map_7_beyond_all"))
	wait = 3


func beyond_target() -> void:
	var local := m.size * Vector2(0.35, 0.3)
	var p: Vector2 = m.to_map(local)
	button(local, true)
	button(local, false)
	var t: Variant = game.target
	says("a click beyond the detailed map: a target there, the pixel clicked", t != null
			and m.map_px(t.x, t.y, t.z).distance_to(p) < 1.0, str(t))
	m.set_target(null)


func all_of_it() -> void:
	for k in 60:
		wheel(m.size / 2.0, false)
	says("the wheel out to the whole land", is_equal_approx(m.view_s, m.fit_all), "%.4f, the whole land %.4f" % [m.view_s, m.fit_all])
	shot("map_8_all")
