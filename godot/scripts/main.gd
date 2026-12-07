extends Control
## The flight test in Godot: a motor glider flying in real metres, drawn into a pre-rendered scene (a painted-map view)
## where it truly is. The scene (scene_data.gd) is one picture with, for every pixel, how far what it shows is, the
## ground's heights, the camera that drew it and its air; the glider (glider.gd) is projected by that camera, goes
## faint behind a crest (shaders/behind.gdshader), lays its shadow where the sun's ray from it meets the ground.
## Here: the picture and the view of it (zoom, pan, follow), what is drawn into it, the keys, the instruments.
## The map as a whole (M, rts_map.gd) goes over it all but the cockpit view's window; the flight goes on under it.
## A target picked on the map is shown in the picture, in the cockpit view (G: the eye kept on it), on the panel.

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")
const Cockpit := preload("res://scripts/cockpit.gd")
const RtsMap := preload("res://scripts/rts_map.gd")
const Console := preload("res://scripts/console.gd")

const SCENE_DIR := "res://data/craiului"
const SIDE := 300.0                 # px: the instruments' panel, beside the picture (it hides none of it)
const ZOOM_MAX := 1.6               # screen px per picture px at most: the zoom ends at the render's pixels
const SPAN := 18.0                  # m: the glider's wing
const WING_PX := 52.0               # px: its wing on the screen at least this wide (larger than life: it must read)
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const ACCENT := Color("9ad8ff")
const WARN := Color("ffcf5a")
const UP := Color("7fe0a8")
const DOWN := Color("ff8a6a")
const THERMAL := Color(1.0, 0.91, 0.51)
const TARGET := Color(1.0, 0.45, 0.85)
# the glider's shape in its own axes (m): x forward, y to the right, z up (the wing's and the tail's chord fuller than
# a real glider's: a few pixels must read as a glider); top: the ones that make its shadow
const MODEL := [
	{c = Color("f6f7f3"), top = true, p = [Vector3(0.9, 0, 0.3), Vector3(0.45, 9, 0.75), Vector3(-0.25, 9, 0.75),
			Vector3(-0.7, 0, 0.3), Vector3(-0.25, -9, 0.75), Vector3(0.45, -9, 0.75)]},                    # the wing
	{c = Color("e0432c"), top = false, p = [Vector3(0.45, 9, 0.76), Vector3(0.52, 7.4, 0.69), Vector3(-0.33, 7.4, 0.69),
			Vector3(-0.25, 9, 0.76)]},                                                                    # its red tips
	{c = Color("e0432c"), top = false, p = [Vector3(0.45, -9, 0.76), Vector3(0.52, -7.4, 0.69),
			Vector3(-0.33, -7.4, 0.69), Vector3(-0.25, -9, 0.76)]},
	{c = Color("eceee9"), top = true, p = [Vector3(3.6, 0, 0), Vector3(2.3, 0.45, 0.1), Vector3(-0.5, 0.36, 0.1),
			Vector3(-4.3, 0.14, 0.25), Vector3(-4.3, -0.14, 0.25), Vector3(-0.5, -0.36, 0.1),
			Vector3(2.3, -0.45, 0.1)]},                                                                   # the body, from above
	{c = Color("e2e5e0"), top = false, p = [Vector3(3.6, 0, 0), Vector3(2.4, 0, 0.5), Vector3(0.5, 0, 0.55),
			Vector3(-4.3, 0, 0.32), Vector3(-4.3, 0, 0.12), Vector3(0, 0, -0.4), Vector3(2.4, 0, -0.35)]},  # and from the side
	{c = Color("f6f7f3"), top = true, p = [Vector3(-3.5, 0, 1.3), Vector3(-3.75, 1.7, 1.3), Vector3(-4.35, 1.7, 1.3),
			Vector3(-4.5, 0, 1.3), Vector3(-4.35, -1.7, 1.3), Vector3(-3.75, -1.7, 1.3)]},                # the tailplane
	{c = Color("e0432c"), top = false, p = [Vector3(-3.1, 0, 0.3), Vector3(-3.7, 0, 1.35), Vector3(-4.5, 0, 1.35),
			Vector3(-4.4, 0, 0.25)]},                                                                     # the fin
]

var scene: SceneData
var glider: Glider
var font: Font
# the view: screen px = picture px * view_s + view_o
var view_s := 1.0
var view_o := Vector2.ZERO
var fit := 1.0
var zoom_max := ZOOM_MAX
var follow := true
var show_air := true
var show_cockpit := true
var ui_scale := 1.0                 # a screen with scaled text: everything drawn this much larger
var time_x := 1.0
var seen_part := 1.0                # how much of the glider the picture's ground does not hide
var _drag := false
var _drag_from := Vector2.ZERO
var _drag_o := Vector2.ZERO
var _banner_text := ""
var _banner_until := 0
var _banner_keep := false
var _thermal_art: Array[Dictionary] = []   # each thermal as the picture shows it (in the picture's pixels)
var _trial: Object                  # a script run with the game (--trial <file.gd>), for trying it without hands
# the nodes
var picture: Sprite2D
var ground_layer: Node2D
var glider_layer: Node2D
var top_layer: Node2D
var behind: ShaderMaterial
var hud := {}                       # the instruments' labels and bars, by name
var banner: PanelContainer
var banner_label: Label
var follow_box: CheckBox
var air_box: CheckBox
var cockpit: Cockpit                # the view from the glider's seat, in its small window
var cockpit_box: CheckBox
var lidar_box: CheckBox
var rts_map: RtsMap                 # the map as a whole (M), over the flight
var console: Console                # the station's console: the start, and the hub (Esc), over everything
var _map_from_console := false
var vario_bar: Control
var panel: PanelContainer           # the instruments
var target: Variant = null          # the place picked on the map (the scene's x, y, z), or null


