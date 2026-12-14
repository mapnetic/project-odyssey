extends Control
## The timeline's window (Adrian, 14 Dec 2026: "make the timeline for the next 15 minutes";
## docs/ground_station/GROUND_STATION.md, point 6): what is coming, as it goes now, on one axis from now to 15 minutes
## on, a lane each: the Mother (her fuel: a quarter, a tenth, empty; gliding: none used), the quadcopter in use (out:
## its BINGO, the last moment it can turn back and reach the Mother with a tenth left, then a quarter, a tenth,
## empty; aboard: charged), the AI's products being computed (ready), the light (the sun's height: sunset, dusk,
## dawn, sunrise). Grey while all is well, amber and red for what is not (as the alerts'). Beyond 15 minutes: the
## next one written at the end. A click on a lane puts the map on its drone.

const Glider := preload("res://scripts/glider.gd")

const SPAN := 15.0                      # min: the axis
const LABEL_W := 128.0                  # px: the lanes' names
const AXIS := 26.0                      # px: the axis on top
const PAD := 8.0
const BACK := Color("17191d")
const LANE := Color("1c1f24")
const LINE := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const FAINT := Color("5a6069")
const SELECTED := Color("4ea3e0")
const NORMAL := Color("6d747e")
const CAUTION := Color("e8b13a")
const WARNING := Color("e0524a")
const DAY := Color("8a919b")
const DUSK := Color("4f5866")
const NIGHT := Color("262c38")

var game: Node                          # main.gd
var font: Font
var _lane_rects: Array[Dictionary] = [] # as drawn: {key, rect}
var _tick := 0.0


func _init(a_game: Node, a_font: Font) -> void:
	game = a_game
	font = a_font
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.5 and is_visible_in_tree():
		_tick = 0.0
		queue_redraw()


## The lanes as things go now: {key, name, state, flown, segs: [[from, to (min), level or a colour]], marks: [[at
## (min), words, level]], note: what is beyond the axis or why the lane is empty}. level: 0 normal, 1 caution,
## 2 warning.
func lanes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Glider = game.plane
	var q: Glider = game.quad
	# the Mother: her fuel as she flies now
	var m := {key = "mother", name = "MOTHER", flown = game.glider == p, segs = [], marks = [], note = "",
			state = "RECOVERY" if game.recovering else ("ORBIT" if game.quad_out else
			("ON THE STRIP" if p.state == Glider.GROUND else "FLYING"))}
	if p.state == Glider.CRASHED:
		m.state = "LOST"
		m.note = "lost"
	else:
		var rate: float = p.power() * p.FUEL_L / p.FUEL_FULL_MIN        # L a minute
		if rate < 0.001:
			m.note = "gliding: no fuel used" if p.state == Glider.AIR else "engine off: no fuel used"
		else:
			_drain(m, p.fuel / p.FUEL_L * 100.0, rate / p.FUEL_L * 100.0, -1.0, "FUEL")
	if game.recovering:                 # (coming down to meet the quadcopter: when they meet, the height)
		var meet: float = game.meet_s() / 60.0
		m.segs = [[0.0, minf(meet, SPAN), DUSK]] + m.segs
		if meet <= SPAN:
			m.marks.push_front([meet, "MEETS %s · %d m" % [game.quad_name(), roundi(game.recovery_z())], 0])
		else:
			m.note = "meets %s in %s" % [game.quad_name(), _minutes(meet)]
	out.append(m)
	# the quadcopter in use
	var lost: int = game.quads_lost.size()
	var qd := {key = "quad%d" % (lost + 1), name = game.quad_name(), flown = game.glider == q, segs = [], marks = [],
			note = "", state = ""}
	if lost >= game.QUADS:
		qd.state = "NONE LEFT"
		qd.note = "every quadcopter lost"
	elif game.quad_out:
		qd.state = "OUT"
		var d: float = q.draining()
		if d <= 0.0:
			qd.note = "on the ground: no battery used"
		else:
			_drain(qd, q.fuel, d, game.quad_bingo(), "BATT")
	else:
		qd.state = "ABOARD"
		if q.fuel >= 99.5:
			qd.note = "charged: ready to launch"
		else:
			var full: float = (100.0 - q.fuel) / game.CHARGE
			qd.segs.append([0.0, minf(full, SPAN), NORMAL])
			if full <= SPAN:
				qd.marks.append([full, "CHARGED", 0])
			else:
				qd.note = "charged in %d min" % ceili(full)
	out.append(qd)
	# the AI's products being computed
	var ai := {key = "", name = "AI PRODUCTS", flown = false, segs = [], marks = [], note = "", state = ""}
	var ai_layer: Variant = game.rts_map.ai
	var busy := 0
	if ai_layer != null:
		for pr: Dictionary in ai_layer.products:
			if pr.state != "computing":
				continue
			busy += 1
			var t: float = (1.0 - pr.progress) * pr.total / 60.0
			ai.segs.append([0.0, minf(t, SPAN), NORMAL])
			ai.marks.append([t, "%s READY" % (pr.title as String).split(" (")[0].to_upper(), 0])
	ai.state = "%d COMPUTING" % busy if busy > 0 else "IDLE"
	if busy == 0:
		ai.note = "nothing being computed (the radar's menu on the map)"
	out.append(ai)
	# the light: the sun's height
	var lt := {key = "", name = "LIGHT", flown = false, segs = [], marks = [], note = "", state = ""}
	var c: Node = game.cockpit
	var h0: float = c.day_hour
	var before := sun_up(h0)
	lt.state = "SUN %+d°" % roundi(before)
	var step := 0.25
	var t0 := 0.0
	var t := 0.0
	while t < SPAN:
		var t1 := minf(t + step, SPAN)
		var e := sun_up(h0 + t1 / 60.0)
		var col := DAY if e > 6.0 else (DUSK if e > -6.0 else NIGHT)
		lt.segs.append([t, t1, col])
		for edge: Array in [[0.0, "SUNSET", "SUNRISE"], [-6.0, "DUSK", "DAWN"]]:
			if (before - edge[0]) * (e - edge[0]) < 0.0:
				lt.marks.append([t1, edge[1] if e < before else edge[2], 0])
		before = e
		t = t1
	if lt.marks.is_empty():
		lt.note = _next_light(h0)
	out.append(lt)
	return out


