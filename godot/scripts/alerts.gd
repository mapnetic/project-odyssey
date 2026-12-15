extends Control
## The alerts' window (Adrian, 14 Dec 2026: "make the list of alerts"; docs/ground_station/GROUND_STATION.md, point
## 7): one list for the whole fleet, the newest first, each with its time (UTC), the drone it is about and words.
## Red a warning, amber a caution, grey an advisory (ISA-101: colour only for what is not normal); a warning or a
## caution not yet acknowledged has its triangle filled and blinking. A click on an alert acknowledges it; a click
## on one acknowledged puts the map on its drone. ACK ALL acknowledges every one. An alert whose condition has passed
## says CLEARED; acknowledged and cleared, it stays in the list, dim (the last MOST kept).
## The conditions are looked at 4 times a second (check()): the battery and the fuel, the link, the ground under
## the Mother, a drone lost; the advisories are the quadcopters launched, recovered, charged.

signal raised(level: int, who: String, text: String)   # a caution or a warning, as it comes

const Glider := preload("res://scripts/glider.gd")

const ROW := 24.0
const HEAD := 28.0
const PAD := 8.0
const MOST := 60
const EVERY := 0.25                     # s: the conditions looked at so often
const BACK := Color("17191d")
const ROW_BACK := Color("1c1f24")
const ROW_HOVER := Color("23272d")
const LINE := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const FAINT := Color("5a6069")
const WARNING := Color("e0524a")
const CAUTION := Color("e8b13a")
const BUTTON := Vector2(64.0, 18.0)

enum {ADVISORY, CAUTION_, WARNING_}

var game: Node                          # main.gd
var font: Font
var win: Control                        # its window (its title's source: how many wait to be acknowledged)
var list: Array[Dictionary] = []        # the newest first: {key, level, who, vehicle, text, time, acked, active}
var changed_to := 0                     # (counts every change: a trial's way to see one)
var _active := {}                       # condition key -> its alert, while the condition holds
var _was := {}                          # what was, for the events: quad_out, lost, charged
var _rows: Array[Rect2] = []
var _ack_all := Rect2()
var _hover := -1
var _scroll := 0
var _tick := 0.0
var _blink := 0.0


func _init(a_game: Node, a_font: Font) -> void:
	game = a_game
	font = a_font
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_tick += delta
	_blink += delta
	if _tick >= EVERY:
		_tick = 0.0
		check()
		if is_visible_in_tree():
			queue_redraw()


func _title() -> void:                  # its window's title: how many wait
	if win == null:
		return
	var u := unacked()
	var src := ("%d UNACKNOWLEDGED" % u) if u > 0 else "ALL ACKNOWLEDGED"
	if win.source != src:
		win.source = src
		win.queue_redraw()


func unacked() -> int:
	var n := 0
	for a in list:
		if not a.acked and a.level > ADVISORY:
			n += 1
	return n


func active_count() -> int:
	return _active.size()


