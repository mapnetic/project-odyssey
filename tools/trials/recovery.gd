extends RefCounted
## A trial of the recovery (Adrian, 14 Dec 2026: "make the mother come down after the quad at the recovery"): a
## quadcopter hovering 2 km under the Mother; RECOVER on its card: she comes down to meet it (circling it, her
## airbrakes out), the card, the alerts and the timeline saying so; how fast she comes down (main.gd's RECOVER_SINK);
## taken aboard by itself once they meet. Then with a floor over the fog under her: she stops at it, the quadcopter
## climbs the rest; D calls a recovery off, she climbs back. Its BINGO with the Mother coming down: lower.
## It prints the lines, then quits (exit code 1 when something is off).
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]

var bad := 0
var game: Node
var frames := 0
var out := ""


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func out_under(by: float) -> void:      # a quadcopter out, hovering so far under the Mother
	var p: Object = game.plane
	if not game.quad_out:
		game._launch_quad()
		game._set_mouse_flight(false)
	var q: Object = game.quad
	q.state = 1
	q.falling = false
	q.v = 0.0
	q.x = p.x + 100.0
	q.y = p.y
	q.z = p.z - by
	q.fuel = 90.0


func fly(seconds: float) -> float:      # the Mother on her own (the quadcopter still): the seconds till it is aboard
	var t := 0.0
	while t < seconds:
		game.tend(0.02)
		t += 0.02
		if not game.quad_out:
			return t
	return -1.0


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	match frames:
		3:
			game._reset(true)
			var p: Object = game.plane
			p.z = game.scene.ground_at(p.x, p.y) + 3200.0
			out_under(2000.0)
			game.alerts.check()
			var near: float = game.quad_bingo()
			says("its BINGO with the Mother coming down: lower than its climbing all the way (%.0f%%)" % near,
					near < 10.0 + 2000.0 / 5.0 / 60.0 * 100.0 / 25.0 * 1.33 - 5.0)
			game.fleet.queue_redraw()
		5:
			var c: Dictionary = {}
			for k in game.fleet.cards:
				if k.key == "quad1":
					c = k
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = true
			e.position = (game.fleet.global_position + (c.button as Rect2).get_center()) * game.ui_scale
			e.global_position = e.position
			game.get_viewport().push_input(e)
			e = e.duplicate()
			e.pressed = false
			game.get_viewport().push_input(e)
		7:
			game.alerts.check()
			says("RECOVER on its card, 2 km apart: a recovery, not 'too far'", game.recovering and game.quad_out)
			var mother: Dictionary = game.fleet.vehicles()[0]
			says("the Mother's card: AUTO · RECOVERY, down to %d m" % roundi(game.recovery_z()),
					(mother.mode as String).begins_with("AUTO · RECOVERY"), mother.mode)
			says("the quadcopter's: CANCEL on it", game.fleet.vehicles()[1].button == "CANCEL")
			says("an advisory in the alerts", (game.alerts.list[0].text as String).begins_with("RECOVERY · COMING DOWN"),
					game.alerts.list[0].text)
			var lane: Dictionary = game.timeline.lanes()[0]
			says("the timeline: the Mother's lane, when they meet", lane.state == "RECOVERY" and not lane.marks.is_empty()
					and (lane.marks[0][1] as String).begins_with("MEETS QUAD-1"), str(lane.marks))
			var p: Object = game.plane
			var z0: float = p.z
			var want: float = game.meet_s()
			var took := fly(900.0)
			var sink: float = (z0 - p.z) / took if took > 0.0 else 0.0
			print("    she came down %d m in %d s (%.1f m/s); the timeline said %d s" % [roundi(z0 - p.z), roundi(took), sink, roundi(want)])
			says("met and taken aboard by itself", took > 0.0 and not game.quad_out and not game.recovering
					and game.glider == p, "%d s" % roundi(took))
			says("she came down about as fast as RECOVER_SINK (%.0f m/s)" % game.RECOVER_SINK, absf(sink - game.RECOVER_SINK) < 1.5,
					"%.1f m/s" % sink)
			says("never lost, still flying", p.state == 1)
			# again, with a floor over the fog 1 km over the quadcopter
			out_under(2000.0)
			var floor_z: float = game.quad.z + 1000.0
			p.floor_at = func(_x: float, _y: float) -> float: return floor_z - p.FLOOR_OVER
			game._dock_quad()
			says("with a floor 1 km over it: she comes down to it, no lower", is_equal_approx(game.recovery_z(), floor_z),
					"%d m, the floor %d m" % [roundi(game.recovery_z()), roundi(floor_z)])
			fly(500.0)
			says("still out after 500 s: she waits at her floor", game.quad_out and absf(p.z - floor_z) < 40.0,
					"%d m over the floor" % roundi(p.z - floor_z))
			game.quad.z = floor_z - 120.0        # (it climbed the rest)
			fly(5.0)
			says("it climbed to her: taken aboard", not game.quad_out)
			p.floor_at = Callable()
			p.z = game.scene.ground_at(p.x, p.y) + 2800.0
			out_under(1500.0)
			game._orbit_z = p.z
			game._dock_quad()
			fly(60.0)
			var low: float = p.z
			game._dock_quad()
			says("D during a recovery: called off", not game.recovering and game.quad_out)
			fly(60.0)
			says("she climbs back towards where she circled", p.z > low + 20.0, "%d m -> %d m" % [roundi(low), roundi(p.z)])
			game.cancel_recovery()
			p.z = game.scene.ground_at(p.x, p.y) + 1200.0
			out_under(1100.0)
			game._dock_quad()
			says("a quadcopter near the ground: she stops %d m over it (the ground under her and under it)" % roundi(game.RECOVER_CLEAR),
					game.recovery_z() >= game.scene.ground_at(p.x, p.y) + game.RECOVER_CLEAR - 1.0, "%d m" % roundi(game.recovery_z()))
			fly(300.0)
			says("and goes no lower", p.state == 1 and p.z > game.scene.ground_at(p.x, p.y) + game.RECOVER_CLEAR - 60.0,
					"%d m over the ground" % roundi(p.z - game.scene.ground_at(p.x, p.y)))
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("recovery_1.png"))
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad > 0 else 0)
	return frames >= 3
