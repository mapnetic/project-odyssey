extends RefCounted
## A trial of the alerts' window (alerts.gd), by a mouse that is not there: its place under the fleet's cards, a
## quadcopter launched (an advisory), its battery low (a caution), then critical (a warning), cleared when charged
## again; its link lost behind a crest and far away; a click acknowledging an alert, ACK ALL, one acknowledged putting
## the map on its drone; a quadcopter lost; the Mother's fuel; the newest first. It prints the lines, then quits.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]

var bad := 0
var game: Node
var al: Control
var frames := 0
var out := ""


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func click(local: Vector2) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = (al.global_position + local) * game.ui_scale
		e.global_position = e.position
		game.get_viewport().push_input(e)


func newest() -> Dictionary:
	return al.list[0] if not al.list.is_empty() else {}


func texts() -> String:
	return str(al.list.map(func(a: Dictionary) -> String: return "%s %s%s" % [a.who, a.text,
			" (active)" if a.active else ""]))


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if al != null:
		al.check()
		al.queue_redraw()
	match frames:
		3:
			al = game.alerts
			var r: Dictionary = game.desk.standard_rects()
			var w: Control = game.alerts_win
			print("the alerts' window (%s)" % Rect2(w.position, w.size))
			says("on the desk under the fleet's window, as wide", w.visible and w.position.distance_to(r.alerts.position) < 1.0
					and w.position.y > game.fleet_win.position.y + game.fleet_win.size.y
					and is_equal_approx(w.size.x, game.fleet_win.size.x) and w.size.y >= 120.0, str(r.alerts))
			game._reset(false)
		5:
			says("at the start: none", al.list.is_empty(), texts())
			game._launch_quad()
			game._set_mouse_flight(false)
		7:
			var a := newest()
			says("a quadcopter launched: an advisory, acknowledged by itself", a.get("level") == 0 and a.acked
					and a.who == "QUAD-1" and (a.text as String).begins_with("LAUNCHED"), texts())
			game.quad.fuel = 20.0
		9:
			var a := newest()
			says("its battery at 20%: a caution, not acknowledged, active", a.level == 1 and not a.acked and a.active
					and a.text == "BATTERY LOW · 20%", texts())
			says("the window's title: 1 unacknowledged", game.alerts_win.source == "1 UNACKNOWLEDGED", game.alerts_win.source)
			game.quad.fuel = 19.0
		11:
			says("its numbers kept up to date, no new alert", al.list.size() == 2 and newest().text == "BATTERY LOW · 19%", texts())
			game.quad.fuel = 8.0
		13:
			var a := newest()
			says("at 8%: a warning; the caution cleared", a.level == 2 and a.text.begins_with("BATTERY CRITICAL")
					and not al.list[1].active, texts())
			click(al._rows[0].get_center())
		15:
			says("a click on it: acknowledged, still active", newest().acked and newest().active)
			game.quad.fuel = 90.0
		17:
			says("charged again: the warning cleared", not newest().active and al.active_count() == 0, texts())
			game.quad.x += 30000.0      # (far beyond the radio's reach)
		19:
			var a := newest()
			says("30 km away: the link lost, a warning, the distance its cause", a.level == 2
					and a.text.begins_with("LINK LOST") and a.text.ends_with("APART"), texts())
			says("ACK ALL shown", al._ack_all.has_area())
			click(al._ack_all.get_center())
		21:
			says("ACK ALL: every one acknowledged", al.unacked() == 0 and not al._ack_all.has_area()
					and game.alerts_win.source == "ALL ACKNOWLEDGED", game.alerts_win.source)
			var m: Control = game.rts_map
			m.set_follow(false)
			m.centre_on(Vector2.ZERO)
			click(al._rows[0].get_center())
		23:
			var m: Control = game.rts_map
			var q: Object = game.quad
			var on: Vector2 = m.view_o + m.map_px(q.x, q.y, q.z) * m.view_s
			says("a click on one acknowledged: the map on its drone (the one flown: following it)", m.follow, str(on))
			game.quad.x -= 30000.0
			game._lose_quad("broken on a crest")
		25:
			var a := newest()
			says("a quadcopter lost: a warning with why, its other alerts cleared", a.level == 2 and a.who == "QUAD-1"
					and a.text == "LOST · BROKEN ON A CREST" and al.active_count() == 0, texts())
			game.plane.fuel = 1.5
		27:
			var a := newest()
			says("the Mother's fuel at 1.5 L: a warning", a.level == 2 and a.who == "MOTHER"
					and a.text.begins_with("FUEL CRITICAL"), texts())
			says("the newest first", al.list.size() >= 6 and al.list[al.list.size() - 1].text.begins_with("LAUNCHED"), texts())
			game.plane.fuel = 20.0
		29:
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("alerts_1.png"))
			game._reset(false)
		31:
			says("R: back to the start, the list empty", al.list.is_empty(), texts())
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad > 0 else 0)
	return frames >= 3