func _ready() -> void:
	font = ThemeDB.fallback_font
	# a screen with scaled text (a laptop at 125 or 150%): everything drawn that much larger (--ui <factor>: another)
	var args := OS.get_cmdline_user_args()
	var ui := clampf(snappedf(DisplayServer.screen_get_dpi() / 96.0, 0.25), 1.0, 2.5)
	if args.find("--ui") >= 0 and args.find("--ui") + 1 < args.size():
		ui = clampf(float(args[args.find("--ui") + 1]), 0.5, 4.0)
	get_window().content_scale_factor = ui
	ui_scale = ui
	zoom_max = ZOOM_MAX / ui
	scene = SceneData.new()
	var err := scene.open(SCENE_DIR)
	if err != "":
		var l := Label.new()
		l.text = "The scene could not be read: %s.\nMake it with tools/export_flight.py (the repository's README)." % err
		l.position = Vector2(40, 40)
		add_child(l)
		set_process(false)
		return
	glider = Glider.new(scene)
	glider.said.connect(_say)

	picture = Sprite2D.new()
	picture.texture = scene.texture
	picture.centered = false
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(picture)
	ground_layer = Node2D.new()
	ground_layer.draw.connect(_draw_ground)
	add_child(ground_layer)
	glider_layer = Node2D.new()
	behind = ShaderMaterial.new()
	behind.shader = load("res://shaders/behind.gdshader")
	behind.set_shader_parameter("depth_tex", scene.depth_texture)
	behind.set_shader_parameter("depth_step", scene.d_step)
	behind.set_shader_parameter("depth_unit", scene.d_unit)
	behind.set_shader_parameter("hide_m", SceneData.HIDE_M)
	glider_layer.material = behind
	glider_layer.draw.connect(_draw_glider)
	add_child(glider_layer)
	top_layer = Node2D.new()
	top_layer.draw.connect(_draw_top)
	add_child(top_layer)
	cockpit = Cockpit.new()
	cockpit.remember = args.find("--trial") < 0     # (a trial leaves the window's remembered place alone)
	cockpit.adaptive = args.find("--trial") < 0     # (and its frames, flown by script, are not the game's pace)
	add_child(cockpit)
	cockpit.setup(scene, glider, font)
	cockpit.closed.connect(_set_cockpit.bind(false))
	_build_hud()
	_build_thermal_art()
	rts_map = RtsMap.new()
	add_child(rts_map)
	rts_map.setup(SCENE_DIR, font, ui_scale, scene.title)
	rts_map.attach(scene, glider)
	rts_map.closed.connect(_on_map_closed)
	rts_map.target_set.connect(_set_target)
	move_child(cockpit, -1)             # (the cockpit view's window and the messages over the map)
	move_child(banner, -1)
	console = Console.new()
	add_child(console)
	console.setup(self)
	console.open_feed.connect(_open_feed)
	console.open_map.connect(_open_map_from_console)
	console.shut_down.connect(func() -> void: get_tree().quit())
	resized.connect(_on_resized)
	_on_resized()
	_reset(false)
	if args.find("--trial") < 0:        # (a trial starts in the flight; tools/trials/console.gd starts the console itself)
		console.start()
		_view_cockpit()

	var at := args.find("--trial")
	if at >= 0 and at + 1 < args.size():
		var script: Variant = load(args[at + 1])
		if script == null or not script.can_instantiate():   # (a script with an error in it: loaded, but no use)
			push_error("the trial %s could not be read" % args[at + 1])
			get_tree().quit(1)
		else:
			_trial = script.new()
			_trial.start(self)


func _process(delta: float) -> void:
	if _trial != null and _trial.has_method("tick") and _trial.tick(self, delta):
		return                          # (the trial flies it itself)
	if console.visible:
		return                          # (the flight waits while the console is shown; under the map it goes on)
	if _drag and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_drag = false
	var dt := minf(delta, 0.1) * time_x
	while dt > 0.0:
		glider.step(minf(dt, 0.02),
				int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S)),
				int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)),
				int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)),
				Input.is_key_pressed(KEY_SPACE))
		dt -= 0.02
	refresh(delta)


## The view, the instruments and the drawing brought up to the glider as it is now.
func refresh(delta := 0.016) -> void:
	var me := scene.project(glider.x, glider.y, glider.z)
	if follow and view_s > fit * 1.02:          # the view kept on the glider when zoomed in
		var a := _area()
		view_o += (a.get_center() - _to_screen(me)) * (1.0 - exp(-5.0 * delta))
		_clamp_view()
	picture.position = view_o
	picture.scale = Vector2(view_s, view_s)
	seen_part = _seen_part(me)
	_update_hud()
	ground_layer.queue_redraw()
	glider_layer.queue_redraw()
	top_layer.queue_redraw()
	cockpit.refresh(show_air)
	rts_map.show_air = show_air
	rts_map.note()


