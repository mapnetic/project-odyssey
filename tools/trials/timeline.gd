extends RefCounted
## A trial of the timeline's window (timeline.gd): its place under the map; on the strip its lanes (the Mother's
## engine off, the quadcopter charged, nothing computing); the light near sunset (SUNSET, DUSK on the axis); a
## quadcopter out: its BINGO, a quarter, a tenth, empty, in that order, grey then amber then red; high under the
## Mother: past its BINGO (red), the alert raised; the Mother under power: her fuel's minutes; an AI product
## computing: READY on its lane (with --harta); a click on a lane: the map on its drone. It prints the lines, then
## quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--harta <folder>] [--out <folder>]

var bad := 0
var game: Node
var tl: Control
var frames := 0
var out := ""


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func lane(name: String) -> Dictionary:
	for l in tl.lanes():
		if l.name == name:
			return l
	return {}


func marks(l: Dictionary) -> Array:
	return l.marks.map(func(m: Array) -> String: return "%s@%.1f" % [m[1], m[0]])


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if tl != null:
		tl.queue_redraw()
	match frames:
		3:
			tl = game.timeline
			var w: Control = game.timeline_win
			var r: Dictionary = game.desk.standard_rects()
			print("the timeline's window (%s)" % Rect2(w.position, w.size))
			says("under the map's window, as wide", w.visible and w.position.distance_to(r.timeline.position) < 1.0
					and w.position.y > game.map_win.position.y + game.map_win.size.y
					and absf(w.size.x - game.map_win.size.x) < 1.0, str(Rect2(w.position, w.size)))
			game._reset(false)
		5:
			var names: Array = tl.lanes().map(func(l: Dictionary) -> String: return l.name)
			says("four lanes: the Mother, the quadcopter, the AI's products, the light", names == ["MOTHER", "QUAD-1",
					"AI PRODUCTS", "LIGHT"], str(names))
			var m := lane("MOTHER")
			says("on the strip: the Mother's engine off, her lane empty, why written", m.segs.is_empty()
					and m.note == "engine off: no fuel used" and m.flown, m.note)
			says("the quadcopter aboard, charged", lane("QUAD-1").note == "charged: ready to launch", lane("QUAD-1").note)
			game.cockpit.day_hour = 17.3    # (some 9 minutes before sunset, mid October)
		7:
			var l := lane("LIGHT")
			var mk := marks(l)
			var cols: Array = l.segs.map(func(s: Array) -> Variant: return s[2])
			says("near sunset: SUNSET on the axis, the low light drawn as dusk", mk.size() == 1
					and mk[0].begins_with("SUNSET") and cols[cols.size() - 1] == tl.DUSK, str(mk))
			game.cockpit.day_hour = 10.0
		9:
			says("mid morning: the next sunset written at the end", lane("LIGHT").marks.is_empty()
					and lane("LIGHT").note.begins_with("sunset in 7 h"), lane("LIGHT").note)
			game._launch_quad()
			game._set_mouse_flight(false)
			var q: Object = game.quad
			q.state = 1                 # (in the air, flying full ahead beside the Mother, 60% left)
			q.falling = false
			q.z = game.plane.z - 100.0
			q.v = 18.0
			q.fuel = 60.0
		11:
			var l := lane("QUAD-1")
			var mk := marks(l)
			var at: Array = l.marks.map(func(m: Array) -> float: return m[0])
			says("out, beside the Mother at 60%, full ahead: 25%, its BINGO (near: just over a tenth), 10%, EMPTY in 11 min",
					mk.size() == 4 and mk[0].begins_with("BATT 25%") and mk[1].begins_with("BINGO")
					and mk[2].begins_with("BATT 10%") and mk[3].begins_with("EMPTY") and at[0] < at[1] and at[1] < at[2]
					and absf(at[3] - 60.0 / (100.0 / 25.0 * 1.33)) < 0.1, str(mk))
			var levels: Array = l.segs.map(func(s: Array) -> Variant: return s[2])
			says("its bar grey, amber from 25%, red from 10%", levels == [0, 1, 2], str(l.segs))
			game.quad.z = game.plane.z - 4000.0     # (4 km under her: 13 minutes' climb back)
			game.quad.fuel = 50.0
			game.alerts.check()
		13:
			var l := lane("QUAD-1")
			says("4 km under the Mother at 50%%: past its BINGO (%d%% needed), red" % roundi(game.quad_bingo()),
					l.marks[0][1] == "PAST BINGO" and l.marks[0][2] == 2 and l.segs[0][2] == 1, str(marks(l)))
			var a: Dictionary = {}          # (raised with others in the same look, perhaps: found in the list)
			for x: Dictionary in game.alerts.list:
				if (x.text as String).begins_with("BINGO · TURN BACK"):
					a = x
			says("and the alert: BINGO, turn back", not a.is_empty() and a.level == 1 and a.active, a.get("text", "none"))
			game.plane.throttle = 0.5
		15:
			var m := lane("MOTHER")
			says("the Mother at half throttle: her fuel's marks, empty in 2 hours written at the end",
					m.marks.is_empty() and m.segs.size() == 1 and m.note.begins_with("fuel 25% in 1 h"), m.note)
			var ai: Variant = game.rts_map.ai
			if ai != null and not ai.products.is_empty() and ai.products[0].ok:
				ai.compute(ai.products[0])
		17:
			var ai: Variant = game.rts_map.ai
			if ai != null and not ai.products.is_empty() and ai.products[0].ok:
				var l := lane("AI PRODUCTS")
				says("an AI product computing: READY on its lane", l.state == "1 COMPUTING" and marks(l).size() == 1
						and marks(l)[0].contains("READY"), str(marks(l)))
			else:
				print("  (no radar: the AI's lane not tried; run it with --harta)")
			var mp: Control = game.rts_map
			mp.set_follow(false)
			var r: Rect2 = tl._lane_rects[1].rect
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = (tl.global_position + r.position + Vector2(20.0, 10.0)) * game.ui_scale
			e.global_position = e.position
			game.get_viewport().push_input(e)
			e = e.duplicate()
			e.pressed = false
			game.get_viewport().push_input(e)
		19:
			says("a click on the quadcopter's lane (it flown): the map following it", game.rts_map.follow)
			game.quad.z = game.plane.z - 1500.0
			game.quad.fuel = 70.0
			game.cockpit.day_hour = 17.3
		21:
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("timeline_1.png"))
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad > 0 else 0)
	return frames >= 3
