extends RefCounted
## A trial of the station's console, handled by keys and a mouse that are not there: the start's lines (a key skips
## them), the greeting by the clock, the login (by itself: no code to type; a key skips it), the console's modules,
## the probe's feed (the flight) and back with Esc, the map from the console and back to it. It prints the lines,
## then quits (exit code 1 when something is off). With --out <folder>: pictures of the start, the login and the
## console.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

const Console := preload("res://scripts/console.gd")

var bad := 0
var game: Node
var c: Control
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
var until: Callable                     # a step waits (up to 300 frames) till this is true


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key, text := "") -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = text.unicode_at(0) if text != "" else 0
		e.pressed = pressed
		game.get_viewport().push_input(e)


func click(b: Control) -> void:           # a click in the middle of a control
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = b.get_global_rect().get_center() * game.ui_scale
		e.global_position = e.position
		game.get_viewport().push_input(e)


func shot(name: String) -> void:         # (a picture, two frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
		wait = 2


func start(a_game: Node) -> void:
	a_game._set_craft(false)          # (the glider, the drone to be: the mother probe has mother.gd)
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	c = game.console
	steps = [started, booted, signing_in, granted, hub, feed, back, map_from_console, map_closed, skipped]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	if until.is_valid():
		if not until.call() and frames < 4000:
			return false
		until = Callable()
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return false


func started() -> void:
	print("the station's console (the window %s)" % str(c.size))
	game.console.start()
	game._view_cockpit()
	says("it starts with the station's start", c.visible and c.page == Console.Page.BOOT)
	says("the cockpit view not drawn under it", not game.cockpit.visible)
	until = func() -> bool: return c._boot_shown >= 6
	steps.push_front(func() -> void: shot("console_1_start"))


func booted() -> void:
	var hour: int = Time.get_datetime_dict_from_system().hour
	var want: String = c._part_of_day(hour) + ", Operator 14."
	says("the greeting by the clock (%02d h): \"%s\"" % [hour, want], c.greeting == want, c.greeting)
	key(KEY_SPACE)
	says("a key skips the start: the login", c.page == Console.Page.LOGIN and c._hello.text == want)
	says("no field for a code", c._login.find_children("*", "LineEdit", true, false).is_empty())
	wait = 20


func signing_in() -> void:
	says("it signs in by itself", c.page == Console.Page.LOGIN and c._note.text.begins_with("Signing in"), c._note.text)
	shot("console_2_login")
	until = func() -> bool: return c._granted >= 0.0


func granted() -> void:
	says("then: access granted", c._note.text == "Access granted.", c._note.text)
	until = func() -> bool: return c.page == Console.Page.HUB


func hub() -> void:
	says("then the console", c.page == Console.Page.HUB and c.visible)
	var m: Dictionary = c._modules
	says("the probe's feed and the map online", not m.feed.disabled and not m.map.disabled)
	says("the view from orbit and the archive not yet", m.orbit.disabled and m.archive.disabled)
	says("the probe's state shown (on the ground, at the strip)", c._state["State"].text == "On the ground, at the strip",
			c._state["State"].text)
	says("the log holds the shift's messages", c._log_box.get_child_count() == 3)
	game._reset(true)                   # (flying: the flight must wait while the console is shown)
	var x: float = game.glider.x
	steps.push_front(func() -> void:
		says("the flight waits while the console is shown", game.glider.x == x))
	wait = 5
	shot("console_3_hub")


func feed() -> void:
	click(c._modules.feed)
	says("the probe's feed: the console gone, the flight on", not c.visible)
	says("the cockpit view drawn again", game.cockpit.visible == game.show_cockpit)
	var x: float = game.glider.x
	steps.push_front(func() -> void:
		says("the glider flies again", game.glider.x != x))
	wait = 5


func back() -> void:
	key(KEY_ESCAPE)
	says("Esc in the flight: back to the console (no new start)", c.visible and c.page == Console.Page.HUB)
	says("the cockpit view not drawn under it", not game.cockpit.visible)


func map_from_console() -> void:
	key(KEY_M)
	says("M on the console: the flight, the whole map shown", game.rts_map.visible and not c.visible
			and is_equal_approx(game.rts_map.view_s, game.rts_map.fit))


func map_closed() -> void:
	key(KEY_ESCAPE)
	says("Esc: back to the console, the map not drawn under it", not game.rts_map.visible and c.visible
			and c.page == Console.Page.HUB)
	key(KEY_ENTER)
	says("Enter on the console: the probe's feed", not c.visible)
	key(KEY_ESCAPE)


func skipped() -> void:
	says("no LOG OUT (the login is by itself), SHUT DOWN there", not c._modules.has("log_out") and c._modules.has("shut_down"))
	c.show_login()
	key(KEY_SPACE)
	says("a key skips the login: the console at once", c.page == Console.Page.HUB, str(c.page))
	key(KEY_ESCAPE)