# --- the view ----------------------------------------------------------------------------------------------------

func _area() -> Rect2:                  # where the picture shows: the window beside the panel
	return Rect2(SIDE, 0.0, maxf(size.x - SIDE, 50.0), maxf(size.y, 50.0))


func _to_screen(p: Vector3) -> Vector2:  # a projected point (the picture's pixel) on the screen
	return Vector2(p.x, p.y) * view_s + view_o


func _clamp_view() -> void:
	var a := _area()
	view_s = clampf(view_s, fit, maxf(fit, zoom_max))
	view_o.x = clampf(view_o.x, a.end.x - scene.W * view_s, a.position.x)
	view_o.y = clampf(view_o.y, a.end.y - scene.H * view_s, a.position.y)


func _on_resized() -> void:
	var a := _area()
	var was := fit
	fit = maxf(a.size.x / scene.W, a.size.y / scene.H)      # the picture fills the window
	if is_equal_approx(view_s, was) or view_s < fit:
		view_s = fit
	_clamp_view()
	cockpit.place(a, ui_scale)


func _zoom(k: float, at: Vector2) -> void:  # about the pointer
	var s0 := view_s
	view_s = clampf(view_s * k, fit, maxf(fit, zoom_max))
	view_o = at - (at - view_o) * view_s / s0
	_clamp_view()


func _centre() -> void:                 # the view's middle on the glider
	var me := scene.project(glider.x, glider.y, glider.z)
	view_o = _area().get_center() - Vector2(me.x, me.y) * view_s
	_clamp_view()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.15, e.position)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0 / 1.15, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			_drag_from = e.position
			_drag_o = view_o
	elif e is InputEventMouseMotion and _drag:
		view_o = _drag_o + (e.position - _drag_from)
		if (e.position - _drag_from).length() > 4.0 and follow:
			_set_follow(false)
		_clamp_view()
	elif e is InputEventMagnifyGesture:
		_zoom(e.factor, e.position)
	elif e is InputEventPanGesture:
		_zoom(pow(1.1, -e.delta.y), e.position)


func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo or glider == null:
		return
	match e.keycode:
		KEY_F:
			_set_follow(not follow)
		KEY_T:
			_set_air(not show_air)
		KEY_C:
			_set_cockpit(not show_cockpit)
		KEY_L:                          # the land's picture, then the LiDAR calm, then vivid, then the picture again
			if not cockpit.lidar_on:
				_set_lidar(true)
			elif cockpit.lidar.calm:
				_set_lidar(true, false)
			else:
				_set_lidar(false)
		KEY_M:
			_set_map(true)
		KEY_G:
			_lock_on_target()
		KEY_ESCAPE:
			console.show_hub()
			_view_cockpit()
		KEY_R:
			_reset(false)
		KEY_A:
			_reset(true)
		KEY_X:
			glider.throttle = 0.0


func _set_follow(on: bool) -> void:
	follow = on
	follow_box.set_pressed_no_signal(on)


func _set_air(on: bool) -> void:
	show_air = on and scene.has_air
	air_box.set_pressed_no_signal(show_air)


func _set_cockpit(on: bool) -> void:
	show_cockpit = on and cockpit.ready_to_show
	_view_cockpit()
	cockpit_box.set_pressed_no_signal(show_cockpit)


func _set_lidar(on: bool, calm := true) -> void:
	if on and not (cockpit.ready_to_show and cockpit.lidar.ready_to_show):
		_say("There is no LiDAR data for this scene yet: tools/export_lidar.py makes it (the README).", false)
	elif cockpit.set_lidar(on, calm) and on and not show_cockpit:
		_set_cockpit(true)              # (asked for: shown)
	lidar_box.set_pressed_no_signal(cockpit.lidar_on)


func _set_map(on: bool) -> void:
	if on and not rts_map.ready_to_show:
		_say("There is no map yet: tools/map_render.py makes it (the README).", false)
		return
	rts_map.show_map(on)
	for n: CanvasItem in [picture, ground_layer, glider_layer, top_layer, panel]:
		n.visible = not rts_map.visible     # (under the map: not drawn)
	_view_cockpit()


func _on_map_closed() -> void:
	_set_map(false)
	if _map_from_console:               # (opened from the console: back to it)
		_map_from_console = false
		console.show_hub()
		_view_cockpit()


func _open_map_from_console() -> void:
	if not rts_map.ready_to_show:
		return
	_map_from_console = true
	console.visible = false
	_set_map(true)


func _open_feed() -> void:
	console.visible = false
	_view_cockpit()


func _view_cockpit() -> void:           # the cockpit view drawn while the flight is on the screen or the map (its 3D
	cockpit.show_view(show_cockpit and not console.visible)   # not drawn under the console)


func _set_target(where: Variant) -> void:   # picked on the map (null: none)
	target = where
	rts_map.target = where
	cockpit.set_target(where)
	if where != null:
		var d := Vector2(where.x - glider.x, where.y - glider.y)
		_say("Target: %s at %03d°. G: the cockpit view on it." % [_far(d.length()),
				roundi(fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)) % 360], false)
	else:
		_say("No target.", false)


func _lock_on_target() -> void:         # the cockpit view's eye kept on the target, or free again
	if target == null:
		_say("No target: open the map (M) and click a place on it.", false)
		return
	if not show_cockpit:
		_set_cockpit(true)
	cockpit.set_locked(not cockpit.locked)


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


