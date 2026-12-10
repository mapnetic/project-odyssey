extends Control
## The flight test in Godot: a motor glider flying in real metres over the land as a whole, seen as real-time
## strategy games show their maps (rts_map.gd: the scene's final render made once more by a parallel camera, from the
## south, 35 degrees down; the glider, its shadow, the strip and the thermals drawn on it where they truly are).
## Here: the instruments' panel beside it, the keys, the cockpit view's window over it (cockpit.gd), the station's
## console over everything (console.gd), the target picked on the map (in the cockpit view; G: the eye kept on it).
## V: flown by the mouse, as War Thunder's mouse aim (the cockpit view filling the picture, the mouse held by the
## game: where it points the glider goes; glider.gd step_aim).
## What flies: the glider, and, D, a quadcopter launched from it (quad.gd: to look at something close; two
## aboard), the glider circling over it on its own meanwhile; D near the glider takes it back. `glider` is the one
## flown. People walk the paths near the strip (people.gd, the cockpit's: they hear the one flown), on the flight's
## clock.
## The glider is the mother drone, and the map is her camera's picture (Adrian, 9 Dec 2026: "the mother flies to a
## fixed point and sees, in effect, the rendered 2.5D image"), and her own window, her camera, shows that render
## itself, not the land drawn live ("I want that 2.5D Blender render to be the mother drone's viewpoint"). Her
## point: south of the ridge's top (the highest ground the finest blocks show), on the line the map's camera looks
## along (north, the map's pitch down) at START_ALT; the game starts with her there, circling it by herself (P: back
## to it; a flight key: flown by hand). While a quadcopter is out she circles over it, then goes back to her point.

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")
const Quad := preload("res://scripts/quad.gd")
const Cockpit := preload("res://scripts/cockpit.gd")
const RtsMap := preload("res://scripts/rts_map.gd")
const Console := preload("res://scripts/console.gd")

const SCENE_DIR := "res://data/craiului"
const SIDE := 300.0                 # px: the instruments' panel, beside the map (it hides none of it)
const AIR := false                  # the air (the thermals, the wind on the slopes): left out for now (Adrian, 8 Dec:
                                    # a freer flight first); the scene's air stays in it, true brings it back
const START_ALT := 6000.0           # m above the sea: the game starts in the air so high (Adrian, 9 Dec), holding it; A too
const AIR_START := Vector4(1200.0, 2900.0, 900.0, 200.0)   # A: in the air here (x, y m), so high above the ground,
                                                            # heading so (degrees): before the ridge's north-eastern end
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const ACCENT := Color("9ad8ff")
const WARN := Color("ffcf5a")
const UP := Color("7fe0a8")
const DOWN := Color("ff8a6a")
const TARGET := Color(1.0, 0.45, 0.85)
const AIM_KEYS := deg_to_rad(50.0)  # a second: the aim moved by an arrow held, flown by the mouse
const QUADS := 2                    # quadcopters aboard the glider at the start
const LINK_RANGE := 25000.0         # m: the quadcopter's radio reaches the mother so far at most (fading from 3/4 of it)
const LINK_SAMPLES := 64            # points along the line between them, looked at for the ground in the way
const DOCK := Vector2(500.0, 150.0) # m: the quadcopter taken back aboard this near the glider, across and down
const ORBIT := 300.0                # m: the glider circles the quadcopter so wide, meanwhile
const CHARGE := 6.0                 # % a minute: the quadcopter's battery charged aboard
const STATION_R := 900.0            # m: the mother circles her point so wide
const CAMERA := "MOTHER S"          # her name on her camera's picture (the one in the south; later one each side)

