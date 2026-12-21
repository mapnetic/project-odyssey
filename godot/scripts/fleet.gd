extends Control
## The fleet's window (Adrian, 14 Dec 2026: "make the cards for each drone"; docs/ground_station/GROUND_STATION.md,
## point 4): one card per drone, as the multi-vehicle stations show them: its name and kind, its mode, how high, how
## fast, where it heads, its battery or fuel and how long it lasts, its link. Grey while all is well; amber a caution,
## red a warning (ISA-101). The one in control marked by a blue edge. The Mother's card, then the six places of her
## fleet (2 + 2 + 2, DESIGN.md): the two quadcopters, the aeroplanes' and the rovers' places dim (not aboard yet).
## A click on a card: the map on that drone (on the one flown: following it again). LAUNCH and RECOVER: D's.

const Glider := preload("res://scripts/glider.gd")

const PAD := 8.0
const CARD := 86.0                      # px: a live card's height
const SLOT := 26.0                      # px: an empty place's
const LOST := 50.0                      # px: a lost one's (its name, why)
const GAP := 6.0
const BUTTON := Vector2(74.0, 20.0)
const CARD_BACK := Color("1c1f24")
const CARD_HOVER := Color("23272d")
const LINE := Color("30343b")
const INK := Color("d9dce0")
const DIM := Color("8a919b")
const FAINT := Color("50565f")
const SELECTED := Color("4ea3e0")
const CAUTION := Color("e8b13a")
const WARNING := Color("e0524a")
const BAR_FILL := Color("8a919b")

var game: Node                          # main.gd
var font: Font
var cards: Array[Dictionary] = []       # as last drawn: {key, rect, button: Rect2, act: Callable}
var _hover := -1
var _tick := 0.0


func _init(a_game: Node, a_font: Font) -> void:
	game = a_game
	font = a_font
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_tick += delta
	if _tick >= 0.2 and is_visible_in_tree():   # (5 times a second: numbers, cheap)
		_tick = 0.0
		queue_redraw()


