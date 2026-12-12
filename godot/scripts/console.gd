extends Control
## The station's console: what the game starts with, and the hub it comes back to. The station starts up (its lines
## come one by one; a key or a click skips them), greets the operator by the player's own clock ("Good evening,
## Operator 14.") and signs the operator in by itself (no code to type). Then the console: the
## modules on the left (the probe's feed and the map are online; the view from orbit and the archive are not yet),
## the probe's state and the station's log on the right. Enter (or its button) opens the probe's feed, the flight;
## M opens the map. In the flight, Esc comes back here (main.gd). While it is shown the flight waits.

signal open_feed
signal open_map
signal shut_down

enum Page {BOOT, LOGIN, HUB}

const Glider := preload("res://scripts/glider.gd")

const OPERATOR := "3742"
const PROBE := "45"
const STATION := "ODYSSEY STATION"
const BG := Color("05080b")
const PANEL := Color("0a1117")
const LINE := Color("1d2f3a")
const INK := Color("d8e6ec")
const DIM := Color("7f97a3")
const ACCENT := Color("6fd3ff")
const OK := Color("7fe0a8")
const WARN := Color("ffcf5a")
const OFF := Color("56666f")
const BOOT_STEP := 0.2              # s between the start's lines
const BOOT_HOLD := 1.4              # s the greeting stays before the login
const SIGN_IN := 1.0                # s the login takes, by itself
const GRANTED_HOLD := 0.7           # s "access granted" stays before the console

var page := Page.BOOT
var game: Node                      # main.gd: the glider, the scene, the map
var mono: Font
var greeting := ""
var _boot: RichTextLabel
var _boot_lines: Array[String] = []
var _boot_t := 0.0
var _boot_shown := 0
var _login: Control
var _hello: Label
var _note: Label
var _hub: Control
var _clock: Label
var _state := {}                    # the probe's state: its value labels, by name
var _modules := {}                  # the modules' buttons, by name
var _log_box: VBoxContainer
var _signing := 0.0                 # s since the login began
var _granted := -1.0                # s since the access was granted (-1: not yet)
var _tick := 0.0


func setup(a_game: Node) -> void:
	game = a_game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "JetBrains Mono", "DejaVu Sans Mono", "Liberation Mono",
			"Courier New", "monospace"])
	mono = f
	theme = _theme()
	_build_boot()
	_build_login()
	_build_hub()
	visible = false


## The station starting up, from its first line.
func start() -> void:
	greeting = "%s, Operator %s." % [_part_of_day(Time.get_datetime_dict_from_system().hour), OPERATOR]
	var utc := Time.get_datetime_dict_from_system(true)
	var map_ok: bool = game.rts_map.ready_to_show
	_boot_lines = [
		"[color=#%s]%s  ·  OPERATIONS CONSOLE[/color]" % [ACCENT.to_html(false), STATION],
		"[color=#%s]%04d-%02d-%02d  %02d:%02d UTC[/color]" % [DIM.to_html(false), utc.year, utc.month, utc.day, utc.hour, utc.minute],
		"",
		_check("ground relay", "LINKED", OK),
		_check("probe %s telemetry" % PROBE, "RECEIVING", OK),
		_check("probe %s camera" % PROBE, "LIVE", OK),
		_check("terrain map", "LOADED" if map_ok else "NO DATA", OK if map_ok else WARN),
		_check("orbit view", "OFFLINE", OFF),
		_check("archive", "EMPTY", OFF),
		_check("console build", build_id() if build_id() != "" else "UNKNOWN", OK if build_id() != "" else WARN),
		"",
		"[font_size=24]%s[/font_size]" % greeting,
	]
	_boot.clear()
	_boot_t = 0.0
	_boot_shown = 0
	_show(Page.BOOT)


func show_login() -> void:            # the login: it signs the operator in by itself, then the console
	_hello.text = greeting
	_note.add_theme_color_override("font_color", DIM)
	_note.text = "Signing in"
	_signing = 0.0
	_granted = -1.0
	_show(Page.LOGIN)


func show_hub() -> void:
	_show(Page.HUB)
	_refresh()
	var feed: Button = _modules.feed
	feed.grab_focus()