## A battery or a tank going down at a rate (% a minute): grey, then amber at the BINGO (when given, >= 0) or at a
## quarter, red at a tenth, empty; what falls beyond the axis written as the note.
func _drain(lane: Dictionary, have: float, rate: float, bingo: float, what: String) -> void:
	var at := func(pct: float) -> float: return (have - pct) / rate
	var empty: float = at.call(0.0)
	var amber: float = at.call(25.0)
	if bingo >= 0.0:
		amber = minf(amber, at.call(bingo))
	var red: float = at.call(10.0)
	var cuts := [[0.0, maxf(0.0, amber), 0], [maxf(0.0, amber), maxf(0.0, red), 1], [maxf(0.0, red), empty, 2]]
	for s: Array in cuts:
		if s[1] > s[0] and s[0] < SPAN:
			lane.segs.append([s[0], minf(s[1], SPAN), s[2]])
	var marks := []
	if bingo >= 0.0:
		marks.append([at.call(bingo), "BINGO · TURN BACK" if have > bingo else "PAST BINGO", 1 if have > bingo else 2])
	marks.append([at.call(25.0), "%s 25%%" % what, 1])
	marks.append([at.call(10.0), "%s 10%%" % what, 2])
	marks.append([empty, "EMPTY", 2])
	var beyond := ""
	for mk: Array in marks:
		if mk[0] <= SPAN and (mk[0] >= 0.0 or mk[1] == "PAST BINGO"):
			lane.marks.append([maxf(0.0, mk[0]), mk[1], mk[2]])
		elif mk[0] > SPAN and beyond == "":
			beyond = "%s in %s" % [(mk[1] as String).to_lower(), _minutes(mk[0])]
	lane.marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	lane.note = beyond


func _minutes(m: float) -> String:
	return "%d h %02d min" % [int(m / 60.0), int(fmod(m, 60.0))] if m >= 60.0 else "%d min" % ceili(m)


## The sun's height (degrees) at an hour of the day, at the scene, on the cockpit's day (its declination).
func sun_up(hour: float) -> float:
	var c: Node = game.cockpit
	var t := deg_to_rad(15.0 * (hour - 12.0))
	var lat := deg_to_rad(c.LATITUDE)
	var dec := deg_to_rad(c.sun_decl)
	return rad_to_deg(asin(sin(lat) * sin(dec) + cos(lat) * cos(dec) * cos(t)))