var scene: SceneData
var glider: Glider                  # what is flown: the plane (the glider) or its quadcopter
var plane: Glider
var quad: Quad
var quads := QUADS                  # quadcopters left (one may be out)
var quad_out := false
var _orbit_z := 0.0                 # the height the glider circles at while the quadcopter is out
var on_station := false             # the mother on her point, circling it by herself (her camera: the map)
var station := Vector3.INF          # her point: the middle of her circle (x, y), her height there (z); INF: none
var station_look := Vector3.INF     # the place her camera looks at: the ridge's top (the highest the finest render shows)
var _mouse_before := false          # flown by the mouse before the quadcopter went out (it is flown so: Adrian, 9 Dec)
var font: Font
var show_air := true
var show_cockpit := true
var ui_scale := 1.0                 # a screen with scaled text: everything drawn this much larger
var time_x := 1.0
var _banner_text := ""
var _banner_until := 0
var _banner_keep := false
var _trial: Object                  # a script run with the game (--trial <file.gd>), for trying it without hands
# the nodes
var hud := {}                       # the instruments' labels and bars, by name
var banner: PanelContainer
var banner_label: Label
var follow_box: CheckBox
var air_box: CheckBox
var cockpit: Cockpit                # the view from the glider's seat, in its small window
var cockpit_box: CheckBox
var lidar_box: CheckBox
var mouse_box: CheckBox
var help_grid: GridContainer        # the keys, as what is flown takes them
var rts_map: RtsMap                 # the land as a whole, the glider on it: the flight's view
var console: Console                # the station's console: the start, and the hub (Esc), over everything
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
	scene = SceneData.new()
	var err := scene.open(SCENE_DIR)
	if err != "":
		_stop("The scene could not be read: %s.\nMake it with tools/export_flight.py (the repository's README)." % err)
		return
	if not AIR:
		scene.has_air = false
	plane = Glider.new(scene)
	plane.said.connect(_say)
	plane.air_start = AIR_START
	plane.start_alt = START_ALT if args.find("--trial") < 0 else 0.0   # (the trials fly from the old start, by the wall)
	quad = Quad.new(scene)
	quad.said.connect(_say)
	glider = plane

	rts_map = RtsMap.new()
	add_child(rts_map)
	rts_map.setup(SCENE_DIR, font, ui_scale, scene.title)
	if not rts_map.ready_to_show:
		_stop("There is no map yet: tools/map_render.py makes it (the repository's README).")
		return
	rts_map.offset_left = SIDE
	rts_map.target_set.connect(_set_target)
	cockpit = Cockpit.new()
	cockpit.remember = args.find("--trial") < 0     # (a trial leaves the window's remembered place alone)
	cockpit.adaptive = args.find("--trial") < 0     # (and its frames, flown by script, are not the game's pace)
	add_child(cockpit)
	cockpit.setup(scene, glider, font)
	cockpit.closed.connect(_set_cockpit.bind(false))
	rts_map.attach(scene, glider, cockpit.land_textures)   # (the land beyond the map: the cockpit view's pictures)
	cockpit.lay_map(rts_map.pieces_3d(), rts_map.info, RtsMap.BEYOND_TINT)   # (the map's painting on its ground)
	cockpit.lay_lens(rts_map.copy_picture(), rts_map.map_px, rts_map.detail.merge(rts_map.fine), float(rts_map.info.mpp))
	_find_station()
	_build_hud()
	move_child(cockpit, -1)             # (the cockpit view's window and the messages over the map and the panel)
	move_child(banner, -1)
	console = Console.new()
	add_child(console)
	console.setup(self)
	console.open_feed.connect(_open_feed)
	console.open_map.connect(_open_map_from_console)
	console.shut_down.connect(func() -> void: get_tree().quit())
	resized.connect(_on_resized)
	_on_resized()
	_reset(plane.start_alt > 0.0)       # (the game: in the air, high; a trial: on the strip)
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


func _stop(why: String) -> void:        # nothing to fly: say why
	var l := Label.new()
	l.text = why
	l.position = Vector2(40, 40)
	add_child(l)
	set_process(false)


