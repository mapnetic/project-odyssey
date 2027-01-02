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
## Two kinds only (Adrian, 10 Dec 2026: "there will be 2 types: the main drone that flies and quadcopter probes with
## fixed-point flight ... nothing else"): the glider is the main drone, and it flies (no point of its own to circle);
## the quadcopters hold their place (quad.gd). The map is the map from before (rts_map.gd): the area as it was,
## rendered from the data gathered before the game's event; the cockpit view is the live eye (over the sea of fog,
## the land; in it, white; the LiDAR through it). The game starts with the glider at START_ALT south of the ridge's
## top, the highest ground the finest blocks show, flying towards it.

const SceneData := preload("res://scripts/scene_data.gd")
const Glider := preload("res://scripts/glider.gd")
const Quad := preload("res://scripts/quad.gd")
const Robot := preload("res://scripts/robot.gd")
const Wing := preload("res://scripts/wing.gd")
const Cockpit := preload("res://scripts/cockpit.gd")
const RtsMap := preload("res://scripts/rts_map.gd")
const Console := preload("res://scripts/console.gd")
const Desk := preload("res://scripts/desk.gd")
const Fleet := preload("res://scripts/fleet.gd")
const Alerts := preload("res://scripts/alerts.gd")
const Timeline := preload("res://scripts/timeline.gd")
const GcsWindow := preload("res://scripts/gcs_window.gd")
const SarFeed := preload("res://scripts/sar_feed.gd")
const DroneBar := preload("res://scripts/drone_bar.gd")

const SCENE_DIR := "res://data/sector01"
const SIDE := 300.0                 # px: the instruments' panel, beside the map (it hides none of it)
const AIR := false                  # the air (the thermals, the wind on the slopes): left out for now (Adrian, 8 Dec:
                                    # a freer flight first); the scene's air stays in it, true brings it back
const START_ALT := 5000.0           # m above the sea: the game starts in the air so high (Adrian, 12 Dec: 5000 m for
                                    # now, not the bible's 10 km), flown free, never into the fog (glider.gd's floor); A too
const AIR_START := Vector4(1200.0, 2900.0, 900.0, 200.0)   # A: in the air here (x, y m), so high above the ground,
                                                            # heading so (degrees): before the ridge's north-eastern end
const INK := Color("e8eef0")
const DIM := Color("9fb0b8")
const ACCENT := Color("9ad8ff")
const WARN := Color("ffcf5a")
const UP := Color("7fe0a8")
const DOWN := Color("ff8a6a")
const TARGET := Color(1.0, 0.45, 0.85)
const ENDLESS_BATTERY := true       # the quadcopters' battery never spent (Adrian, 18 Dec 2026: "for now make the
                                    # drones' battery endless... while I test"; the trials: spent, as ever)
var seen_on_map := false            # the camera's view laid on the map: off (Adrian, 18 Dec 2026: "delete the cone...
                                    # we keep only the SAR strip"; one view at a time, the camera not on the screen with
                                    # the map); seen.gd turns it on to try it
const PLAN_EVERY := 1.0             # s: the ways the drones sent somewhere will fly worked out again so often
const PLAN_MOST := 400.0            # s: and so far ahead at most
const HAND_PX := 60.0               # px: the mouse moved so far while a drone flies by itself: it is taken by hand
const AIM_KEYS := deg_to_rad(50.0)  # a second: the aim moved by an arrow held, flown by the mouse
const QUADS := 2                    # quadcopters aboard the glider at the start
const LINK_RANGE := 25000.0         # m: the quadcopter's radio reaches the mother so far at most (fading from 3/4 of it)
const LINK_SAMPLES := 64            # points along the line between them, looked at for the ground in the way
const DOCK := Vector2(500.0, 150.0) # m: the quadcopter taken back aboard this near the glider, across and down
const ORBIT := 300.0                # m: the glider circles the quadcopter so wide, meanwhile
const CHARGE := 6.0                 # % a minute: the quadcopter's battery charged aboard
const RECOVER_CLEAR := 300.0        # m: the Mother kept so high over the ground at least, coming down to meet it
const RECOVER_SINK := 11.5          # m/s: the Mother coming down to meet the quadcopter (her airbrakes out; trial
                                    # recovery.gd measures it), never under her floor over the fog

var scene: SceneData
var glider: Glider                  # what is flown: the plane (the glider) or its quadcopter
var plane: Glider
var quad: Quad
var quads := QUADS                  # quadcopters left (one may be out)
var quad_out := false
var robot: Robot                    # BOT-1, the walking robot (aboard the Mother till set down)
var wing: Wing                      # WING-1, the fast fixed-wing drone (wing.gd; J: dropped, J again: back aboard)
var wing_out := false
var _wing_mid := Vector2.ZERO       # (where the Mother circles while it flies: where it was dropped)
var bot_out := false
var _seen_next := 0                 # (ms: when the camera's view on the map is worked out again)
var recovering := false             # the Mother coming down to meet the quadcopter, to take it aboard (Adrian, 14 Dec
                                    # 2026: "make the mother come down after the quad at the recovery")
var _orbit_z := 0.0                 # the height the glider circles at while the quadcopter is out
var ridge_top := Vector3.INF        # the highest ground the finest blocks show (the game starts south of it)
var _start := Vector4.ZERO          # the game's start in the air: x, y (m), START_ALT, the heading (degrees); 0: none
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
var desk: Desk                      # the ground station's desk: its windows, the session's bar, the taskbar
var map_win: GcsWindow              # the tactical map's window (in the middle)
var flight_win: GcsWindow           # the flight's panel's window (on the left)
var fleet_win: GcsWindow            # the fleet's cards (fleet.gd; on the right, under the camera)
var fleet: Control
var alerts_win: GcsWindow           # the alerts' list (alerts.gd; on the right, under the fleet)
var alerts: Control
var timeline_win: GcsWindow         # the next 15 minutes (timeline.gd; under the map)
var sar_win: GcsWindow              # the Mother's radar as a strip map (sar_feed.gd; over the map's lower left)
var sar_feed: SarFeed
var one_view := true                # one view on the screen at a time (Adrian, 15 Dec 2026: "so that only one rendering
                                    # appears on the screen at once"): the drone's camera filling the screen, or (M)
                                    # the map; never both. Off in the trials (the desk with the camera's window, as
                                    # before), unless a trial turns it on (set_one_view)