func _show(p: Page) -> void:
	page = p
	visible = true
	_boot.visible = p == Page.BOOT
	_login.visible = p == Page.LOGIN
	_hub.visible = p == Page.HUB


func _part_of_day(hour: int) -> String:
	if hour >= 5 and hour < 12:
		return "Good morning"
	if hour >= 12 and hour < 18:
		return "Good afternoon"
	if hour >= 18 and hour < 22:
		return "Good evening"
	return "Working late"


## The game's version as git left it (odyssey.bat brings it up to date): its commit, and when it came (the time of
## git's last move of HEAD, local), so an old copy shows: "d2af650, 9 Dec 14:02". Empty without git.
static func build_id() -> String:
	var git := ProjectSettings.globalize_path("res://").path_join("../.git")
	var head := FileAccess.get_file_as_string(git.path_join("HEAD")).strip_edges()
	var commit := head
	if head.begins_with("ref: "):
		var ref := head.substr(5)
		commit = FileAccess.get_file_as_string(git.path_join(ref)).strip_edges()
		if commit == "":
			for line in FileAccess.get_file_as_string(git.path_join("packed-refs")).split("\n"):
				if line.ends_with(" " + ref):
					commit = line.get_slice(" ", 0)
	if commit.length() < 7:
		return ""
	var out := commit.substr(0, 7)
	var moves := FileAccess.get_file_as_string(git.path_join("logs/HEAD")).strip_edges().split("\n")
	var bits := moves[moves.size() - 1].get_slice("\t", 0).split(" ")    # (old, new, who, unix time, zone)
	var t := int(bits[bits.size() - 2]) if bits.size() >= 3 else 0
	if t > 0:
		var d := Time.get_datetime_dict_from_unix_time(t + Time.get_time_zone_from_system().bias * 60)
		var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
		out += ", %d %s %02d:%02d" % [d.day, months[d.month - 1], d.hour, d.minute]
	return out


func _check(what: String, state: String, col: Color) -> String:   # a start line: what, dots, its state
	return "[color=#%s]%s[/color] [color=#%s]%s[/color]" % [DIM.to_html(false), (what + " ").rpad(38, "."),
			col.to_html(false), state]


# --- the pages ----------------------------------------------------------------------------------------------------

func _build_boot() -> void:
	_boot = RichTextLabel.new()
	_boot.bbcode_enabled = true
	_boot.scroll_active = false
	_boot.autowrap_mode = TextServer.AUTOWRAP_OFF
	_boot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boot.offset_left = 64
	_boot.offset_top = 56
	add_child(_boot)


func _build_login() -> void:
	_login = CenterContainer.new()
	_login.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_login)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PANEL, LINE, 28.0))
	panel.custom_minimum_size = Vector2(480, 0)
	_login.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_label("%s  ·  OPERATIONS" % STATION, DIM, 13))
	_hello = _label("", INK, 24)
	box.add_child(_hello)
	box.add_child(_gap(14))
	box.add_child(_label("OPERATOR", DIM, 12))
	box.add_child(_label(OPERATOR, INK, 18))
	box.add_child(_gap(6))
	_note = _label("", DIM, 14)
	box.add_child(_note)


func _grant() -> void:
	_note.add_theme_color_override("font_color", OK)
	_note.text = "Access granted."
	_granted = 0.0