func _reset(in_air: bool) -> void:
	glider.reset(in_air)
	rts_map.clear_trail()
	view_s = maxf(fit, zoom_max * 0.5)
	_set_follow(true)
	_centre()


func _say(text: String, keep: bool) -> void:
	_banner_text = text
	_banner_keep = keep
	_banner_until = Time.get_ticks_msec() + 6000


# --- drawing: what lies on the ground (under the glider) -------------------------------------------------------------

func _draw_ground() -> void:
	var cv := ground_layer
	if not scene.strip.is_empty():
		_draw_strip(cv)
	if show_air:
		_draw_thermals(cv)
	# the glider's shadow, laid on the ground where the sun's ray from it lands
	var k := _larger()
	var hit: Variant = _shadow_hit()
	if hit != null:
		var hp := scene.project(hit.x, hit.y, scene.ground_at(hit.x, hit.y))
		if not scene.hidden(hp, 40.0):
			var sh := sin(glider.hdg)
			var ch := cos(glider.hdg)
			var col := Color(0, 0, 0, 0.5 * maxf(0.35, 1.0 - hit.z / 4000.0))
			for m: Dictionary in MODEL:
				if not m.top:
					continue
				var pts := PackedVector2Array()
				for q: Vector3 in m.p:
					var x: float = hit.x + k * (q.x * sh + q.y * ch)
					var y: float = hit.y + k * (q.x * ch - q.y * sh)
					pts.append(_to_screen(scene.project(x, y, scene.ground_at(x, y))))
				_fan(cv, pts, col)
	# the plumb line: straight down to the ground under it (upright in the picture: the camera's picture plane is)
	if glider.agl() > 3.0:
		var gz := scene.ground_at(glider.x, glider.y)
		var gp := scene.project(glider.x, glider.y, gz)
		var a := _to_screen(scene.project(glider.x, glider.y, glider.z))
		var b := _to_screen(gp)
		cv.draw_dashed_line(a, b, Color(1, 1, 1, 0.75), 1.5, 5.0, true, true)
		var ring := PackedVector2Array()
		for n in 25:
			ring.append(b + Vector2(cos(n / 24.0 * TAU) * 6.0, sin(n / 24.0 * TAU) * 3.0))
		cv.draw_polyline(ring, Color(1, 1, 1, 0.35 if scene.hidden(gp, 40.0) else 0.9), 1.5, true)


func _larger() -> float:                # how many times larger than life the glider is drawn
	var me := scene.project(glider.x, glider.y, glider.z)
	return maxf(1.0, WING_PX / (SPAN * scene.f / me.z * view_s))


func _fan(cv: CanvasItem, pts: PackedVector2Array, col: Color) -> void:   # a filled shape, as triangles round its middle
	var mid := Vector2.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	var points := PackedVector2Array([mid])
	points.append_array(pts)
	var idx := PackedInt32Array()
	for n in pts.size():
		idx.append_array([0, 1 + n, 1 + (n + 1) % pts.size()])
	var cols := PackedColorArray()
	cols.resize(points.size())
	cols.fill(col)
	RenderingServer.canvas_item_add_triangle_array(cv.get_canvas_item(), idx, points, cols)


func _shadow_hit() -> Variant:          # where the sun's ray through the glider meets the ground: (x, y, its length)
	var s := scene.sun
	var t0 := 0.0
	var t := 15.0
	while t < 9000.0:
		if glider.z - s.z * t <= scene.ground_at(glider.x - s.x * t, glider.y - s.y * t):
			var a := t0
			var b := t
			for n in 8:
				var m := (a + b) / 2.0
				if glider.z - s.z * m <= scene.ground_at(glider.x - s.x * m, glider.y - s.y * m):
					b = m
				else:
					a = m
			return Vector3(glider.x - s.x * b, glider.y - s.y * b, b)
		t0 = t
		t += 15.0
	return null


func _draw_strip(cv: CanvasItem) -> void:   # the grass strip, laid on the ground: mown grass, white ends
	var st := scene.strip
	var h := deg_to_rad(st.heading)
	var sh := sin(h)
	var ch := cos(h)
	var mid := scene.project(st.x, st.y, st.z)
	if scene.hidden(mid, 60.0):
		return
	var half := maxf(st.width / 2.0, 3.0 / (scene.f / mid.z * view_s))    # (a few pixels wide at least)
	var at := func(al: float, ac: float) -> Vector2:
		var x: float = st.x + al * sh + ac * ch
		var y: float = st.y + al * ch - ac * sh
		return _to_screen(scene.project(x, y, scene.ground_at(x, y)))
	var half_l: float = st.length / 2.0
	var edge := PackedVector2Array()
	var al := -half_l
	while al <= half_l:
		edge.append(at.call(al, half))
		al += 50.0
	al = half_l
	while al >= -half_l:
		edge.append(at.call(al, -half))
		al -= 50.0
	_fan(cv, edge, Color(0.81, 0.87, 0.59, 0.78))
	for e: float in [-1.0, 1.0]:
		_fan(cv, PackedVector2Array([at.call(e * half_l, half), at.call(e * half_l, -half),
				at.call(e * (half_l - 14.0), -half), at.call(e * (half_l - 14.0), half)]), Color(1, 1, 1, 0.9))
	if view_s < fit * 1.6:              # its name while the picture is seen whole
		_text(cv, _to_screen(mid) + Vector2(0, 18), "airstrip", Color.WHITE)