func _process(delta: float) -> void:
	if _trial != null and _trial.has_method("tick") and _trial.tick(self, delta):
		return                          # (the trial flies it itself)
	if console.visible:
		return                          # (the flight waits while the console is shown)
	var dt := minf(delta, 0.1) * time_x
	cockpit.step_people(dt)             # (the people near the strip: they walk on, hear the one flown)
	var c_throttle := int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S))
	var c_turn := int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT))
	var c_nose := int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP))
	if cockpit.aim_on and (c_turn != 0 or c_nose != 0):     # (flown by the mouse, the arrows move the aim too)
		cockpit.aim_by(Vector2(c_turn, c_nose) * AIM_KEYS * minf(delta, 0.1) / Cockpit.AIM_PER_PX)
	var by_herself := on_station and glider == plane and plane.state == Glider.AIR
	if by_herself and (c_throttle != 0 or c_turn != 0 or c_nose != 0 or Input.is_key_pressed(KEY_SPACE)):
		_leave_station()                # (a flight key: the mother flown by hand)
		by_herself = false
	while dt > 0.0:
		var step := minf(dt, 0.02)
		if by_herself:
			_circle_step(step, Vector2(station.x, station.y), STATION_R, station.z)
		elif cockpit.aim_on:
			glider.step_aim(step, c_throttle, cockpit.aim_yaw, cockpit.aim_pitch, Input.is_key_pressed(KEY_SPACE))
		else:
			glider.step(step, c_throttle, c_turn, c_nose, Input.is_key_pressed(KEY_SPACE))
		tend(step)
		dt -= step
	refresh(delta)


## What goes on besides what is flown, a step of dt: the glider circling while the quadcopter is out, the quadcopter
## lost (broken, or down with its battery empty), or charged aboard.
func tend(dt: float) -> void:
	if not quad_out:
		quad.fuel = minf(100.0, quad.fuel + CHARGE / 60.0 * dt)
		return
	_orbit_step(dt)
	if quad.state == Glider.CRASHED:
		_lose_quad(quad.why)
	elif quad.fuel <= 0.0 and quad.state == Glider.GROUND:
		_lose_quad("its battery ran out %s from the glider" % _far(Vector2(quad.x - plane.x, quad.y - plane.y).length()))