func _build_hub() -> void:
	_hub = MarginContainer.new()
	_hub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		_hub.add_theme_constant_override("margin_" + side, 22)
	add_child(_hub)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_hub.add_child(col)
	# the top bar: the station; the operator, the time, the link
	var bar := HBoxContainer.new()
	bar.add_child(_label("%s  ·  OPERATIONS CONSOLE" % STATION, ACCENT, 15))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	_clock = _label("", DIM, 14)
	bar.add_child(_clock)
	bar.add_child(_label("   ● LINK", OK, 14))
	col.add_child(bar)
	var rule := ColorRect.new()
	rule.color = LINE
	rule.custom_minimum_size = Vector2(0, 1)
	col.add_child(rule)
	# the body: the modules; the probe and the log
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	col.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(320, 0)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	left.add_child(_label("MODULES", DIM, 12))
	var map_ok: bool = game.rts_map.ready_to_show
	var map_what := "no map yet"
	if map_ok:
		var km: float = float(game.rts_map.info.size) / 1000.0
		map_what = "%s  ·  %d x %d km" % [game.scene.title, roundi(km), roundi(km)]
	_module(left, "feed", "PROBE FEED", "probe %s, its camera live" % PROBE, "ONLINE", OK, true)
	_module(left, "map", "MAP", map_what, "ONLINE" if map_ok else "NO DATA", OK if map_ok else WARN, map_ok)
	_module(left, "orbit", "ORBIT VIEW", "the land from above", "OFFLINE", OFF, false)
	_module(left, "archive", "ARCHIVE", "no scans yet", "EMPTY", OFF, false)
	(_modules.feed as Button).pressed.connect(func() -> void: open_feed.emit())
	(_modules.map as Button).pressed.connect(func() -> void: open_map.emit())
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(gap)
	var sd := Button.new()
	sd.text = "SHUT DOWN"
	sd.pressed.connect(func() -> void: shut_down.emit())
	_modules.shut_down = sd
	left.add_child(sd)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)
	var probe := PanelContainer.new()
	right.add_child(probe)
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 8)
	probe.add_child(pbox)
	pbox.add_child(_label("PROBE %s" % PROBE, ACCENT, 15))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 4)
	for n: String in ["State", "Above the ground", "Speed", "Fuel", "Flights", "Time in the air", "Flown"]:
		grid.add_child(_label(n, DIM, 13))
		var v := _label("", INK, 15)
		_state[n] = v
		grid.add_child(v)
	pbox.add_child(grid)
	var logp := PanelContainer.new()
	logp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(logp)
	var lbox := VBoxContainer.new()
	lbox.add_theme_constant_override("separation", 10)
	logp.add_child(lbox)
	lbox.add_child(_label("LOG", ACCENT, 15))
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 10)
	lbox.add_child(_log_box)
	_messages()
	var foot := HBoxContainer.new()
	foot.add_child(_label("Enter: the probe's feed  ·  M: the map  ·  in the feed, Esc: back to the console", DIM, 13))
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spring)
	foot.add_child(_label(("build " + build_id()) if build_id() != "" else "", DIM, 13))
	col.add_child(foot)


func _module(parent: Control, key: String, title: String, what: String, state: String, col: Color, on: bool) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 58)
	b.disabled = not on
	b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 14)
	b.add_child(m)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_theme_constant_override("separation", 0)
	names.add_child(_label(title, INK if on else OFF, 15))
	names.add_child(_label(what, DIM if on else OFF, 12))
	row.add_child(names)
	var st := _label(state, col, 12)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(st)
	parent.add_child(b)
	_modules[key] = b


func _messages() -> void:          # the station's log at the shift's start (its times a few minutes back)
	var now := int(Time.get_unix_time_from_system())
	for m: Array in [
			[14, "MISSION CONTROL", "Good shift, Operator %s. Probe %s is %d m up over %s, over the fog, and reports green. The fog lies over the whole sector. Your map is the old one, from before. Send a quadcopter down where you want to look: under the fog, only its LiDAR sees." % [OPERATOR, PROBE, roundi(game.START_ALT), game.scene.title]],
			[11, "PROBE %s" % PROBE, "Systems check complete. Flight controls: manual. Autopilot: offline. Sensors: limited."],
			[3, "STATION", "Orbit view and archive offline until the next uplink."]]:
		var t := Time.get_datetime_dict_from_unix_time(now - int(m[0]) * 60)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var at := _label("%02d:%02d" % [t.hour, t.minute], DIM, 13)
		at.custom_minimum_size = Vector2(52, 0)
		at.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(at)
		var who := _label(m[1], ACCENT, 13)
		who.custom_minimum_size = Vector2(160, 0)
		who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(who)
		var said := _label(m[2], INK, 14)
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(said)
		_log_box.add_child(row)


