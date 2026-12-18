extends RefCounted
## A trial of the camera's view on the map (cockpit.gd's ground_seen, rts_map.gd's _draw_seen): in the air, looking
## ahead and down, its outline on the ground (each place on the ground, closed round the picture), its middle's place
## ahead the way the view looks and about as far as its height and its tilt say; looking straight down: under it;
## looking to the horizon: its far edge reaching no ground (the sky); turned right: its middle turned with it; the
## camera's window put away: none drawn. How long the rays take. It prints the lines, then quits.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--harta <folder>] [--out <folder>]

var bad := 0
var game: Node
var c: Node
var frames := 0
var out := ""


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func start(a_game: Node) -> void:
	game = a_game
	game.seen_on_map = true             # (off in the game since 18 Dec: tried here all the same)
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func look(yaw_deg: float, pitch_deg: float) -> Dictionary:
	c.look_yaw = deg_to_rad(yaw_deg)
	c.look_pitch = deg_to_rad(pitch_deg)
	game.refresh()
	game.show_seen()
	return game.rts_map.seen


func bearing(from: Vector3, to: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, to.y - from.y)), 360.0)


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	match frames:
		3:
			c = game.cockpit
			var g: Object = game.glider
			g.x = 3000.0
			g.y = -9000.0
			g.z = game.scene.ground_at(g.x, g.y) + 1500.0
			g.state = 1
			g.v = 30.0
			g.hdg = 0.0
			game.rts_map.set_follow(true)
			game.rts_map.view_s = game.rts_map.follow_zoom * 0.3   # (out: the view's ground some km long)
			game.refresh()
		5:
			var t0 := Time.get_ticks_usec()
			var s := look(0.0, -35.0)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			says("in the air, looking ahead 35 degrees down: its view on the ground worked out", not s.is_empty()
					and s.edge.size() == 32 and s.centre != null)
			var worst := 0.0
			for k in s.edge.size():
				if s.far[k] == 0:
					var p: Vector3 = s.edge[k]
					worst = maxf(worst, absf(p.z - game.scene.ground_at(p.x, p.y)))
			says("each place of its edge on the ground", worst < 1.0, "%.2f m off at most" % worst)
			var agl: float = s.from.z - game.scene.ground_at(s.from.x, s.from.y)
			var want := agl / sin(deg_to_rad(35.0))
			says("its middle the way the view looks (%d degrees)" % roundi(c.view_heading()),
					absf(wrapf(bearing(s.from, s.centre) - c.view_heading(), -180.0, 180.0)) < 2.0,
					"%.1f degrees" % bearing(s.from, s.centre))
			says("about as far as its height and its tilt say (%d m over the ground: %d m on flat ground)" % [roundi(agl),
					roundi(want)], s.range > want * 0.5 and s.range < want * 1.6, "%d m" % roundi(s.range))
			says("the rays quick enough (5 times a second)", ms < 40.0, "%.1f ms" % ms)
			if out != "":
				game.rts_map.top.queue_redraw()
		7:
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("seen_1_ahead.png"))
			var s := look(0.0, -89.0)
			says("straight down: its middle under the camera", s.centre != null
					and Vector2(s.centre.x - s.from.x, s.centre.y - s.from.y).length() < 60.0,
					"%d m off" % roundi(Vector2(s.centre.x - s.from.x, s.centre.y - s.from.y).length()))
			var all_near := true
			for f: int in s.far:
				all_near = all_near and f == 0
			says("and all of its edge on the ground near", all_near)
			s = look(0.0, 0.0)
			var top_far := true
			for k in 8:
				top_far = top_far and s.far[k] == 1
			says("to the horizon: its top edge reaching no ground (the sky), its bottom edge on it", top_far
					and s.far[16] == 0 and s.far[20] == 0)
			s = look(90.0, -35.0)
			if out != "":
				look(-70.0, -25.0)
				game.rts_map.top.queue_redraw()
			says("turned right: its middle to the east", s.centre != null
					and absf(wrapf(bearing(s.from, s.centre) - 90.0, -180.0, 180.0)) < 4.0, "%.1f degrees" % bearing(s.from, s.centre))
			game.rts_map.top.queue_redraw()
		9:
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("seen_2_right.png"))
			game._set_cockpit(false)
			game.show_seen()
			says("the camera's window put away: none on the map", game.rts_map.seen.is_empty())
			game._set_cockpit(true)
			game._launch_quad()
			game._set_mouse_flight(false)
			game.quad.falling = false
			game.quad.z = game.scene.ground_at(game.quad.x, game.quad.y) + 200.0
			game.rts_map.view_s = game.rts_map.follow_zoom
			c.look_yaw = 0.0
			c.look_pitch = deg_to_rad(-35.0)
			game.refresh()
			game.show_seen()
			says("the quadcopter flown: its camera's, named for it", not game.rts_map.seen.is_empty()
					and game.rts_map.seen_name == "QUAD-1", game.rts_map.seen_name)
			game.rts_map.top.queue_redraw()
		11:
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("seen_3_quad.png"))
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad > 0 else 0)
	return frames >= 3