func _next_light(h0: float) -> String:  # the next sunset or sunrise beyond the axis, within a day
	var before := sun_up(h0)
	var m := SPAN
	while m < 24.0 * 60.0:
		var e := sun_up(h0 + m / 60.0)
		if before * e < 0.0:
			return "%s in %s" % ["sunset" if e < before else "sunrise", _minutes(m)]
		before = e
		m += 2.0
	return ""


func _level(v: Variant) -> Color:
	if v is Color:
		return v
	return [NORMAL, CAUTION, WARNING][v]


func x_at(minutes: float) -> float:     # a time on the axis as the window's x
	var x0 := PAD + LABEL_W
	return x0 + (size.x - PAD - x0) * clampf(minutes / SPAN, 0.0, 1.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var x0 := x_at(0.0)
	var x1 := x_at(SPAN)
	# the axis: a mark a minute, NOW, +5, +10, +15 and their UTC times
	var now := Time.get_unix_time_from_system()
	for k in int(SPAN) + 1:
		var x := x_at(k)
		var major := k % 5 == 0
		draw_line(Vector2(x, AXIS - (8.0 if major else 4.0)), Vector2(x, size.y - PAD), LINE if major else Color(LINE, 0.45), 1.0)
		if major:
			var clock := Time.get_time_string_from_unix_time(int(now + k * 60.0)).substr(0, 5)
			var text := "NOW  %sZ" % clock if k == 0 else "+%d  %sZ" % [k, clock]
			var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var tx := clampf(x - (0.0 if k == 0 else tw / 2.0), x0, x1 - tw)
			draw_string(font, Vector2(tx, 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK if k == 0 else DIM)
	_lane_rects.clear()
	var list := lanes()
	var lane_h := clampf((size.y - AXIS - PAD) / list.size(), 22.0, 40.0)
	var y := AXIS
	for ln in list:
		var r := Rect2(PAD, y + 1.0, size.x - 2.0 * PAD, lane_h - 2.0)
		_lane_rects.append({key = ln.key, rect = r})
		draw_rect(Rect2(r.position, Vector2(LABEL_W - 6.0, r.size.y)), LANE)
		if ln.flown:
			draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), SELECTED)
		var cy := r.position.y + r.size.y / 2.0
		draw_string(font, Vector2(r.position.x + 9.0, cy - 1.0), ln.name, HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 16.0, 11, INK)
		draw_string(font, Vector2(r.position.x + 9.0, cy + 11.0), ln.state, HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 16.0, 9,
				SELECTED if ln.flown else DIM)
		draw_line(Vector2(x0, r.end.y), Vector2(x1, r.end.y), Color(LINE, 0.6), 1.0)
		for s: Array in ln.segs:
			draw_rect(Rect2(x_at(s[0]), cy - 4.0, maxf(1.0, x_at(s[1]) - x_at(s[0])), 8.0), _level(s[2]))
		var used_to := -INF             # (labels not over one another: a later one dropped to its mark alone)
		for mk: Array in ln.marks:
			var x := x_at(mk[0])
			var col := _level(mk[2]) if mk[2] > 0 else INK
			var dia := PackedVector2Array([Vector2(x, cy - 6.0), Vector2(x + 5.0, cy), Vector2(x, cy + 6.0), Vector2(x - 5.0, cy)])
			draw_colored_polygon(dia, col)
			var tw := font.get_string_size(mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var tx := minf(x + 8.0, x1 - tw)
			if tx > used_to + 6.0:
				draw_string(font, Vector2(tx, cy - 7.0), mk[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
				used_to = tx + tw
		if ln.note != "":
			var nw := font.get_string_size(ln.note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var last := 0.0
			for s: Array in ln.segs:
				last = maxf(last, s[1])
			var nx := x1 - nw if last > 0.0 else x0 + 6.0
			draw_string(font, Vector2(nx, cy + 14.0 if last > 0.0 else cy + 4.0), ln.note + (" ›" if last > 0.0 else ""),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
		y += lane_h
	draw_line(Vector2(x0, AXIS - 8.0), Vector2(x0, size.y - PAD), SELECTED, 1.0)     # (now)


func lane_at(p: Vector2) -> String:
	for l in _lane_rects:
		if (l.rect as Rect2).has_point(p):
			return l.key
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var key := lane_at(e.position)
		if key != "":
			game.fleet.show_on_map(key)
			accept_event()