## What each card says, as it is now: {key, name, kind, mode, live, flown, at: Vector3 or null, rows: [[label,
## value, level]], bars: [[label, share, text, level]], button, act}. level: 0 normal, 1 caution, 2 warning.
func vehicles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Glider = game.plane
	var q: Glider = game.quad
	# the Mother
	var m_mode := "MANUAL"
	var m_level := 0
	if p.state == Glider.CRASHED:
		m_mode = "LOST"
		m_level = 2
	elif p.state == Glider.GROUND:
		m_mode = "ON THE STRIP"
	elif p.goto != null:                # (sent by a click on the map: circling over it)
		m_mode = "AUTO · TO TARGET"
	elif game.recovering:
		m_mode = "AUTO · RECOVERY ↓ %d m" % roundi(game.recovery_z())
	elif game.quad_out:
		m_mode = "AUTO · ORBIT"
	var rate: float = p.power() * p.FUEL_L / p.FUEL_FULL_MIN        # L a minute, as it flies now
	var share: float = p.fuel_share()
	out.append({key = "mother", name = "MOTHER", kind = "SOLAR GLIDER", mode = m_mode, level = m_level, live = true,
			flown = game.glider == p, at = Vector3(p.x, p.y, p.z),
			rows = _flight_rows(p),
			bars = [["FUEL", share, "%.1f L · %s" % [p.fuel, _lasts(p.fuel / rate) if rate > 0.001 else "gliding"],
					_low(share)], ["LINK", 1.0, "SATCOM", 0]],
			button = "", act = Callable()})
	# the quadcopters: lost ones first, the one in use, then the spare
	var lost: Array = game.quads_lost
	for k in game.QUADS:
		var c := {key = "quad%d" % (k + 1), name = "QUAD-%d" % (k + 1), kind = "QUADCOPTER", live = true,
				flown = false, at = null, rows = [], bars = [], button = "", act = Callable(), level = 0}
		if k < lost.size():
			c.mode = "LOST"
			c.level = 2
			c.rows = [["", (lost[k] as String).to_upper(), 2]]
		elif k == lost.size():          # the one in use (out, or aboard charging)
			var b: float = q.fuel_share()
			if game.quad_out:
				c.flown = game.glider == q
				c.at = Vector3(q.x, q.y, q.z)
				c.mode = "DROPPING" if q.falling else ("LANDED" if q.state == Glider.GROUND else
						("AUTO · TO TARGET" if q.goto != null else "MANUAL") + (" · SPRINT" if q.sprint else " · SURVEY"))
				c.rows = _flight_rows(q)
				var d: float = q.draining()
				var link: float = game.link()
				c.bars = [["BATT", b, "%d%% · %s" % [roundi(q.fuel), _lasts(q.fuel / d) if d > 0.001 else "idle"], _low(b)],
						["LINK", link, "%d%% · %s from MOTHER" % [roundi(link * 100.0), game._far(
						Vector2(q.x - p.x, q.y - p.y).length())], 2 if link < 0.15 else (1 if link < 0.5 else 0)]]
				c.button = "CANCEL" if game.recovering else "RECOVER"
				c.act = game._dock_quad         # (D's: taken aboard when near; else the Mother comes down to it; called off)
				if game.recovering:
					c.mode = "RECOVERY"
			else:
				c.mode = "DOCKED · READY" if q.fuel >= 99.5 else "DOCKED · CHARGING"
				c.rows = [["", "ABOARD THE MOTHER", 0]]
				c.bars = [["BATT", b, "%d%%%s" % [roundi(q.fuel), "" if q.fuel >= 99.5 else
						" · full in %s" % _lasts((100.0 - q.fuel) / game.CHARGE)], _low(b) if b < 0.1 else 0]]
				c.button = "LAUNCH"
				c.act = game._launch_quad
				c.level = 0
			c.level = maxi(c.level, _worst(c.bars))
		else:                           # the spare: aboard, charged
			c.mode = "DOCKED · READY"
			c.rows = [["", "ABOARD THE MOTHER · SPARE", 0]]
			c.bars = [["BATT", 1.0, "100%", 0]]
		out.append(c)
	# WING-1, the fast fixed-wing drone (Adrian, 21 Dec 2026): aboard, LAUNCH drops it (J); out, RECOVER (J again)
	var wg: Glider = game.wing
	var wc := {key = "wing-1", name = "WING-1", kind = "FIXED-WING", live = true, flown = false, at = null, rows = [],
			bars = [["BATT", 1.0, "100%", 0]], button = "", act = Callable(), level = 0}
	if game.wing_out:
		wc.flown = game.glider == wg
		wc.at = Vector3(wg.x, wg.y, wg.z)
		wc.mode = "MANUAL" if wc.flown else "AUTO · LOITER"
		wc.rows = _flight_rows(wg)
		wc.button = "RECOVER"
		wc.act = game.recover_wing
	else:
		wc.mode = "DOCKED · READY"
		wc.rows = [["", "ABOARD THE MOTHER", 0]]
		wc.button = "LAUNCH"
		wc.act = game.launch_wing
	out.append(wc)
	out.append({key = "wing-2", name = "WING-2", kind = "FIXED-WING", mode = "NOT ABOARD", live = false})
	# BOT-1, the walking robot (Adrian, 18 Dec 2026), in ROVER-1's place: aboard, DEPLOY sets it down under her
	var r: Glider = game.robot
	var bot := {key = "bot1", name = "BOT-1", kind = "BIPED ROBOT", live = true, flown = false, at = null, rows = [],
			bars = [["BATT", r.fuel_share(), "%d%%" % roundi(r.fuel), 0]], button = "", act = Callable(), level = 0}
	if game.bot_out:
		bot.flown = game.glider == r
		bot.at = Vector3(r.x, r.y, r.z)
		bot.mode = ("RUNNING" if r.v > 2.5 else "WALKING") if r.v > 0.2 else "STANDING"
		bot.rows = [["ALT", "%d m" % roundi(r.z), 0], ["GS", "%.1f km/h" % (r.v * 3.6), 0],
				["HDG", "%03d°" % (roundi(fposmod(rad_to_deg(r.hdg), 360.0)) % 360), 0]]
		bot.button = "RECOVER"
		bot.act = game.recover_robot
	else:
		bot.mode = "ABOARD · READY"
		bot.rows = [["", "ABOARD THE MOTHER", 0]]
		bot.button = "DEPLOY"
		bot.act = game.deploy_robot
	out.append(bot)
	out.append({key = "rover-2", name = "ROVER-2", kind = "GROUND ROVER", mode = "NOT ABOARD", live = false})
	return out


func _flight_rows(g: Glider) -> Array:
	return [["ALT", "%d m" % roundi(g.z), 0], ["AGL", "%d m" % roundi(g.agl()), 1 if g.state == Glider.AIR and
			g.agl() < 30.0 else 0], ["GS", "%d km/h" % roundi(g.v * 3.6), 0],
			["HDG", "%03d°" % (roundi(fposmod(rad_to_deg(g.hdg), 360.0)) % 360), 0],
			["VS", "%+.1f m/s" % (g.vz if absf(g.vz) >= 0.05 else 0.0), 0]]


func _low(share: float) -> int:         # a battery or a tank: amber under a quarter, red under a tenth
	return 2 if share < 0.1 else (1 if share < 0.25 else 0)


func _worst(bars: Array) -> int:
	var w := 0
	for b: Array in bars:
		w = maxi(w, b[3])
	return w


func _lasts(minutes: float) -> String:
	if minutes >= 600.0:
		return "%d h" % roundi(minutes / 60.0)
	if minutes >= 60.0:
		return "%d h %02d min" % [int(minutes / 60.0), int(fmod(minutes, 60.0))]
	return "%d min" % ceili(minutes)


func _level_ink(level: int) -> Color:
	return [INK, CAUTION, WARNING][level]