var map_screen := false             # one view: the map on the screen (M), the camera not drawn
var drone_bar: DroneBar             # one view: the drones' buttons along the top (drone_bar.gd)
var timeline: Control
var quads_lost: Array[String] = []  # why each quadcopter lost was lost, in turn (their cards say it)
var console: Console                # the station's console: the start, and the hub (Esc), over everything
var vario_bar: Control
var panel: PanelContainer           # the instruments
var target: Variant = null          # the place picked on the map (the scene's x, y, z), or null
var _auto_z := 0.0                  # m: the Mother, sent somewhere, circles there at this height
var _plan_in := 0.0                 # s: till the planned ways are worked out again
var _auto_said := false             # (the drone flown by itself: its coming there said)
var _hand_px := 0.0                 # (the mouse moved so far, px, while the drone flies by itself: by hand past HAND_PX)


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
	if args.find("--trial") < 0:        # no airstrip in the game (Adrian, 13 Dec 2026: "take the landing strip out of
		scene.strip = {}                # the landscape entirely"): the Mother starts in the air; the trials keep it
	plane = Glider.new(scene)
	plane.said.connect(_say)
	plane.air_start = AIR_START
	plane.start_alt = START_ALT if args.find("--trial") < 0 else 0.0   # (the trials fly from the old start, by the wall)
	quad = Quad.new(scene)
	quad.endless = ENDLESS_BATTERY and args.find("--trial") < 0
	quad.said.connect(_say)
	robot = Robot.new(scene)
	robot.said.connect(_say)
	wing = Wing.new(scene)
	wing.said.connect(_say)
	glider = plane

	desk = Desk.new()                   # (Adrian, 14 Dec 2026: the ground station, windows on a remote desktop)
	add_child(desk)
	desk.setup(font, ui_scale)
	desk.remember = args.find("--trial") < 0
	map_win = GcsWindow.new("TACTICAL MAP", scene.title.to_upper())
	desk.add_window("map", "TACTICAL MAP", map_win)
	rts_map = RtsMap.new()
	map_win.body.add_child(rts_map)
	rts_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rts_map.setup(SCENE_DIR, font, ui_scale, scene.title)
	if not rts_map.ready_to_show:
		_stop("There is no map yet: tools/map_render.py makes it (the repository's README).")
		return
	map_win.changed.connect(func() -> void: rts_map.edge_scroll = map_win.maxed)   # (in a window its edge is the
	rts_map.edge_scroll = false                                                    # window's: only filling the desk)
	rts_map.target_set.connect(_set_target)
	cockpit = Cockpit.new()
	cockpit.remember = args.find("--trial") < 0     # (a trial leaves the window's remembered place alone)
	cockpit.adaptive = args.find("--trial") < 0     # (and its frames, flown by script, are not the game's pace)
	cockpit.day_flow = args.find("--trial") < 0     # (and its hours are set by it: the hour the real one in the game)
	desk.layer.add_child(cockpit)       # (among the desk's windows)
	cockpit.setup(scene, glider, font)
	if plane.start_alt > 0.0:           # (the game: the mother never into the fog; the trials fly as before)
		plane.floor_at = cockpit.fog_top_at
	cockpit.closed.connect(_set_cockpit.bind(false))
	rts_map.attach(scene, glider, cockpit.land_textures)   # (the land beyond the map: the cockpit view's pictures)
	cockpit.lay_map(rts_map.pieces_3d(), rts_map.info, RtsMap.BEYOND_TINT)   # (the map's painting on its ground)
	cockpit.set_radar(rts_map.radar, rts_map.info)   # (the Mother's camera: the ground as her radar has it)
	rts_map.caption = PackedStringArray(["THE MAP FROM BEFORE  ·  from the south, %d° down" % roundi(float(rts_map.info.pitch)),
			"the area as it was, rendered from the data gathered before the event"])
	_find_start()
	_build_hud()
	fleet_win = GcsWindow.new("FLEET", "1 + 2 + 2 + 2")
	desk.add_window("fleet", "FLEET", fleet_win)
	fleet = Fleet.new(self, font)
	fleet_win.body.add_child(fleet)
	fleet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alerts_win = GcsWindow.new("ALERTS", "")
	desk.add_window("alerts", "ALERTS", alerts_win)
	alerts = Alerts.new(self, font)
	alerts.raised.connect(func(level: int, who: String, text: String) -> void:
		if one_view:                    # (no alerts' window: the caution or warning said on the banner)
			_say("%s  ·  %s" % [who, text], level == alerts.WARNING_))
	alerts.win = alerts_win
	alerts_win.body.add_child(alerts)
	alerts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timeline_win = GcsWindow.new("TIMELINE", "NEXT 15 MIN")
	desk.add_window("timeline", "TIMELINE", timeline_win)
	timeline = Timeline.new(self, font)
	timeline_win.body.add_child(timeline)
	timeline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sar_win = GcsWindow.new("SAR", "MOTHER")
	desk.add_window("sar", "SAR", sar_win, true)
	sar_feed = SarFeed.new(self, font)
	sar_win.body.add_child(sar_feed)
	sar_feed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desk.add_other("camera", "CAMERA", cockpit, _set_cockpit,
			func() -> bool: return show_cockpit and cockpit.visible, cockpit.put)
	cockpit.place(desk.work_area(), ui_scale)   # (its area known before the layout puts it)
	if not desk.recall():               # (where the windows were left; at first, the standard layout)
		desk.lay_standard()
	move_child(banner, -1)              # (the messages over the windows)
	console = Console.new()
	add_child(console)
	console.setup(self)
	console.open_feed.connect(_open_feed)
	console.open_map.connect(_open_map_from_console)
	console.shut_down.connect(func() -> void: get_tree().quit())
	drone_bar = DroneBar.new(self, font)
	add_child(drone_bar)
	drone_bar.visible = false
	set_one_view(args.find("--trial") < 0)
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


func _time_said() -> String:          # ("07:06 by the sun, the sun 6° up"; at night, "23:00 by the sun, the moon
	var m := roundi(cockpit.day_hour * 60.0) % 1440   # 47° up"; N's shift from the real hour, when there is one)
	var up := rad_to_deg(asin(cockpit.to_sun.z))
	var said := "%02d:%02d by the sun, " % [m / 60, m % 60]
	if up < -6.0:
		said += "the moon %d° up" % roundi(rad_to_deg(asin(cockpit.to_moon.z)))
	else:
		said += "the sun %d° up" % roundi(up)
	if cockpit.day_flow:
		var shift := roundi(cockpit.hour_shift)
		said += " (the real hour)" if shift == 0 else " (the real hour %+d h; Ctrl+N: back to it)" % shift
	return said