func _text(cv: CanvasItem, at: Vector2, text: String, col: Color, px := 11) -> void:   # centred on a point, a dark edge
	var w := 300.0
	var pos := at - Vector2(w / 2.0, 0.0)
	cv.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, w, px, 4, Color(0, 0, 0, 0.65))
	cv.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, w, px, col)


# --- drawing: the thermals -------------------------------------------------------------------------------------------

func _ring(t: Dictionary, z: float) -> PackedVector2Array:   # a circle round a thermal's axis at a height, in the picture
	var pts := PackedVector2Array()
	for n in 25:
		var a := n / 24.0 * TAU
		var p := scene.project(t.x + t.r * cos(a), t.y + t.r * sin(a), z)
		pts.append(Vector2(p.x, p.y))
	return pts


func _build_thermal_art() -> void:      # each thermal as a column in the picture: they stand still, so made once
	for t in scene.thermals:
		var foot := scene.project(t.x, t.y, t.z)
		var top := scene.project(t.x, t.y, t.top)
		var art := {t = t, l = foot.z, strong = clampf((t.w - 1.2) / 3.0, 0.0, 1.0), behind = scene.hidden(foot, 60.0),
				top_seen = not scene.hidden(top, 60.0), top_at = Vector2(top.x, top.y), label = "+%.1f" % t.w,
				top_ring = _ring(t, t.top), foot = PackedVector2Array(), sides = PackedVector2Array(), rings = []}
		if not art.behind:              # its foot, laid on the ground
			for n in 24:
				var a := n / 24.0 * TAU
				var x: float = t.x + t.r * cos(a)
				var y: float = t.y + t.r * sin(a)
				var p := scene.project(x, y, scene.ground_at(x, y))
				if not scene.hidden(p, 60.0):       # (what lies beyond a crest left out)
					art.foot.append(Vector2(p.x, p.y))
			if art.foot.size() < 3:
				art.foot.clear()
		for e: float in [-1.0, 1.0]:      # its two sides (upright in the picture, as all that is upright)
			var x: float = t.x + e * t.r * scene.rx
			var y: float = t.y + e * t.r * scene.ry
			var a := scene.project(x, y, t.z + (SceneData.TH_FOOT if art.behind else 0.0))
			var b := scene.project(x, y, t.top)
			art.sides.append_array([Vector2(a.x, a.y), Vector2(b.x, b.y)])
		var z: float = t.z + 500.0
		while z < t.top - 200.0:        # a faint ring every 500 m
			art.rings.append({pts = _ring(t, z), faint = scene.hidden(scene.project(t.x, t.y, z), 60.0)})
			z += 500.0
		_thermal_art.append(art)
	_thermal_art.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.l > b.l)   # the far ones first


func _draw_thermals(cv: CanvasItem) -> void:
	var xf := Transform2D(0.0, Vector2(view_s, view_s), 0.0, view_o)
	var a := _area()
	for art in _thermal_art:
		var top_at: Vector2 = xf * art.top_at
		if top_at.x < a.position.x - 200.0 or top_at.x > a.end.x + 200.0 or top_at.y > a.end.y + 100.0:
			continue
		var strong: float = art.strong
		var w := 1.0 + strong
		if not art.foot.is_empty():
			_fan(cv, xf * art.foot, Color(THERMAL, 0.16 + 0.14 * strong))
		var sides: PackedVector2Array = xf * art.sides
		cv.draw_line(sides[0], sides[1], Color(THERMAL, 0.4 + 0.3 * strong), w, true)
		cv.draw_line(sides[2], sides[3], Color(THERMAL, 0.4 + 0.3 * strong), w, true)
		for r: Dictionary in art.rings:
			cv.draw_polyline(xf * r.pts, Color(THERMAL, 0.1 if r.faint else 0.3), 1.0, true)
		if art.top_seen:                # its top, and the rise in its core
			cv.draw_polyline(xf * art.top_ring, Color(THERMAL, 0.9), w, true)
			_text(cv, top_at + Vector2(0, 4), art.label, THERMAL, 10)
	# the thermals near the glider, at its own height: inside the white ring it rises
	if glider.state == Glider.AIR:
		for t in scene.thermals:
			if glider.z <= t.z or glider.z >= t.top or Vector2(glider.x - t.x, glider.y - t.y).length() > 2500.0:
				continue
			cv.draw_polyline(xf * _ring(t, glider.z), Color(1, 1, 1, 0.85), 2.0, true)


# --- drawing: the glider (with the shader that leaves it faint behind a crest) -----------------------------------------

