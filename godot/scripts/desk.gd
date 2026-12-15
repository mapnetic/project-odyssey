extends Control
## The ground station's desk (Adrian, 14 Dec 2026: "everything is on a remote desktop, so the windows can be
## interactive, move"; docs/ground_station/GROUND_STATION.md): the player is at a computer far from the drones. A thin
## bar on top, the remote session's (the station, its round trip, the frames, the operator, the hour); a taskbar below
## (the layouts, a button for each window: shown, put away); between them the windows (gcs_window.gd, and the cockpit
## view's own), the tactical map in the middle. A press on a window brings it to the front. The layout is kept between
## starts (user://desk.cfg; not in the trials).

const GcsWindow := preload("res://scripts/gcs_window.gd")

const BAR := 24.0                       # px: the remote session's bar
const TASK := 32.0                      # px: the taskbar
const GAP := 6.0                        # px: between the windows laid out
const FLEET_H := 476.0                  # px: the fleet's window, all its cards shown
const TIMELINE_H := 196.0               # px: the timeline's window, under the map (its four lanes)
const MEMORY := "user://desk.cfg"
const LAYOUT_VERSION := 5            # (2: the fleet's window; 3: the alerts'; 4: the timeline; 5: the SAR's, the LiDAR's)
const BACK := Color("0e1013")
const STRIP := Color("07080a")
const LINE := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const SELECTED := Color("4ea3e0")
const SESSION := "MOTHER-GCS-01"        # (the station: a name; the host and its round trip, as a remote session shows)
const HOST := "10.40.2.17"

var ui := 1.0                           # the game's scale (the screen's px in one of the desk's)
var remember := true
var bare := false                       # one view (the map's screen): no remote session's bar (the drones' bar is over it)
var layer: Control                      # the windows, in their order (the last in front)
var entries: Array[Dictionary] = []     # {key, label, ctl, own: a GcsWindow, show: Callable(bool), shown: Callable}
var operator := "OPERATOR"
var font: Font
var _buttons: Array[Dictionary] = []    # the bars' buttons as drawn: {rect, act}
var _rtt := 48.0
var _tick := 0.0
var _laid := false


func setup(a_font: Font, a_ui: float) -> void:
	font = a_font
	ui = a_ui
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	layer = Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.child_order_changed.connect(_mark_front)
	var who := OS.get_environment("USERNAME")
	if who == "":
		who = OS.get_environment("USER")
	if who != "":
		operator = who.to_upper()
	resized.connect(_refit)


func whole_area() -> Rect2:             # the whole screen, the bars too (the drone's camera filling it)
	var s := size if size.x > 1.0 else get_parent_area_size()
	return Rect2(Vector2.ZERO, s.max(Vector2(100.0, 100.0)))


func work_area() -> Rect2:              # between the two bars
	var s := size if size.x > 1.0 else get_parent_area_size()
	var top := 0.0 if bare else BAR
	return Rect2(0.0, top, maxf(s.x, 100.0), maxf(s.y - top - TASK, 100.0))


## A window of its own (gcs_window.gd), laid in the desk.
## over_map: laid over the map's corner (in front of it); on_demand: shown when asked for, not by the layouts.
func add_window(key: String, label: String, win: Control, over_map := false, on_demand := false) -> void:
	win.desk = self
	layer.add_child(win)
	win.put_away.connect(set_shown.bind(key, false))
	win.changed.connect(keep)
	entries.append({key = key, label = label, ctl = win, own = true, over_map = over_map, on_demand = on_demand})


## Another window, drawn by itself (the cockpit view): shown and put away by these.
func add_other(key: String, label: String, ctl: Control, show: Callable, shown: Callable, put: Callable) -> void:
	if ctl.get_parent() != layer:
		layer.add_child(ctl)
	entries.append({key = key, label = label, ctl = ctl, own = false, show = show, shown = shown, put = put})


func entry(key: String) -> Dictionary:
	for e in entries:
		if e.key == key:
			return e
	return {}


func is_shown(key: String) -> bool:
	var e := entry(key)
	if e.is_empty():
		return false
	return e.ctl.visible if e.own else bool((e.shown as Callable).call())