func _process(delta: float) -> void:
	if cockpit.day_flow:
		cockpit.flow_time(delta)
	if _trial != null and _trial.has_method("tick") and _trial.tick(self, delta):
		return                          # (the trial flies it itself)
	if console.visible:
		return                          # (the flight waits while the console is shown)
	var dt := minf(delta, 0.1) * time_x
	cockpit.step_people(dt)             # (the people near the strip: they walk on, hear the one flown)
	var k := func(a: Key, b := KEY_NONE) -> int: return int(Input.is_key_pressed(a) or (b != KEY_NONE and Input.is_key_pressed(b)))
	## The keys (Adrian, 18 Dec 2026: "new controls, as in today's games"). The quadcopter: W S its power up, down; A D
	## sideways; Space up, Ctrl down (and the arrows up, down); the mouse turns it where you look (← → without it).
	## The Mother: + - her power; W S her nose down, up; A D (and the arrows) her bank; Space the airbrakes.
	var c_throttle: int
	var c_turn: int
	var c_nose: int
	var c_brake := false
	var c_side := 0
	if glider == robot:                 # (BOT-1: W S ahead, back; A D sideways; Shift: running; the mouse looks)
		c_turn = k.call(KEY_RIGHT) - k.call(KEY_LEFT)
		robot.walk = Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_W) - k.call(KEY_S))
		robot.running = Input.is_key_pressed(KEY_SHIFT)
		robot.jump = Input.is_key_pressed(KEY_SPACE)
	elif glider == wing:                # (WING-1, flown on all three axes: the mouse its stick; A D roll; ↑ ↓ pull, push;
		c_throttle = k.call(KEY_W) - k.call(KEY_S)   # ← → its rudder; W S its throttle; Space its airbrakes)
		c_brake = Input.is_key_pressed(KEY_SPACE)
		wing.keys = Vector3(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_DOWN) - k.call(KEY_UP),
				k.call(KEY_RIGHT) - k.call(KEY_LEFT))
		if glider.goto != null and wing.keys != Vector3.ZERO:
			take_by_hand()
	elif glider == quad:
		c_throttle = k.call(KEY_W) - k.call(KEY_S)
		c_turn = k.call(KEY_RIGHT) - k.call(KEY_LEFT)
		c_nose = k.call(KEY_CTRL, KEY_DOWN) - k.call(KEY_SPACE, KEY_UP)
		c_side = k.call(KEY_D) - k.call(KEY_A)
	else:
		c_throttle = 0 if map_screen else k.call(KEY_EQUAL, KEY_KP_ADD) - k.call(KEY_MINUS, KEY_KP_SUBTRACT)
		c_turn = k.call(KEY_D, KEY_RIGHT) - k.call(KEY_A, KEY_LEFT)
		c_nose = k.call(KEY_W, KEY_DOWN) - k.call(KEY_S, KEY_UP)
		c_brake = Input.is_key_pressed(KEY_SPACE)
	if glider.goto != null and (c_throttle != 0 or c_turn != 0 or c_nose != 0 or c_side != 0 or c_brake):
		take_by_hand()                  # (a flight key: the drone flown by itself taken by hand)
	var aim_keys := Vector2(c_turn, 0 if glider == quad or glider == robot else c_nose)   # (flown by the mouse, these move the aim too)
	if cockpit.aim_on and aim_keys != Vector2.ZERO:
		cockpit.aim_by(aim_keys * AIM_KEYS * minf(delta, 0.1) / Cockpit.AIM_PER_PX)
	quad.strafe = c_side if glider == quad else 0
	quad.rise = -c_nose if glider == quad else 0
	while dt > 0.0:
		var step := minf(dt, 0.02)
		if glider.goto != null:
			_auto_step(glider, step)
		elif cockpit.aim_on:
			glider.step_aim(step, c_throttle, cockpit.aim_yaw, cockpit.aim_pitch, c_brake)
		else:
			glider.step(step, c_throttle, c_turn, c_nose, c_brake)
		tend(step)
		dt -= step
	if glider == robot and robot.recoil > 0.0:   # (its shots kick its aim up)
		cockpit.aim_pitch = minf(cockpit.aim_pitch + robot.recoil, deg_to_rad(Cockpit.AIM_UP))
		robot.recoil = 0.0
	refresh(delta)


## What goes on besides what is flown, a step of dt: the glider circling while the quadcopter is out, the quadcopter
## lost (broken, or down with its battery empty), or charged aboard.
func tend(dt: float) -> void:
	if wing_out and glider != wing:     # (WING-1 left to itself: it circles where it is)
		wing.loiter(dt)
	if glider == wing:                  # (WING-1 flown: the Mother circles where it was dropped, too slow to follow
		_circle_step(dt, _wing_mid, ORBIT, _orbit_z)   # it; a quadcopter out hovers)
		if quad_out:
			quad.step(dt, -1, 0, 0, true)
		else:
			quad.fuel = minf(100.0, quad.fuel + CHARGE / 60.0 * dt)
		return
	if glider == robot:                 # (BOT-1 walked: the Mother circles over it; a quadcopter out hovers)
		_circle_step(dt, Vector2(robot.x, robot.y), ORBIT, _orbit_z)
		if quad_out:
			quad.step(dt, -1, 0, 0, true)
		else:
			quad.fuel = minf(100.0, quad.fuel + CHARGE / 60.0 * dt)
		return
	if not quad_out:
		quad.fuel = minf(100.0, quad.fuel + CHARGE / 60.0 * dt)
		return
	if glider == plane:                 # (the Mother flown: the quadcopter left to itself, hovering where it is, or
		if quad.goto != null:           # flying by itself where it was sent)
			_auto_step(quad, dt)
		else:
			quad.step(dt, -1, 0, 0, true)
	else:
		_orbit_step(dt)
	if recovering and _near_enough():   # (met: taken aboard by itself)
		_dock_quad()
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
		if glider.goto != null:         # (flying by itself: the mouse moved well, taken by hand)
			_hand_px += e.screen_relative.length()
			if _hand_px < HAND_PX:
				get_viewport().set_input_as_handled()
				return
			take_by_hand()
		if glider == wing and not cockpit.free_look:   # (WING-1: the mouse its stick, not an aim)
			wing.stick_by(e.screen_relative)
		else:
			cockpit.aim_by(e.screen_relative)
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				cockpit.free_look = e.pressed
			MOUSE_BUTTON_LEFT:          # (BOT-1 walked: its weapon fired, held)
				if glider == robot:
					robot.trigger = e.pressed
					get_viewport().set_input_as_handled()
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
	if on and not show_cockpit:
		_set_cockpit(true)
	cockpit.set_aim(on)
	mouse_box.set_pressed_no_signal(cockpit.aim_on)
	_hold_mouse(cockpit.aim_on)
	if cockpit.aim_on:
		_say("Flown by the mouse: it goes where you aim. Right button: look round; wheel: zoom; V: back to the map.", false)


## The map, the instruments and the cockpit view brought up to the glider as it is now.
func refresh(_delta := 0.016) -> void:
	_plan_in -= _delta
	if _plan_in <= 0.0:
		_plan_in = PLAN_EVERY
		show_plans()
	rts_map.show_air = show_air
	rts_map.note()
	_update_hud()
	cockpit.link = link()
	cockpit.refresh(show_air)
	sar_feed.follow()
	if Time.get_ticks_msec() >= _seen_next:  # (the camera's view on the map: 5 times a second, its rays cost)
		_seen_next = Time.get_ticks_msec() + 200
		show_seen()


## The camera's view, as its window shows it, laid on the map (none while the window is put away).
func show_seen() -> void:
	if not seen_on_map:
		rts_map.seen = {}
		return
	rts_map.seen = cockpit.ground_seen() if show_cockpit or one_view else {}
	rts_map.seen_name = (quad_name() if glider == quad else "MOTHER") + (" · LIDAR" if cockpit.lidar_on else "")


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


func _area() -> Rect2:                  # where the map shows: its window's inside
	return Rect2(rts_map.global_position, rts_map.size.max(Vector2(50.0, 50.0)))


func _on_resized() -> void:
	cockpit.place(_screen_area() if one_view else desk.work_area(), ui_scale)
	if one_view:                        # (the map's screen laid again for the new size)
		desk.lay_map_screen.call_deferred()


func _screen_area() -> Rect2:           # one view: the screen under the drones' bar
	var s := get_viewport_rect().size
	var top := drone_bar.HEIGHT if drone_bar != null else 0.0
	return Rect2(0.0, top, maxf(s.x, 100.0), maxf(s.y - top, 100.0))