func _draw_glider() -> void:
	var cv := glider_layer
	var me := scene.project(glider.x, glider.y, glider.z)
	behind.set_shader_parameter("view_o", view_o)
	behind.set_shader_parameter("view_s", view_s)
	behind.set_shader_parameter("own_l", me.z)
	var k := _larger()
	var ax := glider.axes()
	var o := Vector3(glider.x, glider.y, glider.z)
	var polys: Array[Dictionary] = []
	for m: Dictionary in MODEL:
		var w: Array[Vector3] = []
		var pts := PackedVector2Array()
		var l := 0.0
		for q: Vector3 in m.p:
			var p3 := o + k * (q.x * ax[0] + q.y * ax[1] + q.z * ax[2])
			var pr := scene.project(p3.x, p3.y, p3.z)
			w.append(p3)
			pts.append(_to_screen(pr))
			l += pr.z
		var lit := absf((w[1] - w[0]).cross(w[2] - w[0]).normalized().dot(scene.sun))
		var shade := 0.72 + 0.28 * lit
		polys.append({pts = pts, l = l / pts.size(), c = Color(m.c.r * shade, m.c.g * shade, m.c.b * shade)})
	polys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.l > b.l)   # the far ones first
	for q in polys:                     # a dark rim under it all: white on a white wall still reads
		var rim: PackedVector2Array = q.pts.duplicate()
		rim.append(rim[0])
		cv.draw_polyline(rim, Color(0.055, 0.078, 0.11, 0.9), 3.0, true)
	for q in polys:                     # (each shape's own edge drawn smooth over its fill)
		_fan(cv, q.pts, q.c)
		var edge: PackedVector2Array = q.pts.duplicate()
		edge.append(edge[0])
		cv.draw_polyline(edge, q.c, 1.0, true)


func _seen_part(me: Vector3) -> float:  # how much of the glider the picture's ground leaves in sight (a few points of it)
	var k := _larger()
	var ax := glider.axes()
	var o := Vector3(glider.x, glider.y, glider.z)
	var seen := 0
	var pts := [Vector3.ZERO, Vector3(3.6, 0, 0), Vector3(-4.3, 0, 0.3), Vector3(0, 9, 0.7), Vector3(0, -9, 0.7),
			Vector3(0, 4.5, 0.5), Vector3(0, -4.5, 0.5)]
	for q: Vector3 in pts:
		var p3 := o + k * (q.x * ax[0] + q.y * ax[1] + q.z * ax[2])
		var pr := scene.project(p3.x, p3.y, p3.z)
		if me.z <= scene.scene_l(pr.x, pr.y) + SceneData.HIDE_M:
			seen += 1
	return float(seen) / pts.size()


# --- drawing: over the glider ----------------------------------------------------------------------------------------

func _draw_top() -> void:
	var cv := top_layer
	var a := _area()
	if target != null:                  # the target: a pin on its place (faint behind a crest)
		var tp3 := scene.project(target.x, target.y, target.z)
		var tp := _to_screen(tp3)
		var col := Color(TARGET, 0.4 if scene.hidden(tp3, 40.0) else 1.0)
		var head := tp + Vector2(0, -26)
		cv.draw_line(tp, head, Color(0, 0, 0, 0.5 * col.a), 4.0, true)
		cv.draw_line(tp, head, col, 2.0, true)
		cv.draw_colored_polygon(PackedVector2Array([head + Vector2(0, -6), head + Vector2(5, 0), head + Vector2(0, 6),
				head + Vector2(-5, 0)]), col)
		_text(cv, head + Vector2(0, -10), "target", col)
	var s := _to_screen(scene.project(glider.x, glider.y, glider.z))
	if glider.agl() > 3.0:              # its height above the ground beside it
		_text(cv, s + Vector2(0, -30), "%d m" % roundi(glider.agl()), Color.WHITE)
	if not a.has_point(s):              # an arrow at the window's edge when it is outside
		var e := Vector2(clampf(s.x, a.position.x + 18.0, a.end.x - 18.0), clampf(s.y, a.position.y + 18.0, a.end.y - 18.0))
		cv.draw_set_transform(e, (s - e).angle(), Vector2.ONE)
		cv.draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(-8, 8), Vector2(-8, -8)]), WARN)
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if show_air:                        # the wind, as it lies on the picture's ground
		var g: Variant = scene.unproject(scene.W / 2.0, scene.H * 0.6)
		if g == null:
			g = Vector3(0, 0, 1000)
		var w := deg_to_rad(scene.wind_from)
		var q0 := _to_screen(scene.project(g.x, g.y, g.z))
		var q1 := _to_screen(scene.project(g.x - sin(w) * 800.0, g.y - cos(w) * 800.0, g.z))
		var at := Vector2(a.end.x - 64.0, 52.0)
		if banner.visible and banner.position.x + banner.size.x > at.x - 60.0:
			at.y = banner.position.y + banner.size.y + 40.0   # a narrow window: under the banner, not through it
		cv.draw_set_transform(at, (q1 - q0).angle(), Vector2.ONE)
		for pass_n in 2:
			var col := Color.WHITE if pass_n == 1 else Color(0, 0, 0, 0.55)
			var w_px := 2.0 if pass_n == 1 else 5.0
			cv.draw_line(Vector2(-22, 0), Vector2(22, 0), col, w_px, true)
			cv.draw_polyline(PackedVector2Array([Vector2(13, -6), Vector2(22, 0), Vector2(13, 6)]), col, w_px, true)
		cv.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_text(cv, at + Vector2(0, 30), "wind %d km/h" % roundi(scene.wind_speed * Glider.KMH), Color.WHITE)


# --- the instruments ---------------------------------------------------------------------------------------------------

func _flat(col: Color, radius := 0, margin := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb


func _label(text: String, col := INK, px := 14) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", px)
	return l


func _bar(col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.step = 0.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 5)
	b.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.1), 3))
	b.add_theme_stylebox_override("fill", _flat(col, 3))
	return b