func _refresh() -> void:            # the probe's state and the clock, as they are now
	var now := Time.get_datetime_dict_from_system()   # (the player's local time: DESIGN.md)
	_clock.text = "OPERATOR %s   ·   %04d-%02d-%02d  %02d:%02d:%02d" % [OPERATOR, now.year, now.month, now.day,
			now.hour, now.minute, now.second]
	var g: Object = game.glider
	if g == null:
		return
	var state := "In flight"
	var col := OK
	if g.state == Glider.GROUND:
		state = "On the ground, at the strip" if game.scene.on_strip(g.x, g.y) else "On the ground"
	elif g.state == Glider.CRASHED:
		state = "Lost: %s" % g.why
		col = WARN
	_state["State"].text = state
	_state["State"].add_theme_color_override("font_color", col)
	_state["Above the ground"].text = "%d m" % roundi(g.agl())
	_state["Speed"].text = "%d km/h" % roundi(g.v * 3.6)
	_state["Fuel"].text = "%d %%" % roundi(100.0 * g.fuel_share())
	_state["Flights"].text = str(g.flights)
	_state["Time in the air"].text = "%d:%02d" % [int(g.time_air) / 60, int(g.time_air) % 60]
	_state["Flown"].text = "%.1f km" % (g.dist / 1000.0)


# --- time, keys, the mouse ------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	match page:
		Page.BOOT:
			_boot_t += delta
			while _boot_shown < _boot_lines.size() and _boot_t >= (_boot_shown + 1) * BOOT_STEP:
				_boot.append_text(_boot_lines[_boot_shown] + "\n")
				_boot_shown += 1
			if _boot_shown >= _boot_lines.size() and _boot_t >= _boot_lines.size() * BOOT_STEP + BOOT_HOLD:
				show_login()
		Page.LOGIN:
			if _granted < 0.0:
				_signing += delta
				_note.text = "Signing in" + ".".repeat(int(_signing / 0.2) % 4)
				if _signing >= SIGN_IN:
					_grant()
			else:
				_granted += delta
				if _granted >= GRANTED_HOLD:
					show_hub()
		Page.HUB:
			_tick += delta
			if _tick >= 0.25:
				_tick = 0.0
				_refresh()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_skip()


func _skip() -> void:               # a key or a click: on past the start and the login
	if page == Page.BOOT:
		show_login()
	elif page == Page.LOGIN:
		show_hub()


func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey):
		return
	get_viewport().set_input_as_handled()   # (the flight's keys rest while the console is shown)
	if not e.pressed or e.echo:
		return
	if page != Page.HUB:
		_skip()
	else:
		match e.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				open_feed.emit()
			KEY_M:
				if game.rts_map.ready_to_show:
					open_map.emit()


func _draw() -> void:               # the ground: dark, a faint grid
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var c := Color(LINE, 0.35)
	var step := 48.0
	for i in range(1, int(size.x / step) + 1):
		draw_line(Vector2(i * step, 0), Vector2(i * step, size.y), c, 1.0)
	for j in range(1, int(size.y / step) + 1):
		draw_line(Vector2(0, j * step), Vector2(size.x, j * step), c, 1.0)


# --- the look --------------------------------------------------------------------------------------------------------

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = mono
	t.default_font_size = 15
	t.set_color("font_color", "Label", INK)
	t.set_font("normal_font", "RichTextLabel", mono)
	t.set_font_size("normal_font_size", "RichTextLabel", 16)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_stylebox("normal", "Button", _box(PANEL, LINE))
	t.set_stylebox("hover", "Button", _box(Color("0f1d26"), ACCENT.darkened(0.35)))
	t.set_stylebox("pressed", "Button", _box(Color("143040"), ACCENT))
	t.set_stylebox("disabled", "Button", _box(Color("080d11"), Color("131c22")))
	var focus := _box(Color(0, 0, 0, 0), ACCENT)
	focus.draw_center = false
	t.set_stylebox("focus", "Button", focus)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", ACCENT)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", OFF)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, LINE, 16.0))
	return t


func _box(bg: Color, border: Color, pad := 10.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(1)
	b.set_content_margin_all(pad)
	return b


func _label(text: String, col := INK, px := 15) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_size_override("font_size", px)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