func set_shown(key: String, on: bool) -> void:
	var e := entry(key)
	if e.is_empty():
		return
	if e.own:
		e.ctl.visible = on
	else:
		(e.show as Callable).call(on)
	if on:
		raise(e.ctl)
	else:
		_mark_front()
	keep()
	queue_redraw()


func raise(ctl: Control) -> void:
	if ctl.get_parent() == layer:
		layer.move_child(ctl, -1)
	_mark_front()


func _mark_front() -> void:             # the window in front: its title bar marked
	var front: Control = null
	for k in range(layer.get_child_count() - 1, -1, -1):
		var c := layer.get_child(k) as Control
		if c != null and c.visible:
			front = c
			break
	for e in entries:
		if e.own and is_instance_valid(e.ctl) and e.ctl.active != (e.ctl == front):
			e.ctl.active = e.ctl == front
			e.ctl.queue_redraw()


func other_rects(but: Control) -> Array[Rect2]:   # the shown windows' rects but one (to snap to)
	var out: Array[Rect2] = []
	for e in entries:
		if e.ctl != but and is_shown(e.key):
			out.append(Rect2(e.ctl.position, e.ctl.size))
	return out


## The layout a station starts with: the flight's panel on the left, the map in the middle, the camera on the right
## and the fleet's cards under it, the alerts under them; the timeline under the map; over the map's lower corners the
## SAR's strip (on the left, tall: her way is up) and the LiDAR's view (on the right, when it is on).
func standard_rects() -> Dictionary:
	var a := work_area().grow(-GAP)
	var side := minf(300.0, a.size.x * 0.24)
	var cam_w := clampf(a.size.x * 0.3, 300.0, 620.0)
	var cam_h := minf(cam_w * 0.5625 + GcsWindow.TITLE, a.size.y)
	var map_x := a.position.x + side + GAP
	var rest := a.size.y - cam_h - GAP          # (under the camera: the fleet's cards, as tall as they need, then the alerts)
	var fleet_h := minf(FLEET_H, rest * 0.75)
	var tl_h := minf(TIMELINE_H, a.size.y * 0.25)
	var map := Rect2(map_x, a.position.y, a.end.x - cam_w - GAP - map_x, a.size.y - tl_h - GAP)
	var sar_w := clampf(map.size.x * 0.32, 260.0, 420.0)
	var sar_h := clampf(map.size.y * 0.55, 160.0, sar_w * 1.3)
	var lid_w := clampf(map.size.x * 0.45, 260.0, 560.0)
	var lid_h := minf(lid_w * 0.5625 + GcsWindow.TITLE, map.size.y * 0.6)
	return {
		sar = Rect2(map.position.x + GAP, map.end.y - sar_h - GAP, sar_w, sar_h),
		lidar = Rect2(map.end.x - lid_w - GAP, map.end.y - lid_h - GAP, lid_w, lid_h),
		flight = Rect2(a.position, Vector2(side, a.size.y)),
		map = Rect2(map_x, a.position.y, a.end.x - cam_w - GAP - map_x, a.size.y - tl_h - GAP),
		timeline = Rect2(map_x, a.end.y - tl_h, a.end.x - cam_w - GAP - map_x, tl_h),
		camera = Rect2(a.end.x - cam_w, a.position.y, cam_w, cam_h),
		fleet = Rect2(a.end.x - cam_w, a.position.y + cam_h + GAP, cam_w, fleet_h),
		alerts = Rect2(a.end.x - cam_w, a.position.y + cam_h + fleet_h + 2.0 * GAP, cam_w, rest - fleet_h - GAP),
	}


func lay_standard() -> void:
	var r := standard_rects()
	for e in entries:
		if not r.has(e.key):
			continue
		if e.own:
			e.ctl.maxed = false
			e.ctl.set_rect(r[e.key])
			if not e.get("on_demand", false):
				e.ctl.visible = true
		else:
			(e.put as Callable).call(r[e.key])
	_raise_map()
	_laid = true
	keep()
	queue_redraw()