func _draw() -> void:
	var list := vehicles()
	cards.clear()
	var w := size.x
	var live := 0
	var out_n := 0
	for v in list:
		if v.live and v.mode != "LOST":
			live += 1
			if v.key != "mother" and v.at != null:
				out_n += 1
	draw_rect(Rect2(Vector2.ZERO, size), Color("17191d"))
	var y := PAD + 4.0
	draw_string(font, Vector2(PAD, y + 8.0), "%d OF 7 IN SERVICE · %d OUT · %d LOST" % [live, out_n, game.quads_lost.size()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	y += 22.0
	for v in list:
		var h := SLOT if not v.live else (LOST if v.mode == "LOST" else CARD)
		var r := Rect2(PAD, y, w - 2.0 * PAD, h)
		var card := {key = v.key, rect = r, button = Rect2(), act = Callable(), at = v.get("at")}
		if v.live:
			_draw_card(v, r, card)
		else:
			draw_rect(r, LINE, false, 1.0)
			draw_string(font, r.position + Vector2(10.0, 17.0), v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FAINT)
			draw_string(font, r.position + Vector2(80.0, 17.0), v.kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FAINT)
			_right(v.mode, Vector2(r.end.x - 10.0, r.position.y + 17.0), 10, FAINT)
		cards.append(card)
		y += h + GAP


func _right(text: String, at: Vector2, px: int, col: Color) -> void:   # text ending at a point
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(at.x - tw, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw_card(v: Dictionary, r: Rect2, card: Dictionary) -> void:
	var k := cards.size()
	draw_rect(r, CARD_HOVER if k == _hover else CARD_BACK)
	var edge := SELECTED if v.flown else (WARNING if v.level == 2 else (CAUTION if v.level == 1 else LINE))
	draw_rect(r, LINE, false, 1.0)
	draw_rect(Rect2(r.position, Vector2(3.0, r.size.y)), edge)
	var x := r.position.x + 12.0
	var y := r.position.y + 17.0
	# the first line: the name, its kind; the mode on the right (and who has it)
	draw_rect(Rect2(x, y - 9.0, 8.0, 8.0), _level_ink(v.level) if v.level > 0 else (SELECTED if v.flown else DIM))
	draw_string(font, Vector2(x + 14.0, y), v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	var nw := font.get_string_size(v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(x + 22.0 + nw, y), v.kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
	var mode: String = v.mode + ("  ·  IN CONTROL" if v.flown else "")
	_right(mode, Vector2(r.end.x - 10.0, y), 11, WARNING if v.mode == "LOST" else (SELECTED if v.flown else INK))
	# the second line: the numbers
	y += 22.0
	var cx := x
	for row: Array in v.rows:
		if row[0] != "":
			draw_string(font, Vector2(cx, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
			cx += font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 5.0
		draw_string(font, Vector2(cx, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, r.end.x - 10.0 - cx, 12, _level_ink(row[2]))
		cx += font.get_string_size(row[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
	# the bars: battery or fuel, link
	y += 14.0
	var bx := x
	var room := r.end.x - 10.0 - x - (BUTTON.x + 10.0 if v.button != "" else 0.0)
	var n_bars: int = v.bars.size()
	var bw: float = (room - 12.0 * (n_bars - 1)) / maxf(1.0, n_bars)
	for b: Array in v.bars:
		var col := _level_ink(b[3]) if b[3] > 0 else BAR_FILL
		draw_string(font, Vector2(bx, y + 10.0), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
		var tx: float = bx + 34.0
		draw_rect(Rect2(tx, y + 3.0, bw - 34.0, 6.0), Color("2a2e34"))
		draw_rect(Rect2(tx, y + 3.0, (bw - 34.0) * clampf(b[1], 0.0, 1.0), 6.0), col)
		draw_string(font, Vector2(tx, y + 24.0), b[2], HORIZONTAL_ALIGNMENT_LEFT, bw - 34.0, 11, _level_ink(b[3]))
		bx += bw + 12.0
	if v.button != "":
		var br := Rect2(Vector2(r.end.x - 10.0 - BUTTON.x, r.end.y - 8.0 - BUTTON.y), BUTTON)
		draw_rect(br, Color("2a2e34"))
		draw_rect(br, Color("4a5059"), false, 1.0)
		var tw := font.get_string_size(v.button, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, br.position + Vector2((BUTTON.x - tw) / 2.0, 14.0), v.button, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
		card.button = br
		card.act = v.act


func card_at(p: Vector2) -> int:
	for k in cards.size():
		if (cards[k].rect as Rect2).has_point(p):
			return k
	return -1


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var k := card_at(e.position)
		if k != _hover:
			_hover = k
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var k := card_at(e.position)
		if k < 0:
			return
		accept_event()
		var c: Dictionary = cards[k]
		if (c.button as Rect2).has_point(e.position):
			(c.act as Callable).call()
		else:
			show_on_map(c.key)
		queue_redraw()


## The map on a drone: on the one flown, following it again; on another, centred on it (not following).
func show_on_map(key: String) -> void:
	for v in vehicles():
		if v.key != key or not v.live or v.get("at") == null:
			continue
		var m: Control = game.rts_map
		if v.flown:
			m.set_follow(true)
		else:
			m.set_follow(false)
			var at: Vector3 = v.at
			m.centre_on(m.map_px(at.x, at.y, at.z))
		return


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover >= 0:
		_hover = -1
		queue_redraw()