## Flown by the mouse: its moves, its right button and its wheel are the flight's (held by the game, the pointer
## hidden); a click takes it back when it was let go (another window's).
func _input(e: InputEvent) -> void:
	if cockpit == null or not cockpit.aim_on or console.visible:
		return
	if e is InputEventMouseMotion:
		cockpit.aim_by(e.screen_relative)
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				cockpit.free_look = e.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if e.pressed:
					cockpit.zoom_by(1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					cockpit.zoom_by(-1.0)
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					_hold_mouse(true)
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:     # the window left (another one in front) and back: the mouse let go, held again
	if cockpit == null or not cockpit.aim_on:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold_mouse(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_hold_mouse(true)


func _hold_mouse(on: bool) -> void:
	if _trial == null:                  # (a trial has no hand on it)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _set_mouse_flight(on: bool) -> void:
	if on and not cockpit.ready_to_show:
		return
	if on and on_station and glider == plane:
		_leave_station()
	if on and not show_cockpit:
		_set_cockpit(true)
	cockpit.set_aim(on)
	mouse_box.set_pressed_no_signal(cockpit.aim_on)
	_hold_mouse(cockpit.aim_on)
	if cockpit.aim_on:
		_say("Flown by the mouse: it goes where you aim. Right button: look round; wheel: zoom; V: back to the map.", false)


## The map, the instruments and the cockpit view brought up to the glider as it is now.
func refresh(_delta := 0.016) -> void:
	_update_camera()
	rts_map.show_air = show_air
	rts_map.note()
	_update_hud()
	cockpit.link = link()
	cockpit.refresh(show_air)
	rts_map.lens = cockpit.lens_rect() if show_cockpit else Rect2()   # (her window's part of the picture, on the map)


## How well the quadcopter hears the mother (1: clear; 0: lost): the line between them over the ground (cut by a
## crest by more than 40 m: lost), and how far apart they are (LINK_RANGE). With none out, 1.
func link() -> float:
	if not quad_out:
		return 1.0
	var a := Vector3(plane.x, plane.y, plane.z)
	var b := Vector3(quad.x, quad.y, quad.z + 1.0)
	var worst := INF
	for k in range(1, LINK_SAMPLES):
		var p := a.lerp(b, float(k) / LINK_SAMPLES)
		worst = minf(worst, p.z - scene.ground_at(p.x, p.y))
	return smoothstep(-40.0, 10.0, worst) * (1.0 - smoothstep(0.75 * LINK_RANGE, LINK_RANGE, a.distance_to(b)))


func _area() -> Rect2:                  # where the map shows: the window beside the panel
	return Rect2(SIDE, 0.0, maxf(size.x - SIDE, 50.0), maxf(size.y, 50.0))


func _on_resized() -> void:
	cockpit.place(_area(), ui_scale)


func _unhandled_key_input(e: InputEvent) -> void:   # (the map takes its own first: F, M, Home, + -)
	if not (e is InputEventKey) or not e.pressed or e.echo or glider == null:
		return
	match e.keycode:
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
		KEY_B:                          # the LiDAR's scan: a sweep out from the drone now
			if cockpit.lidar_on:
				cockpit.scan()
		KEY_G:
			_lock_on_target()
		KEY_V:
			_set_mouse_flight(not cockpit.aim_on)
		KEY_ESCAPE:
			_set_mouse_flight(false)
			console.show_hub()
			_view_cockpit()
		KEY_R:
			_reset(false)
		KEY_A:
			_reset(true)
		KEY_PAGEUP, KEY_E:
			_hold_by(1)
		KEY_PAGEDOWN, KEY_Q:
			_hold_by(-1)
		KEY_H:
			_hold_toggle()
		KEY_P:
			_to_station()
		KEY_X:
			glider.throttle = 0.0
		KEY_D:
			if quad_out:
				_dock_quad()
			else:
				_launch_quad()


## D: a quadcopter launched from the glider and flown; the glider circles over it, holding its height.
func _launch_quad() -> void:
	if plane.state == Glider.CRASHED:
		return
	if quads <= 0:
		_say("No quadcopter left aboard. R: back to the strip (two again).", false)
		return
	_mouse_before = cockpit.aim_on      # (the quadcopter flown by the mouse; the glider, back, as it was)
	quad.launch(plane)
	quad_out = true
	_orbit_z = plane.z
	_fly(quad)
	if not cockpit.aim_on:              # (after: the mouse flies the quadcopter, the mother keeps her point)
		_set_mouse_flight(true)


## D again: the quadcopter taken back aboard, when it is near enough (DOCK); its battery charged there.
func _dock_quad() -> void:
	var across := Vector2(quad.x - plane.x, quad.y - plane.y).length()
	var under := plane.z - quad.z
	if plane.state == Glider.GROUND:
		across = Vector2(quad.x - plane.x, quad.y - plane.y).length()
		under = 0.0
	if across > DOCK.x or absf(under) > DOCK.y:
		_say("Too far from the glider to be taken back: it is %s away, %d m %s. Come within %d m, %d m under it." % [
				_far(across), roundi(absf(under)), "up" if under > 0.0 else "down", roundi(DOCK.x), roundi(DOCK.y)], false)
		return
	quad_out = false
	_fly(plane)
	if cockpit.aim_on != _mouse_before:
		_set_mouse_flight(_mouse_before)
	_say("The quadcopter back aboard (its battery %d%%, charging). D: out again." % roundi(quad.fuel), false)


func _lose_quad(why: String) -> void:   # crashed, or down with its battery empty: it stays where it is
	quads -= 1
	quad_out = false
	_fly(plane)
	if cockpit.aim_on != _mouse_before:
		_set_mouse_flight(_mouse_before)
	_say("The quadcopter is lost: %s. %d left aboard." % [why, quads], true)


func _fly(c: Glider) -> void:           # what is flown now: the cockpit view, the map, the panel follow it
	glider = c
	cockpit.glider = c
	cockpit.other = plane if c == quad else null
	rts_map.glider = c
	rts_map.other = plane if c == quad else null
	rts_map.clear_trail()
	_update_camera()
	if c == plane and on_station:       # (back from the quadcopter: the view stays where it is, the mother not followed)
		rts_map.set_follow(false)
	else:
		rts_map.set_follow(true, true)
	_name_rows()
	_fill_help()


## The glider on its own while the quadcopter flies: round it, ORBIT wide, to the right, at the height it had; the
## throttle as the height asks.
func _orbit_step(dt: float) -> void:
	_circle_step(dt, Vector2(quad.x, quad.y), ORBIT, _orbit_z)


## The glider flown by itself round a place (its middle), so wide, to the right (from farther off, in to it), at a
## height (held, or the throttle as it asks).
func _circle_step(dt: float, middle: Vector2, radius: float, height: float) -> void:
	if plane.state != Glider.AIR:
		return
	var out := Vector2(plane.x - middle.x, plane.y - middle.y)
	var d := maxf(out.length(), 1.0)
	out /= d
	var way := Vector2(out.y, -out.x) - out * clampf(1.5 * (d - radius) / radius, -1.0, 1.0)
	var c_throttle := 1 if plane.z < height - 3.0 else (-1 if plane.z > height + 3.0 else 0)
	plane.step_aim(dt, c_throttle, atan2(way.x, way.y), clampf((height - plane.z) * 0.01, -0.1, 0.1), false)


## The mother's point: south of the finest blocks' middle, on the line the map's camera looks along, at START_ALT.
func _find_station() -> void:
	var p := Vector3(0.0, 0.0, -INF)    # her camera on the ridge: the highest ground the finest render shows (every
	for j in range(0, scene.g_ny, 5):   # 100 m; not the blocks' middle: they need not make a rectangle)
		for i in range(0, scene.g_nx, 5):
			var x := scene.g_x0 + i * scene.g_cell
			var y := scene.g_y1 - j * scene.g_cell
			var z := scene.ground_at(x, y)
			if z > p.z and rts_map.in_detail(rts_map.map_px(x, y, z)):
				p = Vector3(x, y, z)
	if p.z == -INF:
		return
	station_look = p
	var back: float = (START_ALT - p.z) / tan(deg_to_rad(float(rts_map.info.pitch)))   # (the camera looks north)
	station = Vector3(p.x, p.y - back, START_ALT)
	rts_map.station = station
	rts_map.station_r = STATION_R


## P: the mother back to her point (at START_ALT), circling it by herself; the map her camera's picture.
func _to_station() -> void:
	if station == Vector3.INF:
		return
	if plane.state != Glider.AIR:
		_say("The mother goes to her point only from the air (A: in the air, on it).", false)
		return
	if glider == plane and cockpit.aim_on:
		_set_mouse_flight(false)
	on_station = true
	plane.set_hold(station.z)
	_orbit_z = plane.hold_alt
	var off := Vector2(plane.x - station.x, plane.y - station.y).length()
	if glider == plane:
		_update_camera()
		rts_map.show_fine()
		_say("The mother to her point (%s away), %d m up: she circles it by herself, her camera on the land. W S or the arrows: flown by hand." % [
				_far(maxf(off - STATION_R, 0.0)), roundi(station.z)], false)
	else:
		_say("The mother back to her point once the quadcopter is aboard (meanwhile she circles over it).", false)


func _leave_station() -> void:          # a flight key: the mother flown by hand
	on_station = false
	_update_camera()
	rts_map.clear_trail()               # (her circles round the point: not her way)
	rts_map.set_follow(true)
	_say("The mother off her point, flown by hand. P: back to it.", false)


## The map's caption as her camera's, and whether she is on her point there (not drawn in her own picture).
func _update_camera() -> void:
	if station == Vector3.INF:
		return
	var state := "on the ground"
	var on_it := false
	if plane.state == Glider.AIR:
		if glider == quad:
			state = "over the quadcopter, its relay" + ("; then back to her point" if on_station else "")
		elif on_station:
			var off := Vector2(plane.x - station.x, plane.y - station.y).length()
			on_it = off < STATION_R * 1.5
			state = ("on her point  ·  %d m  ·  %s south" % [roundi(plane.z), _far(station_look.y - station.y)]) if on_it \
					else "going to her point, %s off" % _far(off - STATION_R)
		else:
			state = "flown by hand; P: back to her point"
	rts_map.camera_on = on_it
	cockpit.set_watch(station_look if on_it else null)  # (her window: the render itself, on the ridge's top)
	cockpit.set_lens(on_it)
	rts_map.caption = PackedStringArray(["%s  ·  CAMERA  ·  north, %d° down" % [CAMERA, roundi(float(rts_map.info.pitch))],
			state])


func _set_air(on: bool) -> void:
	show_air = on and scene.has_air
	air_box.set_pressed_no_signal(show_air)


func _set_cockpit(on: bool) -> void:
	if not on and cockpit.aim_on:
		_set_mouse_flight(false)
	show_cockpit = on and cockpit.ready_to_show
	_view_cockpit()
	cockpit_box.set_pressed_no_signal(show_cockpit)


func _set_lidar(on: bool, calm := true) -> void:
	if on and not (cockpit.ready_to_show and cockpit.lidar.ready_to_show):
		_say("There is no LiDAR data for this scene yet: tools/export_lidar.py makes it (the README).", false)
	elif cockpit.set_lidar(on, calm) and on and not show_cockpit:
		_set_cockpit(true)              # (asked for: shown)
	lidar_box.set_pressed_no_signal(cockpit.lidar_on)


func _open_map_from_console() -> void:  # the flight, the whole map shown
	_open_feed()
	rts_map.show_whole()


func _open_feed() -> void:
	console.visible = false
	_view_cockpit()


func _view_cockpit() -> void:           # the map and the cockpit view drawn while the flight is on the screen (not
	rts_map.visible = not console.visible                    # under the console)
	cockpit.show_view(show_cockpit and not console.visible)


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
		_say("No target: click a place on the map.", false)
		return
	if not show_cockpit:
		_set_cockpit(true)
	cockpit.set_locked(not cockpit.locked)
	if cockpit.aim_on and cockpit.locked:
		_say("Flying to the target: the aim turned to it, the height yours (up and down with the mouse). Move the mouse sideways: free.", false)


## PgUp, PgDn (E, Q): the height the glider holds 500 m higher or lower (the quadcopter flown or not); it goes there on
## its own, level, in seconds (a hand from outside the flight, to see the land from any height).
func _hold_by(k: int) -> void:
	if plane.state != Glider.AIR:
		_say("The glider holds a height only in the air (A: in the air).", false)
		return
	var base: float = plane.hold_alt if plane.hold_alt >= 0.0 else snappedf(plane.z, Glider.HOLD_STEP)
	plane.set_hold(base + k * Glider.HOLD_STEP)
	_orbit_z = plane.hold_alt
	_say("The glider to %d m, holding it there. PgUp PgDn (E Q): 500 m higher, lower; H: flown free." % roundi(plane.hold_alt), false)


func _hold_toggle() -> void:            # H: the height held where it is, or let go (flown free)
	if plane.state != Glider.AIR:
		_say("The glider holds a height only in the air (A: in the air).", false)
	elif plane.hold_alt >= 0.0:
		plane.set_hold(-1.0)
		_orbit_z = plane.z
		_say("The glider flown free: its height yours. H: held again.", false)
	else:
		plane.set_hold(snappedf(plane.z, 10.0))
		_orbit_z = plane.hold_alt
		_say("The glider holding %d m. PgUp PgDn (E Q): 500 m higher, lower; H: flown free." % roundi(plane.hold_alt), false)


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


## The glider back to the strip (or in the air: in the game, on her point), its quadcopters aboard, charged.
func _reset(in_air: bool) -> void:
	quad_out = false
	quads = QUADS
	quad.fuel = 100.0
	var at_point := in_air and plane.start_alt > 0.0 and station != Vector3.INF
	on_station = false
	if glider != plane:
		_fly(plane)
		if cockpit.aim_on != _mouse_before:
			_set_mouse_flight(_mouse_before)
	if at_point and cockpit.aim_on:
		_set_mouse_flight(false)
	plane.air_start = Vector4(station.x + STATION_R, station.y, AIR_START.z, 180.0) if at_point else AIR_START
	plane.reset(in_air)
	on_station = at_point
	rts_map.clear_trail()
	_update_camera()
	if on_station:
		rts_map.show_fine()
		_say("The mother on her point, %d m up, %s south of the ridge's top, circling it by herself. Her window: her camera, the Blender render itself (drag, wheel). D: a quadcopter; W S or the arrows: flown by hand; P: back to her point." % [
				roundi(plane.z), _far(station_look.y - station.y)], false)
	else:
		rts_map.set_follow(true, true)


func _say(text: String, keep: bool) -> void:
	_banner_text = text
	_banner_keep = keep
	_banner_until = Time.get_ticks_msec() + 6000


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
			var name_label := _label(n, DIM)
			hud["name:" + n] = name_label
			grid.add_child(name_label)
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
	add_rows.call((["Air"] if scene.has_air else []) + ["Altitude", "Above the ground", "Glide", "Heading", "Bank", "Throttle"])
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
	for item: Array in [["Strip", false, "Back to the strip, the tank full (R)"], ["Air", true, "In the air, the mother on her point (A)"]]:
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
	follow_box.toggled.connect(func(on: bool) -> void: rts_map.set_follow(on))
	box.add_child(follow_box)
	air_box = CheckBox.new()
	air_box.text = "Thermals (T)"
	air_box.button_pressed = scene.has_air
	air_box.disabled = not scene.has_air
	air_box.focus_mode = Control.FOCUS_NONE
	air_box.toggled.connect(func(on: bool) -> void: show_air = on)
	air_box.visible = scene.has_air     # (the air left out: nothing to show)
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
	mouse_box = CheckBox.new()
	mouse_box.text = "Fly with the mouse (V)"
	mouse_box.disabled = not cockpit.ready_to_show
	mouse_box.focus_mode = Control.FOCUS_NONE
	mouse_box.toggled.connect(_set_mouse_flight)
	box.add_child(mouse_box)
	var legend := _label(("Yellow: thermals, their rise in m/s at their foot and top. The white ring: a thermal at the glider's height; inside it, it rises. " if scene.has_air else "") + "Pink: the target.", DIM, 12)
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(legend)

	help_grid = GridContainer.new()
	help_grid.columns = 2
	help_grid.add_theme_constant_override("h_separation", 10)
	help_grid.add_theme_constant_override("v_separation", 1)
	box.add_child(help_grid)
	_fill_help()
	_name_rows()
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


func _fill_help() -> void:              # the keys, as what is flown takes them
	for c in help_grid.get_children():
		c.queue_free()
	var m := glider == quad
	var own := [["W S", "ahead (to 65 km/h); X: none"], ["↑ ↓", "up, down; neither: it holds its height"],
			["← →", "turn (where it stands, too)"], ["Space", "stop; falling: its rotors on now (by themselves %d m over the ground)" % roundi(Quad.Q_HOVER_AT)],
			["D", "back aboard (within %d m of the glider, %d m under it)" % [roundi(DOCK.x), roundi(DOCK.y)]]] if m else [
			["W S", "throttle; X: engine off"], ["↑ ↓", "nose up: slower; down: faster"],
			["← →", "bank (it stays banked and circles); the other arrow levels it"],
			["Space", "airbrakes; on the ground, the brake"],
			["D", "a quadcopter dropped, to look close: it falls, then hovers (the glider circles over it)"]]
	var flown := "fly with the mouse (as War Thunder): it goes where you aim%s; right button: look round; wheel: zoom; G: to the target; V again: the map" % (
			" (up or down: it rises or sinks)" if m else "")
	for item: Array in [["V", flown]] + own + [["P", "the mother to her point (%d m, south of the ridge): she circles it by herself; her window her camera: the Blender render (drag, wheel)" % roundi(START_ALT)],
			["R  A", "to the strip; in the air, on her point"],
			["PgUp PgDn", "the glider's height held 500 m higher, lower (also E, Q); H: held there, or flown free"],
			["Mouse", "wheel: zoom; drag: move (the view stops following)"], ["F", "follow it"],
			["M", "the whole map; again: back to it"],
			["Click", "the target; right click: none"],
			["G", "the cockpit view kept on the target; drag the view: free"], ["Esc", "the station's console"],
			["L", "the cockpit view as the probe's sensors see it (LiDAR): calm; again: vivid; again: off"],
			["B", "in the LiDAR: a scan, a sweep out from the drone"],
			["View", "drag it: look round; double click it: ahead; the wheel over it: zoom (x8 at most)"],
			["Window", "the cockpit view: drag its title; pull its edges; double click its title: large"]]:
		help_grid.add_child(_label(item[0], INK, 12))
		var d := _label(item[1], DIM, 12)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		help_grid.add_child(d)


func _name_rows() -> void:              # the panel's rows named for what is flown
	var m := glider == quad
	var names := {"Throttle": "Ahead" if m else "Throttle", "Fuel": "Battery" if m else "Fuel",
			"Glider": "Quadcopter" if m else "Glider", "Glide to it": "Full ahead to it" if m else "Glide to it"}
	for n: String in names:
		hud["name:" + n].text = names[n]
	hud["name:Glide"].visible = not m
	hud["Glide"].visible = not m
	follow_box.text = "Follow the quadcopter (F)" if m else "Follow the glider (F)"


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
	var m := g == quad
	var flying := g.state == Glider.AIR
	var kmh := roundi(g.v * Glider.KMH)
	_show("Speed", ("set %d    %d km/h" % [roundi(g.vset * Glider.KMH), kmh]) if flying and not cockpit.aim_on and not m else "%d km/h" % kmh)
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
	if hud.has("Air"):
		_show("Air", what, UP if w > 0.15 else DOWN if w < -0.15 else INK)
	var alt := "%d m" % roundi(g.z)
	if g == plane and plane.holding():  # (the height it holds, or where it is going)
		alt += ", held" if absf(plane.hold_alt - g.z) < 5.0 else " → %d" % roundi(plane.hold_alt)
	_show("Altitude", alt)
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
		brakes = "stop  " if m else "airbrakes  " if flying else "brake  "
	_show("Throttle", "%s%d%%" % [brakes, roundi(g.throttle * 100.0)])
	hud.throttle_bar.value = g.throttle
	var fuel := "%.1f L" % g.fuel
	if m:                               # the battery: how long it lasts, flying so
		fuel = "%d%%" % roundi(g.fuel)
		if quad.draining() > 0.0:
			fuel = "%d min    %s" % [roundi(g.fuel / quad.draining()), fuel]
	elif g.power() > 0.02:
		var left := g.fuel / (g.power() * Glider.FUEL_L / Glider.FUEL_FULL_MIN)      # minutes
		fuel = "%s    %s" % [("%d s" % roundi(left * 60.0)) if left < 1.0 else ("%d min" % roundi(left)), fuel]
	_show("Fuel", fuel)
	hud.fuel_bar.value = g.fuel_share()
	hud.fuel_bar.add_theme_stylebox_override("fill", _flat(DOWN if g.fuel_share() < 0.2 else ACCENT, 3))
	var slowest := flying and not m and g.v < Glider.V_STALL * sqrt(1.0 / cos(g.bank)) * 1.06
	var text := "in the air"
	if g == plane and rts_map.camera_on:
		text = "on her point"
	var col := INK
	if g.state == Glider.CRASHED:
		text = "crashed"; col = WARN
	elif not flying:
		text = "rolling" if g.v > 0.5 else "on the ground"
	elif rts_map.seen_part < 0.05:
		text = "behind the mountain"; col = WARN
	elif rts_map.seen_part <= 0.95:
		text = "half behind a crest"; col = WARN
	elif slowest:
		text = "at its slowest"
	elif m and quad.falling:
		text = "rotors starting" if quad.spinning > 0.0 else "falling"
	elif m and quad.braking:
		text = "stopping its fall"
	elif m and g.v < 0.3:
		text = "hovering"
	if m:                               # how far the glider is: near enough to be taken back aboard?
		var across := Vector2(quad.x - plane.x, quad.y - plane.y).length()
		text += "  ·  glider %s" % _far(across)
		if col == INK and (across > DOCK.x or absf(plane.z - quad.z) > DOCK.y):
			col = DIM
	else:
		text += "  ·  %d aboard" % quads
	_show("Glider", text, col)
	follow_box.set_pressed_no_signal(rts_map.follow)
	if target == null:
		_show("Target", "none (click the map)", DIM)
		_show("Glide to it", "–")
	else:
		var to := Vector2(target.x - g.x, target.y - g.y)
		var bearing := roundi(fposmod(rad_to_deg(atan2(to.x, to.y)), 360.0)) % 360
		_show("Target", "%s · %03d°" % [_far(to.length()), bearing], TARGET)
		var over: float = g.z - target.z
		if m:                           # the quadcopter: how long at full ahead
			var t := to.length() / Quad.Q_V_AHEAD
			_show("Glide to it", ("%d min" % roundi(t / 60.0)) if t >= 60.0 else ("%d s" % roundi(t)), UP)
		elif over <= 0.0:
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
		if cockpit.visible and cockpit.full:                 # filling the picture: under its heading's tape
			banner.position.y = cockpit.position.y + Cockpit.TITLE + 46.0
		elif cockpit.visible and cockpit.get_rect().intersects(banner.get_rect()):   # not over the cockpit view's top
			banner.position.y = a.end.y - banner.size.y - 12.0
