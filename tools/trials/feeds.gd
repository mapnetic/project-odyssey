extends RefCounted
## A trial of the sensors' own windows (Adrian, 14 Dec 2026: "make separate windows for the SAR and the LiDAR"):
## the SAR's (sar_feed.gd) laid over the map's lower left, in front of it, its way up; the Mother flown east at 4000 m
## over the ground, its picture the radar's where she has scanned (3 km to her right, behind her) and dark under her
## track (the nadir gap); its source her side and swath; O: her left, her track on its right; the LiDAR's window
## (lidar_feed.gd) put away at the start, L: shown, its eye the camera's, the camera's picture its own (the land's);
## the quadcopter on the SAR's strip where it is; the SAR's window put away: not drawn. Needs the radar's tiles.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> --harta <folder> [--out <folder>]

var bad := 0
var game: Node
var frames := 0
var out := ""
var f: Control                          # the SAR's
var l: Control                          # the LiDAR's
var draws_then := 0


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		game.get_viewport().push_input(e)


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func screen() -> Image:
	var img: Image = game.get_viewport().get_texture().get_image()
	return img


func lum_at(img: Image, local: Vector2) -> float:   # the SAR's window at a point of it (its own px): a 5 px square's mean
	var at: Vector2 = (f.global_position + local) * game.ui_scale
	var sum := 0.0
	var n := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var p := Vector2i(at.round()) + Vector2i(dx, dy)
			if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
				sum += img.get_pixelv(p).get_luminance()
				n += 1
	return sum / maxf(n, 1.0)


func ground_aside(across: float, behind: float) -> Vector2:   # a place across her track (to her right), behind her
	var g: Object = game.plane
	var fwd := Vector2(sin(g.hdg), cos(g.hdg))
	var right := Vector2(cos(g.hdg), -sin(g.hdg))
	return Vector2(g.x, g.y) + right * across - fwd * behind


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	var g: Object = game.plane
	if frames < 3:
		return false
	if frames == 3:
		f = game.sar_feed
		l = game.lidar_feed
		print("the sensors' own windows")
		var map: Control = game.map_win
		var sw: Control = game.sar_win
		var r := Rect2(sw.position, sw.size)
		says("the SAR's window over the map's lower left, in front of it", sw.visible
				and Rect2(map.position, map.size).encloses(r) and r.get_center().x < map.position.x + map.size.x / 2.0
				and r.get_center().y > map.position.y + map.size.y / 2.0 and sw.get_index() > map.get_index())
		says("the LiDAR's put away at the start, not drawn", not game.lidar_win.visible and not game.cockpit.lidar_on
				and (l.sub == null or l.sub.render_target_update_mode == SubViewport.UPDATE_DISABLED))
		says("the radar's picture there (its tiles)", f.ok(), "" if f.ok() else str(game.rts_map.radar.why))
		game.rts_map.radar.forget()
		g.x = -2500.0
		g.y = 5200.0
		g.hdg = deg_to_rad(90.0)
		g.state = 1
		g.v = 30.0
		game.cockpit.show_view(false)   # (the camera's view not drawn: the trial's frames quicker)
		return true
	if frames < 100:                    # flown east some 10 km, the swath painted on her right
		g.x += 110.0 * sin(g.hdg)
		g.y += 110.0 * cos(g.hdg)
		g.z = game.scene.ground_at(g.x, g.y) + 4000.0
		g.v = 30.0
		g.vz = 0.0
		game.refresh()
		return true
	if frames == 104:
		var r: Vector2 = game.rts_map.radar.swath(g.z - game.scene.surface_at(g.x, g.y))
		var src: String = game.sar_win.source
		says("its source: her, her side, her swath", src == "MOTHER  ·  RIGHT  ·  %.1f–%.1f km" % [r.x / 1000.0,
				r.y / 1000.0], src)
		says("her track near its left edge (the swath to her right)", f.anchor.x < f.size.x * 0.2)
		var img := screen()
		var right: float = lum_at(img, f.to_view(ground_aside(3500.0, 2000.0).x, ground_aside(3500.0, 2000.0).y))
		var under: float = lum_at(img, f.to_view(ground_aside(200.0, 2000.0).x, ground_aside(200.0, 2000.0).y))
		var ahead: float = lum_at(img, f.to_view(ground_aside(3500.0, -2500.0).x, ground_aside(3500.0, -2500.0).y))
		says("3.5 km to her right, 2 km behind her: the radar's picture", right > 0.12, "%.2f" % right)
		says("under her track: dark (the nadir gap)", under < 0.06, "%.2f" % under)
		says("ahead of her: not scanned yet, dark", ahead < 0.06, "%.2f" % ahead)
		var ruler: Vector2 = f.to_view(ground_aside(5000.0, 0.0).x, ground_aside(5000.0, 0.0).y) - f.anchor
		says("its metres: 5 km across her track as far on the window as its scale says", absf(ruler.x - 5000.0 / f.mpp) < 0.5
				and absf(ruler.y) < 0.5, "%.1f px" % ruler.x)
		if out != "":
			img.save_png(out.path_join("feeds_0_sar.png"))
		key(KEY_O)
		return false
	if frames == 107:
		says("O: her left, her track near its right edge", game.rts_map.radar.side < 0.0 and f.anchor.x > f.size.x * 0.8
				and game.sar_win.source.begins_with("MOTHER  ·  LEFT"), game.sar_win.source)
		key(KEY_O)
		game._launch_quad()
		game._set_mouse_flight(false)
		var q: Object = game.quad
		q.falling = false
		q.spinning = 0.0
		q.state = 1
		q.x = g.x - 1000.0
		q.y = g.y - 3000.0
		q.z = game.scene.ground_at(q.x, q.y) + 250.0
		q.v = 0.0
		q.vz = 0.0
		game.cockpit.show_view(true)
		key(KEY_L)
		return false
	if frames == 112:
		var c: Control = game.cockpit
		says("L: the LiDAR's window shown, drawn, its eye the camera's", game.lidar_win.visible and l.live()
				and l.draws > 0 and l.camera.global_transform == c.camera.global_transform)
		says("its source: the quadcopter flown, calm", game.lidar_win.source == "QUAD-1  ·  CALM", game.lidar_win.source)
		says("the camera's own picture: the land's, not the LiDAR's", c.camera.cull_mask & c.Lidar.LAYER == 0
				and not c.radar_view and c._ground[0].material_override != c.lidar.ground_material)
		var q: Object = game.quad
		var p: Vector2 = f.to_view(q.x, q.y)
		says("the quadcopter on the SAR's strip where it is (1 km behind her, 3 km to her right)",
				absf(p.x - (f.anchor.x + 3000.0 / f.mpp)) < 1.0 and absf(p.y - (f.anchor.y + 1000.0 / f.mpp)) < 1.0,
				"%.0f, %.0f px" % [p.x, p.y])
		if out != "":
			screen().save_png(out.path_join("feeds_1_both.png"))
		game.desk.set_shown("sar", false)
		draws_then = l.draws
		return false
	if frames == 115:
		says("the LiDAR drawn every second frame: once in the two frames since", l.draws - draws_then == 1,
				"%d pictures" % (l.draws - draws_then))
		says("the SAR's window put away: not drawn, nothing broken", not game.sar_win.visible
				and not f.is_visible_in_tree())
		game.desk.set_shown("sar", true)
		key(KEY_L)
		key(KEY_L)
		return false
	if frames == 118:
		says("L twice more: the LiDAR's window put away", not game.lidar_win.visible and not game.cockpit.lidar_on)
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	game.refresh()
	return true