func _unhandled_key_input(e: InputEvent) -> void:   # (the map takes its own first: F, M, Home, + -)
	if not (e is InputEventKey) or not e.pressed or e.echo or glider == null:
		return
	match e.keycode:
		KEY_T:
			_set_air(not show_air)
		KEY_C:
			_set_cockpit(not show_cockpit)
		KEY_M:                          # one view: the map's screen and back to the drone's (the map's own M when off)
			if one_view:
				_set_cockpit(map_screen)
		KEY_L:                          # the drone's other sight and back (Adrian, 15 Dec 2026: "with a key we just
			_switch_sight(e.shift_pressed)   # switch to the SAR and back"): the Mother's SAR, the quadcopter's LiDAR
		KEY_K:                          # the sky: photographed through the day or drawn (Adrian, 12 Dec)
			cockpit.set_photo(not cockpit.photo)
			_say("The sky: %s; %s." % ["photographed (Poly Haven)" if cockpit.photo else "drawn", _time_said()], false)
		KEY_N:                          # the time of day: an hour later (Shift: earlier), round the clock; Ctrl: the
			if e.ctrl_pressed:            # real one again
				cockpit.hour_shift = 0.0
			else:
				cockpit.hour_shift = fposmod(cockpit.hour_shift + (-1.0 if e.shift_pressed else 1.0) + 12.0, 24.0) - 12.0
			cockpit.set_hour(cockpit.live_hour() if cockpit.day_flow else cockpit.day_hour + (-1.0 if e.shift_pressed else 1.0))
			_say("The time: %s." % _time_said(), false)
		KEY_B:                          # the LiDAR's scan: a sweep out from the drone now (not sprinting)
			if cockpit.lidar_on and glider == wing:
				_say("WING-1: no scan at its speed (the LiDAR only shows the way).", false)
			elif cockpit.lidar_on and glider == quad and quad.sprint:
				_say("SPRINT: no scan at this speed (the LiDAR only shows the way). Z: SURVEY, and B scans.", false)
			elif cockpit.lidar_on:
				cockpit.scan()
		KEY_P:                          # the LiDAR's look: webs and a trembling, split frame, or clean (Adrian, 20 Dec)
			cockpit.set_plexus(not cockpit.plexus)
			_say("The LiDAR's look: %s." % ("webs, the frame split and trembling" if cockpit.plexus
					else "stick figures, the frame clean"), false)
		KEY_O:                          # BOT-1's LiDAR: the shapes' echo (dark, the edges ice blue) or as before
			cockpit.set_echo(not cockpit.echo)
			_say("BOT-1's LiDAR: %s." % ("the shapes' echo, their edges glowing" if cockpit.echo
					else "points and lines, as before"), false)
		KEY_G:
			_lock_on_target()
		KEY_V:
			_set_mouse_flight(not cockpit.aim_on)
		KEY_ESCAPE:
			_set_mouse_flight(false)
			console.show_hub()
			_view_cockpit()
		KEY_R:                          # (Shift+R: in the air; the game: the strip is under the fog, the mother never there)
			_reset(e.shift_pressed or plane.start_alt > 0.0)
		KEY_I:                          # the engine off, or on again (the quadcopter: its rotors; it dives)
			if glider == quad:
				quad.cut_rotors()
			elif glider.state != Glider.CRASHED:
				glider.engine_off = not glider.engine_off
				_say("The Mother's engine %s." % ("off: she glides. I: on again" if glider.engine_off
						else "on again (+ -: her power)"), false)
		KEY_PAGEUP, KEY_E:
			_lift_by(1)
		KEY_PAGEDOWN, KEY_Q:
			_lift_by(-1)
		KEY_X:
			glider.throttle = 0.0
		KEY_Z:                          # the quadcopter's mode: SURVEY or SPRINT
			if quad_out and quad.state != Glider.CRASHED:
				set_sprint(not quad.sprint)
			else:
				_say("Z: the quadcopter's mode, SURVEY or SPRINT, once it is out (Enter: launched).", false)
		KEY_J:                          # WING-1, the fast fixed-wing drone: dropped from the Mother, or back aboard
			if wing_out:
				recover_wing()
			else:
				launch_wing()
		KEY_ENTER, KEY_KP_ENTER:        # a quadcopter out, or back aboard (D till 18 Dec 2026: now its sideways)
			if glider == robot:         # (BOT-1 walked: winched back aboard)
				recover_robot()
			elif quad_out:
				_dock_quad()
			else:
				_launch_quad()


## BOT-1 set down on the ground under the Mother (lowered on its line: at once, for now) and walked; she circles over
## it, holding her height.
func deploy_robot() -> void:
	if plane.state == Glider.CRASHED or bot_out:
		return
	if glider == quad:
		_say("Fly the Mother to set BOT-1 down (her button in the bar).", false)
		return
	_mouse_before = cockpit.aim_on
	var where := "under the Mother"
	if target != null:                  # (a place picked on the map: set down there; the Mother goes over it)
		_set_robot_down(Vector2(target.x, target.y))
		where = "at the target"
		_set_target(null)
	else:
		robot.set_down(Vector2(plane.x, plane.y), plane.hdg)
	bot_out = true
	cockpit.robot = robot
	_orbit_z = plane.z
	_fly(robot)
	if not cockpit.aim_on:
		_set_mouse_flight(true)
	_say("BOT-1 set down " + where + ", %d m above the sea. W S A D: walk (Shift: run); Space: jump; the mouse: look; Enter: back aboard." % roundi(robot.z), false)


## Enter while it is walked: BOT-1 winched back aboard the Mother (at once, for now).
## BOT-1 set down at a place (a click on the map), facing on from where the Mother is (or as she faces, right under
## her).
func _set_robot_down(at: Vector2) -> void:
	var from := at - Vector2(plane.x, plane.y)
	robot.set_down(at, atan2(from.x, from.y) if from.length() > 20.0 else plane.hdg)
	if glider == robot:
		cockpit.aim_yaw = robot.hdg
		cockpit.aim_pitch = 0.0


func recover_robot() -> void:
	if not bot_out:
		return
	bot_out = false
	robot.trigger = false
	cockpit.robot = null
	_fly(plane)
	if cockpit.aim_on != _mouse_before:
		_set_mouse_flight(_mouse_before)
	_say("BOT-1 back aboard the Mother (%s walked)." % _far(robot.dist), false)


## J: WING-1 dropped from under the Mother (in the air, high enough over the ground) and flown, by the mouse; she
## circles where it was dropped, holding her height (too slow to follow it: 220 km/h to its 306).
func launch_wing() -> void:
	if plane.state != Glider.AIR or wing_out:
		_say("WING-1 is dropped from the Mother in the air.", false)
		return
	if glider == robot or glider == quad:
		_say("Fly the Mother to drop WING-1 (her button in the bar).", false)
		return
	if plane.agl() < 80.0:
		_say("Too low to drop WING-1: at least 80 m over the ground.", false)
		return
	_mouse_before = cockpit.aim_on
	wing.launch(plane)
	wing_out = true
	_wing_mid = Vector2(plane.x, plane.y)
	_orbit_z = plane.z
	_fly(wing)
	cockpit.aim_yaw = wing.hdg
	cockpit.aim_pitch = 0.0
	if not cockpit.aim_on:
		_set_mouse_flight(true)