func _build_hud() -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _flat(Color("0e1418"), 0, 14.0))
	panel.anchor_bottom = 1.0
	panel.offset_right = SIDE
	add_child(panel)
	var scroll := ScrollContainer.new()     # a short window: the panel scrolls, nothing of it is lost
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var pad := MarginContainer.new()        # the scroll bar's room, kept apart from the numbers
	pad.add_theme_constant_override("margin_right", 6)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	pad.add_child(box)
	box.add_child(_label("FLIGHT TEST  ·  %s" % scene.title, ACCENT))

	var add_rows := func(names: Array) -> void:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("v_separation", 1)
		for n: String in names:
			grid.add_child(_label(n, DIM))
			var v := _label("")
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(v)
			hud[n] = v
		box.add_child(grid)
	add_rows.call(["Speed", "Climb"])
	vario_bar = Control.new()
	vario_bar.custom_minimum_size = Vector2(0, 5)
	vario_bar.draw.connect(_draw_vario)
	box.add_child(vario_bar)
	add_rows.call(["Air", "Altitude", "Above the ground", "Glide", "Heading", "Bank", "Throttle"])
	hud.throttle_bar = _bar(ACCENT)
	box.add_child(hud.throttle_bar)
	add_rows.call(["Fuel"])
	hud.fuel_bar = _bar(ACCENT)
	box.add_child(hud.fuel_bar)
	add_rows.call(["Glider"])
	add_rows.call(["Target", "Glide to it"])

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var group := ButtonGroup.new()
	for x: int in [1, 2, 4, 8]:
		var b := Button.new()
		b.text = "%d×" % x
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = x == 1
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: time_x = x)
		row.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	for item: Array in [["Strip", false, "Back to the strip, the tank full (R)"], ["Air", true, "Start in the air before the wall (A)"]]:
		var b := Button.new()
		b.text = item[0]
		b.tooltip_text = item[2]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_reset.bind(item[1]))
		row.add_child(b)
	box.add_child(row)

	follow_box = CheckBox.new()
	follow_box.text = "Follow the glider (F)"
	follow_box.button_pressed = true
	follow_box.focus_mode = Control.FOCUS_NONE
	follow_box.toggled.connect(func(on: bool) -> void: follow = on)
	box.add_child(follow_box)
	air_box = CheckBox.new()
	air_box.text = "Thermals (T)"
	air_box.button_pressed = scene.has_air
	air_box.disabled = not scene.has_air
	air_box.focus_mode = Control.FOCUS_NONE
	air_box.toggled.connect(func(on: bool) -> void: show_air = on)
	box.add_child(air_box)
	show_air = scene.has_air
	cockpit_box = CheckBox.new()
	cockpit_box.text = "Cockpit view (C)"
	cockpit_box.button_pressed = cockpit.ready_to_show
	cockpit_box.disabled = not cockpit.ready_to_show
	cockpit_box.focus_mode = Control.FOCUS_NONE
	cockpit_box.toggled.connect(_set_cockpit)
	box.add_child(cockpit_box)
	lidar_box = CheckBox.new()
	lidar_box.text = "LiDAR view (L)"
	lidar_box.disabled = not (cockpit.ready_to_show and cockpit.lidar.ready_to_show)
	lidar_box.focus_mode = Control.FOCUS_NONE
	lidar_box.toggled.connect(_set_lidar)
	box.add_child(lidar_box)
	var legend := _label("Yellow columns: thermals, their rise in m/s on top. The white ring: a thermal at the glider's height; inside it, it rises.", DIM, 12)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(legend)

	var help := GridContainer.new()
	help.columns = 2
	help.add_theme_constant_override("h_separation", 10)
	help.add_theme_constant_override("v_separation", 1)
	for item: Array in [["W S", "throttle; X: engine off"], ["↑ ↓", "nose up: slower; down: faster"],
			["← →", "bank (it stays banked and circles); the other arrow levels it"],
			["Space", "airbrakes; on the ground, the brake"], ["R  A", "to the strip; start in the air"],
			["Mouse", "wheel: zoom; drag: pan"], ["M", "the map as a whole; the flight goes on under it"],
			["Map", "click: the target; right click: none; F: follow the probe"],
			["G", "the cockpit view kept on the target; drag the view: free"], ["Esc", "the station's console"],
			["L", "the cockpit view as the probe's sensors see it (LiDAR): calm; again: vivid; again: off"],
			["View", "drag it: look round; double click it: ahead"],
			["Window", "the cockpit view: drag its title; pull its edges; double click its title: large"]]:
		help.add_child(_label(item[0], INK, 12))
		var d := _label(item[1], DIM, 12)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		help.add_child(d)
	box.add_child(help)
	var credit := _label(scene.credit, Color(DIM, 0.7), 10)
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credit.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	box.add_child(credit)

	banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _flat(Color(0.047, 0.07, 0.086, 0.85), 6, 9.0))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_label = _label("")
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_label)
	banner.visible = false
	add_child(banner)


func _draw_vario() -> void:             # the climb as a bar from the middle: green to the right, red to the left
	var w := vario_bar.size.x
	var h := vario_bar.size.y
	vario_bar.draw_style_box(_flat(Color(1, 1, 1, 0.1), 3), Rect2(0, 0, w, h))
	var part := clampf(glider.vz / 5.0, -1.0, 1.0)
	if part >= 0.0:
		vario_bar.draw_rect(Rect2(w / 2.0, 0, w / 2.0 * part, h), UP)
	else:
		vario_bar.draw_rect(Rect2(w / 2.0 * (1.0 + part), 0, -w / 2.0 * part, h), DOWN)
	vario_bar.draw_rect(Rect2(w / 2.0, 0, 1, h), DIM)