## The map's screen (one view; Adrian, 15 Dec 2026: M, the map full screen): the map filling it, the panels over it:
## on the right the fleet's cards, the SAR's strip, the alerts; the timeline along the bottom (its layers' panel on
## the map's own left, ai_layer.gd; its small map in the lower left corner). The flight's panel put away (the drones'
## bar says what it said).
func map_screen_rects() -> Dictionary:
	var a := work_area()
	var top := a.position.y + GcsWindow.TITLE + GAP
	var low := a.end.y - GAP
	var right_w := clampf(a.size.x * 0.2, 300.0, 380.0)
	var room := low - top
	var fleet_h := minf(FLEET_H, room * 0.46)
	var sar_h := minf(right_w * 0.95, room * 0.34)
	var tl_h := minf(TIMELINE_H, a.size.y * 0.22)
	var rx := a.end.x - right_w - GAP
	return {
		map = a,
		fleet = Rect2(rx, top, right_w, fleet_h),
		sar = Rect2(rx, top + fleet_h + GAP, right_w, sar_h),
		alerts = Rect2(rx, top + fleet_h + sar_h + 2.0 * GAP, right_w, low - top - fleet_h - sar_h - 2.0 * GAP),
		timeline = Rect2(a.position.x + 290.0, low - tl_h, rx - GAP - a.position.x - 290.0, tl_h),
	}


func lay_map_screen() -> void:
	var r := map_screen_rects()
	for e in entries:
		if not e.own:
			continue
		if e.key == "map":
			e.ctl.maxed = false
			e.ctl.set_rect(r.map)
			e.ctl.set_maxed(true)
			e.ctl.visible = true
		elif r.has(e.key):
			e.over_map = true
			e.ctl.maxed = false
			e.ctl.set_rect(r[e.key])
			e.ctl.visible = true
		else:
			e.ctl.visible = false
	_raise_map()
	queue_redraw()


func lay_map_only() -> void:            # the map filling the desk, in front
	var map := entry("map")
	if map.is_empty():
		return
	map.ctl.visible = true
	map.ctl.set_maxed(true)
	raise(map.ctl)
	keep()
	queue_redraw()


## Where the windows were left at the last start; false: none kept (the standard layout then).
func recall() -> bool:
	var cfg := ConfigFile.new()
	if not remember or cfg.load(MEMORY) != OK or int(cfg.get_value("desk", "version", 0)) != LAYOUT_VERSION:
		return false
	for e in entries:
		if not e.own or not cfg.has_section_key(e.key, "rect"):
			continue
		var r: Variant = cfg.get_value(e.key, "rect")
		if r is Rect2:
			e.ctl.set_rect(r)
			e.ctl._before = r
			if bool(cfg.get_value(e.key, "maxed", false)):
				e.ctl.maxed = false
				e.ctl.set_maxed(true)
			e.ctl.visible = bool(cfg.get_value(e.key, "shown", true))
	_laid = true
	_raise_map()
	return true


func _raise_map() -> void:              # the map in front of the windows round it; those over it in front of it
	var map := entry("map")
	if not map.is_empty() and map.ctl.visible:
		raise(map.ctl)
	for e in entries:
		if e.get("over_map", false) and e.ctl.visible:
			raise(e.ctl)


func keep() -> void:
	if not remember or not _laid:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("desk", "version", LAYOUT_VERSION)
	for e in entries:
		if e.own:
			cfg.set_value(e.key, "rect", e.ctl._before if e.ctl.maxed else Rect2(e.ctl.position, e.ctl.size))
			cfg.set_value(e.key, "maxed", e.ctl.maxed)
			cfg.set_value(e.key, "shown", e.ctl.visible)
	cfg.save(MEMORY)


func _refit() -> void:
	for e in entries:
		if e.own:
			e.ctl.refit()
	queue_redraw()


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 1.0:                    # (the clocks and the numbers once a second)
		_tick = 0.0
		_rtt = clampf(_rtt + randf_range(-4.0, 4.0), 38.0, 64.0)
		queue_redraw()


func _input(e: InputEvent) -> void:     # a press on a window: it comes to the front (and the press goes on to it)
	if not (e is InputEventMouseButton) or not e.pressed or not visible:
		return
	var p: Vector2 = (make_input_local(e) as InputEventMouseButton).position
	for k in range(layer.get_child_count() - 1, -1, -1):
		var c := layer.get_child(k) as Control
		if c != null and c.visible and Rect2(c.position, c.size).has_point(p):
			if k != layer.get_child_count() - 1:
				layer.move_child(c, -1)
				_mark_front()
				queue_redraw()
			return