## J again: WING-1 back aboard (at once, from wherever it is, for now) and the Mother flown again.
func recover_wing() -> void:
	if not wing_out:
		return
	wing_out = false
	if glider == wing:
		_fly(plane)
		if cockpit.aim_on != _mouse_before:
			_set_mouse_flight(_mouse_before)
	_say("WING-1 back aboard the Mother (%s flown, the fastest %d km/h)." % [_far(wing.dist), roundi(wing.fastest * Glider.KMH)], false)


## D: a quadcopter launched from the glider and flown; the glider circles over it, holding its height.
func _launch_quad() -> void:
	if plane.state == Glider.CRASHED:
		return
	if quads <= 0:
		_say("No quadcopter left aboard. R: back to the start (two again).", false)
		return
	_mouse_before = cockpit.aim_on      # (the quadcopter flown by the mouse; the glider, back, as it was)
	quad.goto = null
	quad.sprint = false
	quad.launch(plane)
	quad_out = true
	_orbit_z = plane.z
	_fly(quad)
	if not cockpit.aim_on:              # (after: the mouse flies the quadcopter, the glider circles over it)
		_set_mouse_flight(true)


## D again: the quadcopter taken back aboard, when it is near enough (DOCK); its battery charged there.
func _near_enough() -> bool:            # within DOCK of the glider, to be taken aboard
	var across := Vector2(quad.x - plane.x, quad.y - plane.y).length()
	var under := 0.0 if plane.state == Glider.GROUND else plane.z - quad.z
	return across <= DOCK.x and absf(under) <= DOCK.y


## D again (or RECOVER): near enough, it is taken aboard; farther, in the air, the Mother comes down to meet it (a
## recovery: taken aboard by itself once they meet); D during one: called off, she climbs back.
func _dock_quad() -> void:
	var across := Vector2(quad.x - plane.x, quad.y - plane.y).length()
	var under := plane.z - quad.z
	if plane.state == Glider.GROUND:
		under = 0.0
	if not _near_enough() and plane.state == Glider.AIR:
		if recovering:
			cancel_recovery()
		else:
			recovering = true
			_say("RECOVERY: the Mother coming down to meet %s, to %d m (it is %d m under her); climb towards her. Taken aboard by itself once they meet. Enter: called off." % [
					quad_name(), roundi(recovery_z()), roundi(under)], false)
		return
	if not _near_enough():
		_say("Too far from the glider to be taken back: it is %s away, %d m %s. Come within %d m, %d m under it." % [
				_far(across), roundi(absf(under)), "up" if under > 0.0 else "down", roundi(DOCK.x), roundi(DOCK.y)], false)
		return
	quad_out = false
	recovering = false
	quad.goto = null
	_fly(plane)
	if cockpit.aim_on != _mouse_before:
		_set_mouse_flight(_mouse_before)
	_say("The quadcopter back aboard (its battery %d%%, charging). Enter: out again." % roundi(quad.fuel), false)


func cancel_recovery() -> void:         # the recovery called off: she climbs back to where she circled
	recovering = false
	_say("Recovery called off: the Mother climbing back to %d m." % roundi(_orbit_z), false)


func _lose_quad(why: String) -> void:   # crashed, or down with its battery empty: it stays where it is
	quads -= 1
	recovering = false
	quads_lost.append(why)
	quad.fuel = 100.0                   # (the next one aboard: charged)
	quad.goto = null
	quad_out = false
	_fly(plane)
	if cockpit.aim_on != _mouse_before:
		_set_mouse_flight(_mouse_before)
	_say("The quadcopter is lost: %s. %d left aboard." % [why, quads], true)


## The battery (%) the quadcopter needs to be taken aboard from where it is, a tenth kept, in a recovery: the
## Mother coming down (RECOVER_SINK, to her floor at most) as it climbs (Q_UP) and flies to her (full ahead), the
## longer of the two, at full ahead's draining.
func quad_bingo() -> float:
	var across := maxf(0.0, Vector2(quad.x - plane.x, quad.y - plane.y).length() - DOCK.x * 0.5)
	var minutes := maxf(across / Quad.Q_V_AHEAD, meet_s()) / 60.0
	return 10.0 + minutes * 100.0 / Quad.Q_MINUTES * 1.33


func meet_s() -> float:                 # s: the quadcopter climbing and the Mother coming down, till they meet
	var gap := plane.z - DOCK.y * 0.5 - quad.z
	if gap <= 0.0:
		return 0.0
	var t := gap / (Quad.Q_UP + RECOVER_SINK)
	var low := maxf(plane.floor_z(), scene.surface_at(plane.x, plane.y) + RECOVER_CLEAR)
	if plane.z - RECOVER_SINK * t < low:    # (she stops at her floor: it climbs the rest)
		t = maxf((low - DOCK.y * 0.5 - quad.z) / Quad.Q_UP, (plane.z - low) / RECOVER_SINK)
	return t


func quad_name() -> String:             # the quadcopter in use, as the fleet's cards name it
	return "QUAD-%d" % mini(quads_lost.size() + 1, QUADS)


## A drone's button (drone_bar.gd): that drone flown, its camera on the screen. The quadcopter left to itself
## hovers where it is; the Mother left to herself circles over it (as ever).
func fly_drone(key: String) -> void:
	var c: Glider = plane if key == "mother" else (quad if quad_out and key == "quad%d" % (quads_lost.size() + 1) else
			(robot if bot_out and key == "bot1" else (wing if wing_out and key == "wing-1" else null)))
	if c == null or c == glider or c.state == Glider.CRASHED:
		return
	if c == plane and recovering:
		cancel_recovery()
	if c != plane:                      # (she circles over it at the height she is at)
		_orbit_z = plane.z
	if c == wing:
		_wing_mid = Vector2(plane.x, plane.y)
	_fly(c)
	var name_ := "MOTHER" if c == plane else ("BOT-1" if c == robot else ("WING-1" if c == wing else quad_name()))
	_say("%s flown.%s" % [name_, (" %s hovers where it is." % quad_name() if quad_out else "")
			if c == plane else " The Mother circles over it."], false)
	if one_view and map_screen:
		_set_cockpit(true)


func _fly(c: Glider) -> void:           # what is flown now: the cockpit view, the map, the panel follow it
	if c != plane:                      # (the Mother circles over it now, not where she was sent)
		plane.goto = null
	glider = c
	cockpit.glider = c
	cockpit.other = plane if c != plane else null
	rts_map.glider = c
	rts_map.other = plane if c != plane else null
	rts_map.aside = quad if c == plane and quad_out else null
	rts_map.clear_trail()
	rts_map.set_follow(true, true)
	_name_rows()
	_fill_help()
	cockpit.quad_name = "BOT-1" if c == robot else ("WING-1" if c == wing else quad_name())
	cockpit._frame.queue_redraw()        # (its title: the drone flown)
	flight_win.source = "BOT-1" if c == robot else ("WING-1" if c == wing else (quad_name() if c == quad else "MOTHER"))
	flight_win.queue_redraw()
	if c == plane and cockpit.lidar_on:  # (the LiDAR is the quadcopter's: the Mother has her camera and her SAR)
		_set_lidar(false)