func _signed(v: float) -> String:
	return "%s%.1f m/s" % ["+" if v >= 0.0 else "−", absf(v)]


func _show(row: String, text: String, col := INK) -> void:
	var l: Label = hud[row]
	if l.text != text:
		l.text = text
	l.add_theme_color_override("font_color", col)


func _update_hud() -> void:
	var g := glider
	var flying := g.state == Glider.AIR
	var kmh := roundi(g.v * Glider.KMH)
	_show("Speed", ("set %d    %d km/h" % [roundi(g.vset * Glider.KMH), kmh]) if flying else "%d km/h" % kmh)
	_show("Climb", _signed(g.vz), UP if g.vz > 0.05 else DOWN if g.vz < -0.05 else INK)
	vario_bar.queue_redraw()
	var w := g.air.x + g.air.y + g.air.z
	var what := "still"
	if absf(w) >= 0.15:
		if g.air.x > maxf(absf(g.air.y), 0.3):
			what = "thermal " + _signed(w)
		elif absf(g.air.y) > 0.2:
			what = ("slope wind " if g.air.y > 0.0 else "lee ") + _signed(w)
		else:
			what = "sink " + _signed(w)
	_show("Air", what, UP if w > 0.15 else DOWN if w < -0.15 else INK)
	_show("Altitude", "%d m" % roundi(g.z))
	_show("Above the ground", "%d m" % roundi(g.agl()))
	var glide := "–"
	if flying and g.vz < -0.05:
		glide = "1:%d" % mini(99, roundi(sqrt(maxf(g.v * g.v - g.vz * g.vz, 0.0)) / -g.vz))
	_show("Glide", glide)
	_show("Heading", "%03d°" % (roundi(rad_to_deg(g.hdg)) % 360))
	var bank := roundi(rad_to_deg(absf(g.bank)))
	_show("Bank", ("%d° %s" % [bank, "right" if g.bank > 0.0 else "left"]) if bank > 0 else "level")
	var brakes := ""
	if g.brake:
		brakes = "airbrakes  " if flying else "brake  "
	_show("Throttle", "%s%d%%" % [brakes, roundi(g.throttle * 100.0)])
	hud.throttle_bar.value = g.throttle
	var fuel := "%.1f L" % g.fuel
	if g.power() > 0.02:
		var left := g.fuel / (g.power() * Glider.FUEL_L / Glider.FUEL_FULL_MIN)      # minutes
		fuel = "%s    %s" % [("%d s" % roundi(left * 60.0)) if left < 1.0 else ("%d min" % roundi(left)), fuel]
	_show("Fuel", fuel)
	hud.fuel_bar.value = g.fuel / Glider.FUEL_L
	hud.fuel_bar.add_theme_stylebox_override("fill", _flat(DOWN if g.fuel / Glider.FUEL_L < 0.2 else ACCENT, 3))
	var slowest := flying and g.v < Glider.V_STALL * sqrt(1.0 / cos(g.bank)) * 1.06
	var text := "in the air"
	var col := INK
	if g.state == Glider.CRASHED:
		text = "crashed"; col = WARN
	elif not flying:
		text = "rolling" if g.v > 0.5 else "on the ground"
	elif seen_part < 0.05:
		text = "behind the mountain"; col = WARN
	elif seen_part <= 0.95:
		text = "half behind a crest"; col = WARN
	elif slowest:
		text = "at its slowest"
	_show("Glider", text, col)
	if target == null:
		_show("Target", "none (M: click one)", DIM)
		_show("Glide to it", "–")
	else:
		var to := Vector2(target.x - g.x, target.y - g.y)
		var bearing := roundi(fposmod(rad_to_deg(atan2(to.x, to.y)), 360.0)) % 360
		_show("Target", "%s · %03d°" % [_far(to.length()), bearing], TARGET)
		var over: float = g.z - target.z
		if over <= 0.0:
			_show("Glide to it", "below it", DOWN)
		else:
			var need := to.length() / over          # (it glides 1:38 at best, in still air)
			_show("Glide to it", "1:%d" % mini(999, roundi(need)), UP if need <= 25.0 else WARN if need <= 38.0 else DOWN)

	var show := _banner_text != "" and (_banner_keep or Time.get_ticks_msec() < _banner_until)
	banner.visible = show
	if show:
		var a := _area()
		if banner_label.text != _banner_text:
			var wide := minf(680.0, a.size.x - 40.0)        # one line when it fits, wrapped at this width when not
			var wrap := font.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20.0 > wide
			banner_label.text = _banner_text
			banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
			banner_label.custom_minimum_size.x = (wide - 20.0) if wrap else 0.0
		banner.reset_size()
		banner.position = Vector2(a.position.x + (a.size.x - banner.size.x) / 2.0, 12.0)
		if rts_map.visible:                 # over the map: under its lines of text, on the left
			banner.position = Vector2(14.0, 92.0)
		elif cockpit.visible and cockpit.get_rect().intersects(banner.get_rect()):   # not over the cockpit view's top
			banner.position.y = a.end.y - banner.size.y - 12.0