## The conditions, as they are now: each raised once while it holds, cleared when it passes (a little past its
## threshold, so a value wavering on it does not raise it again and again).
func check() -> void:
	var p: Glider = game.plane
	var q: Glider = game.quad
	var qn: String = game.quad_name()
	var qk := "quad%d" % (game.quads_lost.size() + 1)
	var out: bool = game.quad_out
	var link: float = game.link() if out else 1.0
	var fuel := p.fuel_share()
	var bat := q.fuel_share()
	var air := p.state == Glider.AIR
	# the Mother
	_hold("mother_fuel_crit", fuel < 0.10, fuel > 0.12, WARNING_, "MOTHER", "mother",
			"FUEL CRITICAL · %.1f L" % p.fuel)
	_hold("mother_fuel_low", fuel < 0.25 and fuel >= 0.10, fuel > 0.27 or fuel < 0.10, CAUTION_, "MOTHER", "mother",
			"FUEL LOW · %.1f L" % p.fuel)
	_hold("mother_terrain", air and p.agl() < 150.0 and p.vz < -1.0, not air or p.agl() > 200.0 or p.vz > 0.5,
			CAUTION_, "MOTHER", "mother", "TERRAIN · %d m OVER THE GROUND, SINKING" % roundi(p.agl()))
	_hold("mother_lost", p.state == Glider.CRASHED, p.state != Glider.CRASHED, WARNING_, "MOTHER", "mother",
			"LOST · %s" % p.why.to_upper())
	# the quadcopter out
	_hold("quad_batt_crit", out and bat < 0.10, not out or bat > 0.12, WARNING_, qn, qk,
			"BATTERY CRITICAL · %d%% · RECOVER NOW" % roundi(q.fuel))
	_hold("quad_batt_low", out and bat < 0.25 and bat >= 0.10, not out or bat > 0.27 or bat < 0.10, CAUTION_, qn, qk,
			"BATTERY LOW · %d%%" % roundi(q.fuel))
	var bingo: float = game.quad_bingo() if out else 0.0
	_hold("quad_bingo", out and q.fuel <= bingo and bat >= 0.10, not out or q.fuel > bingo + 2.0 or bat < 0.10,
			CAUTION_, qn, qk, "BINGO · TURN BACK: %d%% LEFT, %d%% TO REACH THE MOTHER" % [roundi(q.fuel), roundi(bingo)])
	_hold("quad_link_lost", out and link < 0.15, not out or link > 0.25, WARNING_, qn, qk,
			"LINK LOST TO THE MOTHER · %s" % _why_link(q, p))
	_hold("quad_link_weak", out and link < 0.5 and link >= 0.15, not out or link > 0.6 or link < 0.15, CAUTION_, qn, qk,
			"LINK WEAK · %d%%" % roundi(link * 100.0))
	# the events: launched, recovered, lost, charged
	var lost: int = game.quads_lost.size()
	var rec: bool = game.recovering
	if _was.is_empty():
		_was = {out = out, lost = lost, charged = bat >= 0.995, rec = rec}
		return
	if rec and not _was.rec:
		raise(ADVISORY, "MOTHER", "mother", "RECOVERY · COMING DOWN TO %d m TO MEET %s" % [roundi(game.recovery_z()), qn])
	elif not rec and _was.rec and out:
		raise(ADVISORY, "MOTHER", "mother", "RECOVERY CALLED OFF · CLIMBING BACK")
	if lost > _was.lost:
		var n := "QUAD-%d" % lost
		raise(WARNING_, n, "quad%d" % lost, "LOST · %s" % (game.quads_lost[lost - 1] as String).to_upper())
	elif out and not _was.out:
		raise(ADVISORY, qn, qk, "LAUNCHED · BATTERY %d%%" % roundi(q.fuel))
	elif not out and _was.out:
		raise(ADVISORY, qn, qk, "RECOVERED · BATTERY %d%%, CHARGING" % roundi(q.fuel))
	var charged := bat >= 0.995
	if not out and charged and not _was.charged and lost == _was.lost:
		raise(ADVISORY, qn, qk, "CHARGED · READY TO LAUNCH")
	_was = {out = out, lost = lost, charged = charged, rec = rec}


func _why_link(q: Glider, p: Glider) -> String:
	var d := Vector2(q.x - p.x, q.y - p.y).length()
	return "%s APART" % (game._far(d) as String).to_upper() if d > 0.75 * game.LINK_RANGE else "THE GROUND BETWEEN"


func _hold(key: String, on: bool, off: bool, level: int, who: String, vehicle: String, text: String) -> void:
	if _active.has(key):
		var a: Dictionary = _active[key]
		if off:
			a.active = false
			_active.erase(key)
			changed_to += 1
		elif a.text != text:            # (its numbers kept up to date while it holds)
			a.text = text
	elif on:
		_active[key] = raise(level, who, vehicle, text, true)


func raise(level: int, who: String, vehicle: String, text: String, active := false) -> Dictionary:
	if level != ADVISORY:               # (one view: no alerts' window; main.gd says it on the banner)
		raised.emit(level, who, text)
	var a := {level = level, who = who, vehicle = vehicle, text = text, active = active, acked = level == ADVISORY,
			time = Time.get_time_string_from_system(true)}
	list.push_front(a)
	if list.size() > MOST:
		list.resize(MOST)
	_scroll = 0
	changed_to += 1
	_title()
	queue_redraw()
	return a