## The glider on its own while the quadcopter flies: round it, ORBIT wide, to the right, at the height it had; the
## throttle as the height asks.
func _orbit_step(dt: float) -> void:
	if recovering:                      # (down to meet it: to just over it, no lower than her floor; the airbrakes out
		var to := recovery_z()          # while she is well above it)
		_circle_step(dt, Vector2(quad.x, quad.y), ORBIT, to, plane.z > to + 60.0)
	else:
		_circle_step(dt, Vector2(quad.x, quad.y), ORBIT, _orbit_z)


## The height the Mother comes down to, to meet the quadcopter: half of DOCK's height over it, no lower than her
## floor over the fog, nor than RECOVER_CLEAR over the ground under her or under it.
func recovery_z() -> float:
	var ground := maxf(scene.surface_at(plane.x, plane.y), scene.surface_at(quad.x, quad.y))
	return maxf(maxf(quad.z + DOCK.y * 0.5, plane.floor_z()), ground + RECOVER_CLEAR)


## The glider flown by itself round a place (its middle), so wide, to the right (from farther off, in to it), at a
## height (held, or the throttle as it asks). g: another to fly so (a ghost of her, _plan_way), else the Mother.
func _circle_step(dt: float, middle: Vector2, radius: float, height: float, brakes := false, g: Glider = null) -> void:
	if g == null:
		g = plane
	if g.state != Glider.AIR:
		return
	var out := Vector2(g.x - middle.x, g.y - middle.y)
	var d := maxf(out.length(), 1.0)
	out /= d
	var k := clampf((d - radius) / radius, -1.0, 1.0)  # (far off, 2 radii or more: straight to it; near, round it;
	var way := Vector2(out.y, -out.x) * (1.0 - absf(k)) - out * k   # inside, out to it. Adrian, 18 Dec 2026: sent
	# 5.8 km off she flew a long spiral north first, the old way's 45 degrees aside all the way in)
	var c_throttle := 1 if g.z < height - 3.0 else (-1 if g.z > height + 3.0 else 0)
	if g.z <= height + 3.0 and g.v < 26.0:     # (held level, at her floor too: the engine keeps her speed)
		c_throttle = 1
	var steep := 0.25 if brakes else 0.1   # (rad: the path aimed down at most; steeper with the airbrakes out)
	g.step_aim(dt, c_throttle, atan2(way.x, way.y), clampf((height - g.z) * 0.01, -steep, 0.1), brakes)


## The game's start: south of the ridge's top (the highest ground the finest blocks show), as far as the map's camera
## was from it at START_ALT (on the line it looks along, north, its pitch down), flying north towards it.
func _find_start() -> void:
	var p := Vector3(0.0, 0.0, -INF)    # (every 100 m; not the blocks' middle: they need not make a rectangle)
	for j in range(0, scene.g_ny, 5):
		for i in range(0, scene.g_nx, 5):
			var x := scene.g_x0 + i * scene.g_cell
			var y := scene.g_y1 - j * scene.g_cell
			var z := scene.ground_at(x, y)
			if z > p.z and rts_map.in_detail(rts_map.map_px(x, y, z)):
				p = Vector3(x, y, z)
	if p.z == -INF:
		return
	ridge_top = p
	var back: float = (START_ALT - p.z) / tan(deg_to_rad(float(rts_map.info.pitch)))
	_start = Vector4(p.x, p.y - back, AIR_START.z, 0.0)


func _set_air(on: bool) -> void:
	show_air = on and scene.has_air
	air_box.set_pressed_no_signal(show_air)


func _set_cockpit(on: bool) -> void:
	if not on and cockpit.aim_on:
		_set_mouse_flight(false)
	if one_view:                        # (one view: the camera, or the map instead)
		map_screen = not (on and cockpit.ready_to_show)
		show_cockpit = not map_screen
	else:
		show_cockpit = on and cockpit.ready_to_show
	_view_cockpit()
	cockpit_box.set_pressed_no_signal(show_cockpit)


## One view on the screen at a time, or (off: the trials) the desk with the camera's window as before.
func set_one_view(on: bool) -> void:
	one_view = on and cockpit.ready_to_show
	rts_map.m_whole = not one_view      # (one view: M is the map's screen, Home its whole land)
	cockpit.fixed = one_view
	if one_view:
		if cockpit.get_parent() == desk.layer:   # (out of the desk: the desk is hidden while it fills the screen)
			desk.layer.remove_child(cockpit)
			desk.entries = desk.entries.filter(func(e: Dictionary) -> bool: return e.key != "camera")
			add_child(cockpit)
			move_child(cockpit, desk.get_index() + 1)
		cockpit.place(_screen_area(), ui_scale)
		cockpit.set_full(true)
		map_screen = false
		show_cockpit = true
		desk.offset_top = drone_bar.HEIGHT  # (under the drones' bar)
		move_child(drone_bar, cockpit.get_index() + 1)
		desk.bare = true                # (the map's screen: no bars; the map alone, its SAR's strip)
		desk.remember = false           # (the old desk's layout kept as it was)
		map_win.fixed = true
		desk.lay_map_screen()
		rts_map.inset_right = 0.0
		if rts_map.ai != null:          # (the SAR's strip shown or not from the layers' panel)
			rts_map.ai.strip_set = func(on: bool) -> void: desk.set_shown("sar", on)
			rts_map.ai.strip_shown = func() -> bool: return sar_win.visible
			rts_map.ai._refresh_panel()
	_view_cockpit()
	_fill_help()


## The drone's other sight (L): the Mother's camera to her radar's picture (SAR) and back; the quadcopter's to its
## LiDAR and back (Shift+L in it: calm or vivid). In the camera's own view: one picture drawn.
func _switch_sight(style := false) -> void:
	if glider == quad or glider == robot or glider == wing:
		if cockpit.lidar_on and style:
			_set_lidar(true, not cockpit.lidar.calm)
		else:
			_set_lidar(not cockpit.lidar_on, cockpit.lidar.calm if cockpit.lidar.loaded else true)
	elif cockpit.radar == null:
		_say("No radar picture: the studio's Game map renders the radar's tiles.", false)
	else:                               # (Adrian, 13 Dec 2026: "under her with the 360 camera you can see strictly
		cockpit.radar_wanted = not cockpit.radar_wanted   # what you have scanned")
		_say("The Mother's camera: %s." % ("her radar's picture (SAR): what she has scanned, black elsewhere"
				if cockpit.radar_wanted else "in real light"), false)
	if not show_cockpit:
		_set_cockpit(true)


func _set_lidar(on: bool, calm := true) -> void:
	if on and not (cockpit.ready_to_show and cockpit.lidar.ready_to_show):
		_say("There is no LiDAR data for this scene yet: tools/export_lidar.py makes it (the README).", false)
	elif cockpit.set_lidar(on, calm) and on and not show_cockpit:
		_set_cockpit(true)              # (asked for: shown)
	lidar_box.set_pressed_no_signal(cockpit.lidar_on)


func _open_map_from_console() -> void:  # the flight, the whole map shown
	if one_view:
		_set_cockpit(false)
	_open_feed()
	rts_map.show_whole()


func _open_feed() -> void:
	console.visible = false
	_view_cockpit()


func _view_cockpit() -> void:           # the map and the cockpit view drawn while the flight is on the screen (not
	var on := not console.visible       # under the console); one view: the one or the other
	rts_map.visible = on and (map_screen or not one_view)
	desk.visible = on and (map_screen or not one_view)
	cockpit.show_view(show_cockpit and on)
	if drone_bar != null:
		drone_bar.visible = one_view and on


