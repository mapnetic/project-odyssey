extends RefCounted
## A trial of the fleet's window (fleet.gd), by a mouse that is not there: its place on the desk, the cards (the
## Mother's, the two quadcopters', the four places not aboard yet), LAUNCH and RECOVER on the quadcopter's card, a
## click on a card putting the map on that drone, a battery low turning its card amber, a quadcopter lost, its
## spare next. It prints the lines, then quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]

var bad := 0
var game: Node
var f: Control
var frames := 0
var out := ""


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func click(local: Vector2) -> void:     # a press and a release on the fleet's window, at its own point
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = (f.global_position + local) * game.ui_scale
		e.global_position = e.position
		game.get_viewport().push_input(e)


func card(key: String) -> Dictionary:
	for c in f.cards:
		if c.key == key:
			return c
	return {}


func info(key: String) -> Dictionary:
	for v in f.vehicles():
		if v.key == key:
			return v
	return {}


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func shot(name: String) -> void:
	if out != "":
		game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if f != null:
		f.queue_redraw()                # (its cards as they are now, drawn by the next frame: the buttons where they are)
	match frames:
		3:
			f = game.fleet
			print("the fleet's window (%s)" % Rect2(game.fleet_win.position, game.fleet_win.size))
			var r: Dictionary = game.desk.standard_rects()
			says("on the desk under the camera's window, as wide",
					game.fleet_win.visible and game.fleet_win.position.distance_to(r.fleet.position) < 1.0
					and game.fleet_win.size.distance_to(r.fleet.size) < 1.0
					and game.fleet_win.position.y > game.cockpit.position.y + game.cockpit.size.y
					and is_equal_approx(game.fleet_win.size.x, game.cockpit.size.x))
			game._reset(false)          # (on the strip: a quadcopter set down beside it, taken back at once)
		6:
			var keys: Array = f.cards.map(func(c: Dictionary) -> String: return c.key)
			says("seven cards: the Mother, two quadcopters, two aeroplanes' places, two rovers'",
					keys == ["mother", "quad1", "quad2", "wing-1", "wing-2", "bot1", "rover-2"], str(keys))
			var m := info("mother")
			says("the Mother's: in control, on the strip, her fuel and the satellite's link", m.flown and m.mode == "ON THE STRIP"
					and m.bars.size() == 2 and m.bars[1][2] == "SATCOM", "%s, %s" % [m.mode, str(m.bars)])
			var q := info("quad1")
			says("QUAD-1 aboard, ready, LAUNCH on its card; QUAD-2 the spare", q.mode == "DOCKED · READY"
					and q.button == "LAUNCH" and info("quad2").mode == "DOCKED · READY" and info("quad2").button == "",
					"%s / %s" % [q.mode, info("quad2").mode])
			says("WING-1 aboard, ready, LAUNCH on its card", info("wing-1").live and info("wing-1").mode == "DOCKED · READY"
					and info("wing-1").button == "LAUNCH", info("wing-1").mode)
			says("the places not aboard dim, no button", not info("wing-2").live and not info("rover-2").live)
			shot("fleet_1_strip")
			click((card("quad1").button as Rect2).get_center())
		8:
			var q := info("quad1")
			says("LAUNCH: it is out, flown, in control; RECOVER on its card", game.quad_out and game.glider == game.quad
					and q.flown and q.mode == "LANDED" and q.button == "RECOVER", q.mode)
			says("the Mother's card: not in control any more", not info("mother").flown)
			says("its battery and its link on the card", q.bars.size() == 2 and q.bars[0][0] == "BATT"
					and q.bars[1][0] == "LINK" and q.bars[1][1] > 0.5, str(q.bars))
			game.quad.fuel = 20.0
			game._set_mouse_flight(false)   # (flown by the mouse the pointer is held: V lets it go, for the cards)
		10:
			var q := info("quad1")
			says("its battery at 20%: its card amber (a caution)", q.level == 1 and q.bars[0][3] == 1, str(q.bars[0]))
			game.quad.fuel = 6.0
		12:
			var q := info("quad1")
			says("at 6%: red (a warning)", q.level == 2, str(q.bars[0]))
			game.quad.fuel = 80.0
			game.quad.x += 6000.0       # (the map on the Mother, then on it: far apart)
			game.quad.y += 3000.0
			click(card("mother").rect.position + Vector2(40.0, 10.0))
		14:
			var m: Control = game.rts_map
			var p: Object = game.plane
			var on: Vector2 = m.view_o + m.map_px(p.x, p.y, p.z) * m.view_s
			says("a click on the Mother's card: the map on her, not following", not m.follow
					and on.distance_to(m.size / 2.0) < 40.0, "%s of %s" % [on, m.size])
			click(card("quad1").rect.position + Vector2(40.0, 10.0))
		16:
			var m: Control = game.rts_map
			says("on the card of the one flown: following it again", m.follow)
			game.quad.x -= 6000.0
			game.quad.y -= 3000.0
			click((card("quad1").button as Rect2).get_center())
		18:
			says("RECOVER beside the Mother: aboard again, the Mother in control", not game.quad_out
					and game.glider == game.plane and info("mother").flown and info("quad1").mode.begins_with("DOCKED"),
					info("quad1").mode)
			game._launch_quad()
			game._lose_quad("broken on a crest")
			game._set_mouse_flight(false)
		20:
			var q1 := info("quad1")
			var q2 := info("quad2")
			says("a quadcopter lost: its card red, why it was lost on it", q1.mode == "LOST" and q1.level == 2
					and q1.rows[0][1] == "BROKEN ON A CREST", str(q1.rows))
			says("QUAD-2 the one in use now, charged, LAUNCH on its card", q2.button == "LAUNCH" and q2.bars[0][1] > 0.99,
					"%s, %s" % [q2.mode, str(q2.bars)])
			click((card("quad2").button as Rect2).get_center())
		22:
			says("LAUNCH: QUAD-2 out, in control, the camera's and the panel's windows named for it", game.quad_out
					and info("quad2").flown and game.cockpit.quad_name == "QUAD-2" and game.flight_win.source == "QUAD-2",
					"%s %s %s %s" % [game.quad_out, info("quad2").flown, game.cockpit.quad_name, game.flight_win.source])
			game._set_mouse_flight(false)
			says("the line on top: 2 of 7 in service, 1 out, 1 lost", game.quads_lost.size() == 1)
		24:
			shot("fleet_2_lost")
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad > 0 else 0)
	return frames >= 3