func _gui_input(e: InputEvent) -> void:  # the bars' buttons
	if not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	for b in _buttons:
		if (b.rect as Rect2).has_point(e.position):
			(b.act as Callable).call()
			accept_event()
			return


func _task_press(key: String) -> void:   # a window's button: shown and in front; in front already: put away
	if not is_shown(key):
		set_shown(key, true)
		return
	var e := entry(key)
	if layer.get_child(layer.get_child_count() - 1) == e.ctl:
		set_shown(key, false)
	else:
		raise(e.ctl)
		queue_redraw()


# --- drawing ---------------------------------------------------------------------------------------------------------

func _pair(x: float, y: float, label: String, value: String, room := 0.0) -> float:   # "LABEL value", its end
	var at := x + 12.0
	draw_string(font, Vector2(at, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	at += font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 6.0
	draw_string(font, Vector2(at, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	at += font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	at = maxf(at, x + room)
	draw_line(Vector2(at + 0.5, y - 12.0), Vector2(at + 0.5, y + 6.0), LINE, 1.0)
	return at


func _draw() -> void:
	_buttons.clear()
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	if bare:
		_draw_taskbar()
		return
	# the remote session
	draw_rect(Rect2(0, 0, size.x, BAR), STRIP)
	draw_line(Vector2(0, BAR - 0.5), Vector2(size.x, BAR - 0.5), LINE, 1.0)
	var y := BAR / 2.0 + 4.0
	draw_rect(Rect2(10, BAR / 2.0 - 3.5, 7, 7), INK)
	var x := _pair(8.0, y, "REMOTE SESSION", SESSION)
	x = _pair(x, y, "HOST", HOST)
	x = _pair(x, y, "RTT", "%d ms" % roundi(_rtt))
	x = _pair(x, y, "FRAMES", "%d / s" % roundi(Engine.get_frames_per_second()))
	var now := Time.get_datetime_dict_from_system()
	var utc := Time.get_datetime_dict_from_system(true)
	var right := [["OPERATOR", operator], ["LOCAL", "%02d:%02d:%02d" % [now.hour, now.minute, now.second]],
			["UTC", "%02d:%02d:%02dZ" % [utc.hour, utc.minute, utc.second]]]
	var w := 0.0
	for r: Array in right:
		w += font.get_string_size(r[0] + r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 30.0
	x = size.x - w - 8.0
	if x > 520.0:
		draw_line(Vector2(x + 0.5, 4.0), Vector2(x + 0.5, BAR - 4.0), LINE, 1.0)
		for r: Array in right:
			x = _pair(x, y, r[0], r[1])
	_draw_taskbar()


func _draw_taskbar() -> void:
	var t := size.y - TASK
	draw_rect(Rect2(0, t, size.x, TASK), STRIP)
	draw_line(Vector2(0, t + 0.5), Vector2(size.x, t + 0.5), LINE, 1.0)
	var y := t + TASK / 2.0 + 4.0
	var at := [0.0]                     # (a lambda takes a copy of a number: the place along kept in an array)
	var cell := func(text: String, on: bool, act: Callable, bold := false) -> void:
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var r := Rect2(at[0], t, tw + 28.0, TASK)
		if on:
			draw_rect(Rect2(r.position + Vector2(0, 1), r.size - Vector2(0, 1)), Color("15181c"))
			draw_rect(Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), SELECTED)
		draw_string(font, Vector2(r.position.x + 14.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK if on or bold else DIM)
		draw_line(Vector2(r.end.x - 0.5, t + 1.0), Vector2(r.end.x - 0.5, t + TASK), LINE, 1.0)
		if act.is_valid():
			_buttons.append({rect = r, act = act})
		at[0] = r.end.x
	cell.call("GCS", false, Callable(), true)
	if bare:                            # (the map's screen: its own layout, or the map alone)
		cell.call("LAYOUT: PANELS", false, lay_map_screen)
	else:
		cell.call("LAYOUT: STANDARD", false, lay_standard)
	cell.call("MAP ONLY", false, lay_map_only)
	at[0] += 18.0
	draw_line(Vector2(at[0] - 0.5, t + 1.0), Vector2(at[0] - 0.5, t + TASK), LINE, 1.0)
	for e in entries:
		cell.call(e.label, is_shown(e.key), _task_press.bind(e.key))