func _set_target(where: Variant) -> void:   # picked on the map (null: none): the drone flown sent there by itself
	if glider == robot and where != null:   # (BOT-1 walked: set down there at once; Adrian, 18 Dec 2026: "spawn it
		_set_robot_down(Vector2(where.x, where.y))   # at different points of the map")
		target = null
		rts_map.target = null
		cockpit.set_target(null)
		_say("BOT-1 set down at the place picked, %d m above the sea (the Mother on her way over it)." % roundi(robot.z + 1.0), false)
		return
	target = where
	rts_map.target = where
	cockpit.set_target(where)
	if where != null:
		var d := Vector2(where.x - glider.x, where.y - glider.y)
		send(glider, where)
		_say("Target: %s at %03d°. %s flies there by itself%s. a flight key or the mouse: by hand." % [
				_far(d.length()), roundi(fposmod(rad_to_deg(atan2(d.x, d.y)), 360.0)) % 360,
				quad_name() if glider == quad else "MOTHER",
				" and hovers over it, %d m over the ground (lower: by hand)" % roundi(Quad.AUTO_GROUND) if glider == quad
				else " and circles over it at %d m" % roundi(plane.z)], false)
	else:
		var was: bool = glider.goto != null
		glider.goto = null
		_say("No target." + (" Flown by hand." if was else ""), false)


## Flown by itself (Adrian, 18 Dec 2026: "the option of a click and the drone moves, but also the manual option"):
## the drone sent to a place on the ground (the scene's x, y, z), there by itself (the quadcopter: prudent, well
## clear of the ground and the trees, hovering over it; the Mother: circling over it at the height she is at).
## The quadcopter's two modes (Adrian, 18 Dec 2026: "an exploration mode where it moves slowly and uses less battery
## and a sport mode where everything goes on speed... or the battery used the same but at speed it cannot scan";
## Claude's proposal, "Fa modurile quad"): SURVEY, 65 km/h at most, its LiDAR scanning; SPRINT, 144 km/h, no scan (B:
## the scanner cannot keep up), its LiDAR's view still on to see the way (Adrian, the same day: "leave the LiDAR on in
## sprint... I cannot see where I go in the fog"), the battery drawn as at SURVEY's full ahead.
## Z switches them; sent somewhere by a click it sprints there by itself, and is put to SURVEY once there.
func set_sprint(on: bool, quiet := false) -> void:
	quad.sprint = on
	if not quiet:
		_say("%s: %s." % [quad_name(), "SPRINT, 144 km/h at most, no scan (the LiDAR only shows the way); Z: SURVEY"
				if on else "SURVEY, 65 km/h at most, the LiDAR scanning (B); Z: SPRINT"], false)


func send(c: Glider, where: Vector3) -> void:
	if c == null or c.state == Glider.CRASHED:
		return
	if c == wing:                       # (WING-1 by hand only, for now)
		_say("WING-1 is flown by hand, for now (its own autopilot: later).", false)
		return
	c.goto = where
	_auto_said = false
	_hand_px = 0.0
	if c == quad:
		quad.auto_begin()
		set_sprint(true, true)          # (it sprints there; SURVEY once there)
	else:
		_auto_z = plane.z
	_plan_in = 0.0                      # (its way shown at once)


## The ways the drones sent somewhere will fly there (Adrian, 18 Dec 2026: "when I click where the Mother should go, I
## want to see the way she will follow to get there, the same for the quadcopter"), on the map: each worked out by
## flying a ghost of it ahead, as its autopilot flies it (_plan_way), from where it is now.
func show_plans() -> void:
	var ways := []
	for c: Glider in [plane, quad]:
		if c.goto != null and (c == plane or quad_out) and c.state != Glider.CRASHED:
			ways.append(_plan_way(c))
	rts_map.plans = ways
	rts_map.top.queue_redraw()


## A drone's way to where it was sent: a ghost of it (its state copied) flown by its autopilot, a point a second,
## till it is there (the quadcopter: hovering over the place; the Mother: come to her circle round it, the circle
## added) or PLAN_MOST s. {pts: the scene's x, y, z; ring: the Mother's circle (its middle, radius, height) or null;
## quad: true for the quadcopter}
func _plan_way(c: Glider) -> Dictionary:
	var g: Glider = Quad.new(scene) if c == quad else Glider.new(scene)
	for p: Dictionary in c.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			g.set(p.name, c.get(p.name))
	var pts := PackedVector3Array([Vector3(g.x, g.y, g.z)])
	var dt := 0.05
	var t := 0.0
	var next := 1.0
	var there := false
	while t < PLAN_MOST and not there:
		if c == quad:
			there = g.step_auto(dt)
		else:
			_circle_step(dt, Vector2(g.goto.x, g.goto.y), ORBIT, _auto_z, false, g)
			there = Vector2(g.x - g.goto.x, g.y - g.goto.y).length() < ORBIT * 1.3   # (as _auto_step says it)
		t += dt
		if t >= next or there:
			next += 1.0
			pts.append(Vector3(g.x, g.y, g.z))
		if g.state != Glider.AIR and t > 2.0:
			break
	return {pts = pts, quad = c == quad,
			ring = null if c == quad else Vector4(c.goto.x, c.goto.y, ORBIT, _auto_z)}


## A flight key, or the mouse moved well: the drone flown by itself taken by hand, where it is.
func take_by_hand() -> void:
	if glider.goto == null:
		return
	glider.goto = null
	_plan_in = 0.0
	if cockpit.aim_on:                  # (the aim where it goes now: no jolt)
		cockpit.aim_yaw = glider.hdg
		cockpit.aim_pitch = glider.path
	_say("%s flown by hand." % (quad_name() if glider == quad else "MOTHER"), false)


## A step of a drone flown by itself: the quadcopter's autopilot; the Mother circling over the place (from farther
## off, in to it). The cockpit's aim kept where it goes (taken by hand: no jolt). Its coming there said once.
func _auto_step(c: Glider, dt: float) -> void:
	var there := false
	if c == quad:
		there = quad.step_auto(dt)
	else:
		_circle_step(dt, Vector2(c.goto.x, c.goto.y), ORBIT, _auto_z)
		there = Vector2(c.x - c.goto.x, c.y - c.goto.y).length() < ORBIT * 1.3
	if c == glider and cockpit.aim_on and not cockpit.locked:
		cockpit.aim_yaw = c.hdg
		cockpit.aim_pitch = c.path
	if there and not _auto_said:
		_auto_said = true
		if c == quad:
			set_sprint(false, true)
		_say("%s over the target%s." % [quad_name() if c == quad else "MOTHER",
				", hovering %d m over the ground, in SURVEY (B: a LiDAR scan); lower, closer: by hand (W S A D, Space, Ctrl)"
				% roundi(quad.agl()) if c == quad
				else ", circling at %d m" % roundi(c.z)], false)


func _lock_on_target() -> void:         # the cockpit view's eye kept on the target, or free again
	if target == null:
		_say("No target: click a place on the map.", false)
		return
	if not show_cockpit:
		_set_cockpit(true)
	cockpit.set_locked(not cockpit.locked)
	if cockpit.aim_on and cockpit.locked:
		_say("Flying to the target: the aim turned to it, the height yours (up and down with the mouse). Move the mouse sideways: free.", false)