func ack(a: Dictionary) -> void:
	a.acked = true
	changed_to += 1
	_title()
	queue_redraw()


func ack_all() -> void:
	for a in list:
		a.acked = true
	changed_to += 1
	_title()
	queue_redraw()


func clear_all() -> void:               # (R: back to the start)
	list.clear()
	_active.clear()
	_was.clear()
	changed_to += 1
	_title()
	queue_redraw()


func _ink(level: int) -> Color:
	return [DIM, CAUTION, WARNING][level]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var u := unacked()
	var head := "%d ACTIVE · %d UNACKNOWLEDGED" % [active_count(), u] if not list.is_empty() else "NO ALERTS"
	draw_string(font, Vector2(PAD, 18.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CAUTION if u > 0 else DIM)
	_ack_all = Rect2()
	if u > 0:
		_ack_all = Rect2(Vector2(size.x - PAD - BUTTON.x, 5.0), BUTTON)
		draw_rect(_ack_all, Color("2a2e34"))
		draw_rect(_ack_all, Color("4a5059"), false, 1.0)
		var tw := font.get_string_size("ACK ALL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, _ack_all.position + Vector2((BUTTON.x - tw) / 2.0, 13.0), "ACK ALL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK)
	_rows.clear()
	var y := HEAD
	var lit := fmod(_blink, 1.0) < 0.6
	for k in range(_scroll, list.size()):
		if y + ROW > size.y:
			break
		var a: Dictionary = list[k]
		var r := Rect2(PAD, y, size.x - 2.0 * PAD, ROW - 2.0)
		_rows.append(r)
		var old: bool = a.acked and not a.active
		draw_rect(r, ROW_HOVER if k == _hover else ROW_BACK)
		if not a.acked:
			draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), _ink(a.level))
		var col := FAINT if old else (_ink(a.level) if a.level > ADVISORY else DIM)
		var cy := r.position.y + r.size.y / 2.0
		var x := r.position.x + 10.0
		if a.level == ADVISORY:
			draw_circle(Vector2(x + 6.0, cy), 3.0, col)
		else:
			var tri := PackedVector2Array([Vector2(x + 6.0, cy - 6.0), Vector2(x + 12.0, cy + 5.0), Vector2(x, cy + 5.0)])
			if not a.acked and (lit or a.level == CAUTION_):
				draw_colored_polygon(tri, col)
				draw_string(font, Vector2(x + 4.5, cy + 4.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, BACK)
			else:
				tri.append(tri[0])
				draw_polyline(tri, col, 1.0)
		x += 20.0
		draw_string(font, Vector2(x, cy + 4.0), a.time, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FAINT if old else DIM)
		x += 56.0
		draw_string(font, Vector2(x, cy + 4.0), a.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FAINT if old else INK)
		x += 58.0
		var state := "" if a.active else ("CLEARED" if a.level > ADVISORY else "")
		if not a.acked:
			state = "ACK" if a.active else "CLEARED · ACK"
		var sw := font.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var room := r.end.x - 10.0 - sw - 10.0 - x
		draw_string(font, Vector2(x, cy + 4.0), a.text, HORIZONTAL_ALIGNMENT_LEFT, room, 11,
				FAINT if old else (col if a.level > ADVISORY and not a.acked else INK))
		if state != "":
			draw_string(font, Vector2(r.end.x - 10.0 - sw, cy + 4.0), state, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
					col if not a.acked else FAINT)
		y += ROW


func row_at(p: Vector2) -> int:         # the alert's index in the list under a point, -1 none
	for k in _rows.size():
		if _rows[k].has_point(p):
			return _scroll + k
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := row_at(e.position)
		if k != _hover:
			_hover = k
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_scroll = maxi(0, _scroll - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_scroll = clampi(_scroll + 1, 0, maxi(0, list.size() - 1))
			MOUSE_BUTTON_LEFT:
				if _ack_all.has_point(e.position):
					ack_all()
				else:
					var k := row_at(e.position)
					if k >= 0:
						var a: Dictionary = list[k]
						if not a.acked:
							ack(a)
						else:
							game.fleet.show_on_map(a.vehicle)
			_:
				return
		accept_event()
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
		_hover = -1
		queue_redraw()