## PgUp, PgDn (E, Q), for debugging (Adrian, 10 Dec: "PgUp and PgDn only for debug, to set it at the height I
## want; in future the drone will behave like an ordinary airplane"): the glider taken 500 m higher or lower (the
## quadcopter flown or not), level, in seconds (a hand from outside the flight); there it flies free again.
func _lift_by(k: int) -> void:
	if plane.state != Glider.AIR:
		_say("Only in the air (A: in the air).", false)
		return
	var base: float = plane.lift_to if plane.lifting() else snappedf(plane.z, Glider.LIFT_STEP)
	plane.lift(base + k * Glider.LIFT_STEP)
	_orbit_z = plane.lift_to
	_say("Debug: the glider taken to %d m, then flown free. PgUp PgDn (E Q): 500 m higher, lower." % roundi(plane.lift_to), false)


func _far(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)


## The glider back to the strip (or in the air: in the game, at the start, START_ALT up), its quadcopters aboard,
## charged.
func _reset(in_air: bool) -> void:
	quad_out = false
	wing_out = false
	bot_out = false
	cockpit.robot = null
	plane.goto = null
	plane.engine_off = false
	quad.goto = null
	quad.sprint = false
	recovering = false
	quads = QUADS
	rts_map.aside = null
	quads_lost.clear()
	quad.fuel = 100.0
	if alerts != null:
		alerts.clear_all()
	if glider != plane:
		_fly(plane)
		if cockpit.aim_on != _mouse_before:
			_set_mouse_flight(_mouse_before)
	plane.air_start = _start if plane.start_alt > 0.0 and _start != Vector4.ZERO else AIR_START
	plane.reset(in_air)
	rts_map.clear_trail()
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
	flight_win = GcsWindow.new("FLIGHT", "MOTHER")
	desk.add_window("flight", "FLIGHT", flight_win)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _flat(Color("17191d"), 0, 12.0))
	flight_win.body.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	for item: Array in [["Strip", false, "Back to the strip, the tank full (R)"], ["Air", true, "In the air, high, south of the ridge (A)"]]:
		if item[0] == "Strip" and scene.strip.is_empty():
			continue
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
	var own := [["W S", "power up, down: ahead (to 65 km/h; SPRINT, Z: 144); X: none, it stops"], ["A D", "sideways, left, right"],
			["Space Ctrl", "up, down (also ↑ ↓); neither: it holds its height; falling: Space, its rotors on now"],
			["Mouse", "it turns where you look (← → without the mouse)"],
			["I", "its rotors off: it dives (on again by themselves %d m over the ground); I again: on now" % roundi(Quad.Q_HOVER_AT)],
			["Enter", "back aboard (within %d m of the glider, %d m under it); farther: the Mother comes down to meet it (Enter again: called off)" % [roundi(DOCK.x), roundi(DOCK.y)]]] if m else [
			["+ -", "her power; X: none"], ["W S", "nose down: faster; up: slower (also ↓ ↑)"],
			["A D", "bank (also ← →; it stays banked and circles); the other levels it"],
			["Space", "airbrakes; on the ground, the brake"], ["I", "the engine off (she glides); again: on"],
			["Enter", "a quadcopter dropped, to look close: it falls, then hovers (the glider circles over it)"]]
	if glider == wing:
		own = [["Mouse", "WING-1's stick, as an aerobatic plane's: right, left: it rolls; back, forward: it pulls, pushes (9 g, -6 g); let go: back to the middle, it flies straight where it points"],
				["A D", "roll left, right (round once in 1.5 s)"], ["↑ ↓", "push, pull (↓ held: a loop)"], ["← →", "its rudder"],
				["W S", "its throttle up, down (full: 306 km/h level)"], ["Space", "its airbrakes"], ["I", "its engine off: it glides"],
				["J", "WING-1 back aboard the Mother"]]
	elif not m:
		own.append(["J", "WING-1 dropped, the fast fixed-wing drone (306 km/h); the Mother circles where it was dropped"])
	if glider == robot:
		own = [["W S", "BOT-1 walks ahead, back"], ["A D", "sideways, left, right"], ["Shift", "held: it runs (15 km/h)"],
				["Mouse", "it looks and turns where you look (← → without the mouse); left button: it fires (held: 8 a second)"],
				["O", "its LiDAR as the shapes' echo (dark, the edges ice blue: the probe) or as before"],
				["Enter", "BOT-1 back aboard the Mother"]]
	var flown := ("fly with the mouse: it turns where you look; Space, Ctrl: up, down" if m else
			"fly with the mouse (as War Thunder): she goes where you aim") + "; right button: look round; wheel: zoom; G: to the target; V again: the map"
	for item: Array in [["V", flown]] + own + [["R  Shift+R", "back to the start: in the air (%d m, south of the ridge); never into the fog" % roundi(START_ALT)],
			["PgUp PgDn", "debug: the glider taken 500 m higher, lower (also E, Q), then flown free"],
			["Mouse", "wheel: zoom; drag: move (the view stops following)"], ["F", "follow it"],
			["M", "the map, filling the screen (the camera not drawn); again: the drone's camera. Home: the whole land"
				if one_view else "the whole map; again: back to it"], ["H", "the radar: hidden, shown"],
			["Click", "the target: the drone flown goes there by itself (the quadcopter prudent, well clear of the ground and the trees; lower, closer: by hand); a flight key or the mouse: by hand; right click: none"]] + ([["Drones", "a drone's button along the top: flown, its camera on the screen; the one aboard: LAUNCH"]] if one_view else []) + [
			["G", "the cockpit view kept on the target; drag the view: free"], ["Esc", "the station's console"],
			["L", "the other sight and back: the Mother's SAR (what she scanned), the quadcopter's LiDAR (Shift+L: calm, vivid)"],
			["B", "in the LiDAR: a scan, a sweep out from the drone"],
			["Z", "the quadcopter's mode: SURVEY (65 km/h, the LiDAR scanning) or SPRINT (144 km/h, no scan: the LiDAR only shows the way); sent by a click it sprints, SURVEY once there"],
			["N", "the time of day: an hour later (Shift+N: earlier; Ctrl+N: the real hour again); it is the real one, the computer's clock"],
			["K", "the sky: photographed through the day (Poly Haven's) or drawn"],
			["View", "drag it: look round; double click it: ahead; the wheel over it: zoom (x8 at most)"],
			["Window", "the camera fills the screen; its line (top right): the map" if one_view else
				"the cockpit view: drag its title; pull its edges; double click its title: large"]]:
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
	if g == plane and plane.lifting():  # (where the debug hand is taking it)
		alt += " → %d" % roundi(plane.lift_to)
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
		text = "rotors starting" if quad.spinning > 0.0 else "diving"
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
		banner.position = Vector2(a.position.x + (a.size.x - banner.size.x) / 2.0, a.position.y + 12.0)
		if cockpit.visible and cockpit.full:                 # filling the picture: under its heading's tape
			banner.position.y = cockpit.position.y + Cockpit.TITLE + 46.0
		elif cockpit.visible and cockpit.get_rect().intersects(banner.get_rect()):   # not over the cockpit view's top
			banner.position.y = a.end.y - banner.size.y - 12.0
