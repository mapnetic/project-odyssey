extends RefCounted
## A trial of the Mother's radar on the map (radar_layer.gd): the tiles the studio's Game map rendered (`--harta <folder>`: the
## map tool's data folder; without it, the one beside the game's clone) laid over the map where the ground is, shown
## only where she has scanned: nothing far from her at the start, a swath along the way she flies, kept; H hides it and
## shows it again; near, the full tiles read in the background and laid instead of the small copies. It prints the
## lines, then quits (exit code 1 when something is off). With --out <folder>: pictures of it on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> --harta <folder> [--out <folder>]

var bad := 0
var game: Node
var m: Control
var r: Node2D
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
var town := Vector2.ZERO               # (the town looked at)
var path: Array[Vector2] = []           # the way flown (the scene's x, y)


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


func shot(name: String) -> void:        # (a picture, two frames on: once it is drawn)
	if out != "":
		steps.push_front(func() -> void:
			game.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png")))
		wait = 2


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	m = game.rts_map
	r = m.radar
	steps = [laid, flown, ai_order, ai_done, whole, hidden, shown_again, near, loaded, near_before, village, village_shot, village_near, camera, camera_shot]


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	if wait > 0:
		wait -= 1
		return false
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return false


func scanned(x: float, y: float) -> float:   # the mask at a place on the ground (0: not scanned, 1: scanned)
	var p: Vector2 = m.map_px(x, y, game.scene.ground_at(x, y))
	var c := Vector2i(((p - r.seen_at.position) / r.CELL).floor())
	if c.x < 0 or c.y < 0 or c.x >= r.seen.get_width() or c.y >= r.seen.get_height():
		return -1.0
	return r.seen.get_pixelv(c).r


func laid() -> void:
	says("the radar's tiles found and laid (%d, %s)" % [r.tiles.size(), r.look], r.ok, r.why)
	if not r.ok:
		steps.clear()
		return
	var sizes := {}
	var rows := {}
	for t: Dictionary in r.tiles:
		sizes[Vector2i((t.rect as Rect2).size.round())] = true
		rows[int(t.id.substr(0, 3))] = true
	says("all of one size on the map (%s px)" % str(sizes.keys()), sizes.size() == 1)
	var a: Dictionary = r.tiles[0]       # neighbours touch: the next column starts where one ends
	var joined := true
	for t: Dictionary in r.tiles:
		if t.id.substr(0, 3) == a.id.substr(0, 3) and int(t.id.substr(4)) == int(a.id.substr(4)) + 1:
			joined = absf(t.rect.position.x - a.rect.end.x) < 0.01 and absf(t.rect.position.y - a.rect.position.y) < 0.01
	says("a tile's neighbour to the east starts where it ends", joined)
	var g: Object = game.glider
	says("on the strip: nothing scanned (the radar scans as she flies)", not r.scanning
			and scanned(g.x + 3000.0, g.y) < 0.05 and scanned(g.x - 3000.0, g.y) < 0.05)


func flown() -> void:                   # a long way, west to east and back to the north: a swath along it
	var g: Object = game.glider
	var pts := [Vector2(-6000, -7000), Vector2(12000, -7000), Vector2(14000, 4000), Vector2(0, 6000)]
	for k in range(pts.size() - 1):
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := ceili(a.distance_to(b) / 50.0)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			g.x = p.x
			g.y = p.y
			g.z = game.scene.ground_at(p.x, p.y) + 3000.0
			g.hdg = atan2(b.x - a.x, b.y - a.y)
			g.state = 1                 # (flying: the radar scans only so)
			g.v = 30.0
			game.refresh()
			path.append(p)
	var t0 := Time.get_ticks_usec()     # (a stretch painted: how long it takes)
	r._last = Vector2.INF
	r.scan(g.x, g.y, g.z, g.hdg, true)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	says("a stretch of the swath painted quickly (each 100 m flown)", ms < 25.0, "%.1f ms" % ms)
	# the first leg, east at 3000 m over the ground: under her and 1.7 km either side
	var under := 0
	var leg := 0
	for p in path:
		if p.x < 9000.0 and p.y < -6500.0:
			leg += 1
			if scanned(p.x, p.y) > 0.5:
				under += 1
	var r3: Vector2 = r.swath(3000.0)
	says("centred (Adrian, 18 Dec): under her way scanned (%d of %d points)" % [under, leg], under >= leg * 9 / 10)
	says("1.2 km to her right (the south): scanned", scanned(3000.0, -7000.0 - 1200.0) > 0.9, "%.2f" % scanned(3000.0, -8200.0))
	says("1.2 km to her left: scanned too", scanned(3000.0, -7000.0 + 1200.0) > 0.9, "%.2f" % scanned(3000.0, -5800.0))
	says("3 km to her right: not (beyond the edge, %.1f km)" % (r3.y / 1000.0), scanned(3000.0, -10000.0) < 0.05,
			"%.2f" % scanned(3000.0, -10000.0))
	m.follow = false
	m.view_s = m.fit_all
	m.centre_on(m.detail.get_center())


func ai_order() -> void:                # the AI's menu: roads and railways, and contours, ordered
	var ai: Node2D = m.ai
	says("the AI's roads and railways read (%d lines over the scene, %d missed by it)" % [ai.lines.size(),
			ai.lines.filter(func(l: Dictionary) -> bool: return not l.kept).size()], ai.roads.ok, ai.roads.why)
	var segs := 0
	var majors := 0
	for lv: Dictionary in ai.levels:
		segs += (lv.pts as PackedVector2Array).size() / 2
		majors += 1 if lv.major else 0
	says("its contours read (%d levels, %d of them major, %d segments)" % [ai.levels.size(), majors, segs],
			ai.contours.ok and majors >= 3, ai.contours.why)
	says("its water read (%d lakes, %d rivers and streams, %d missed by it)" % [ai.wareas.size(), ai.wlines.size(),
			ai.wlines.filter(func(l: Dictionary) -> bool: return not l.kept).size()], ai.water.ok and ai.wareas.size() > 0,
			ai.water.why)
	says("its forest read (%d tiles)" % ai.ftiles.size(), ai.forest.ok, ai.forest.why)
	says("its settlements read (%d tiles, %d places)" % [ai.stiles.size(), ai.places.size()], ai.settlements.ok,
			ai.settlements.why)
	says("not computed yet: nothing drawn, its menu says so", ai.roads.state == "none" and ai.contours.state == "none"
			and not ai.visible and not ai._major.visible and ai._panel.visible and ai.roads.ui.do.text == "Compute")
	ai.compute(ai.roads)
	ai.compute(ai.contours)
	ai.compute(ai.water)
	ai.compute(ai.forest)
	ai.compute(ai.settlements)
	says("ordered: computing, for %.0f s (%.0f%% of the land scanned)" % [ai.roads.total, 100.0 * ai.scanned_share()],
			ai.roads.state == "computing" and ai.contours.state == "computing" and ai.roads.total > ai.BASE_S)
	ai.roads.total = 1.0                # (the trial's time is short)
	ai.contours.total = 1.5
	ai.water.total = 1.2
	ai.forest.total = 1.3
	ai.settlements.total = 1.5
	wait = 150


func ai_done() -> void:
	var ai: Node2D = m.ai
	says("computed: drawn, their menu says how sure (%s / %s)" % [ai.roads.ui.state.text, ai.contours.ui.state.text],
			ai.roads.state == "done" and ai.contours.state == "done" and ai.visible and ai._major.visible
			and ai.confidence.get("road", 0) > 80)
	says("the water computed, drawn (%s)" % ai.water.ui.state.text, ai.water.state == "done"
			and ai._water_areas.visible and ai._water_lines.visible and ai.wconfidence.get("stream", 0) > 60)
	says("the settlements computed, drawn (%s)" % ai.settlements.ui.state.text,
			ai.settlements.state == "done" and ai._settled.visible and ai._names.visible)
	says("the forest computed, drawn (%s)" % ai.forest.ui.state.text, ai.forest.state == "done" and ai._forest.visible)
	says("the minor contours only near (%.3f screen px a map's: %s)" % [m.view_s, "shown" if ai._minor.visible else "not"],
			ai._minor.visible == (m.view_s >= ai.MINOR_AT))
	var p := Vector2(3000.0, -8200.0)    # (1.2 km to the right of the first leg: in its swath)
	var q: Vector2 = m.map_px(p.x, p.y, game.scene.ground_at(p.x, p.y))
	var c := Vector2i(((q - r.seen_at.position) / r.CELL).floor())
	says("they cover the ground scanned then", ai.roads.cover.get_pixelv(c).r > 0.9
			and ai.contours.cover.get_pixelv(c).r > 0.9)


func whole() -> void:
	says("the radar shown, its line in the caption", r.visible)
	game._seen_next = Time.get_ticks_msec() + 3600000     # (the camera's view not laid over the land looked at)
	m.seen = {}
	var far: Vector2 = m.map_px(-9000.0, 9000.0, game.scene.ground_at(-9000.0, 9000.0))   # never scanned
	var px: Color = Color.WHITE
	steps.push_front(func() -> void:
		var img: Image = game.get_viewport().get_texture().get_image()
		var at := Vector2i((m.global_position + m.view_o + far * m.view_s) * img.get_width() / game.size.x)
		px = img.get_pixelv(at)
		says("not scanned: black (the map from before hidden)", px.r < 0.05 and px.g < 0.05 and px.b < 0.05, str(px)))
	shot("radar_1_whole")


func hidden() -> void:
	key(KEY_H)
	says("H: the radar hidden, the map from before alone", not r.visible)
	shot("radar_2_hidden")


func shown_again() -> void:
	key(KEY_H)
	says("H again: the radar shown", r.visible)


func near() -> void:                    # near over the ridge: the full tiles asked for
	var p: Vector2 = m.map_px(2500.0, -1500.0, game.scene.ground_at(2500.0, -1500.0))
	m.view_s = 0.6
	m.centre_on(p)
	wait = 240


func loaded() -> void:
	var full := 0
	for t: Dictionary in r.tiles:
		if t.full != null:
			full += 1
	says("near: full tiles laid in view (%d)" % full, full >= 1 and full <= r.FULL_MOST)
	shot("radar_3_near")


func near_before() -> void:             # the same place, the map from before
	key(KEY_H)
	shot("radar_4_near_before")


func village() -> void:                 # near over the biggest town scanned (the settlements' speckle and names)
	key(KEY_H)
	var ai: Node2D = m.ai
	var at := Vector2.ZERO
	for p: Dictionary in ai.places:     # (biggest first)
		var q: Vector2 = ((p.at as Vector2) - r.seen_at.position) / r.seen_at.size * Vector2(r.seen.get_size())
		if q.x >= 0 and q.y >= 0 and q.x < r.seen.get_width() and q.y < r.seen.get_height() \
				and r.seen.get_pixelv(Vector2i(q)).r > 0.6:
			at = p.at
			says("near over a town, scanned (unnamed: %d people)" % p.pop, true)
			break
	says("a town scanned to look at", at != Vector2.ZERO)
	town = at
	m.view_s = 0.5
	m.centre_on(at)
	wait = 240


func village_shot() -> void:
	says("the settlements drawn near", m.ai._settled.visible and m.ai._names.visible)
	shot("radar_5_village")


func village_near() -> void:            # nearer still: the speckle's points
	m.view_s = 1.5
	m.centre_on(town + Vector2(-150.0, 60.0))
	wait = 200
	steps.push_front(func() -> void: shot("radar_6_village_near"))


func camera() -> void:                  # the Mother's 360 camera: the ground as her radar has it (scanned or black)
	var c: Control = game.cockpit
	says("the camera has the radar", c.radar != null)
	says("her camera in real light at first (L: the radar's picture)", not c.radar_wanted)
	var g: Object = game.glider
	g.x = 3000.0
	g.y = -14000.0
	g.z = game.scene.ground_at(3000.0, -14000.0) + 4000.0
	g.hdg = 0.0
	g.state = 1                         # (in the air: Glider.AIR)
	g.v = 30.0
	g.vz = 0.0
	c.set_full(true)
	c.look_yaw = 0.0
	c.look_pitch = deg_to_rad(-30.0)
	game.refresh()
	key(KEY_L)                          # (her camera: her radar's picture)
	wait = 30


func camera_shot() -> void:
	var c: Control = game.cockpit
	says("the camera's ground is the radar's (flying the Mother, no LiDAR)", c.radar_view)
	says("no sea of fog in it (the radar sees through)", not c._fog.visible if c._fog != null else true)
	var share := -1.0
	if c.radar_shadow_ready:
		var im: Image = c._shadow_img
		var dim := 0
		var all := 0
		for y in range(0, im.get_height(), 4):
			for x in range(0, im.get_width(), 4):
				all += 1
				if im.get_pixel(x, y).r < 0.5:
					dim += 1
		share = float(dim) / maxf(all, 1)
	says("the radar's shadow worked out (%.1f%% of the ground in it)" % (100.0 * share),
			c.radar_shadow_ready and share > 0.002 and share < 0.4)
	var img: Image = game.get_viewport().get_texture().get_image()
	var dark := 0
	var n := 0
	for j in range(img.get_height() / 4, img.get_height() - 40, 8):    # (under the horizon: the ground)
		for i in range(320, img.get_width() - 20, 8):
			n += 1
			if img.get_pixel(i, j).get_luminance() < 0.12:
				dark += 1
	says("the ground not scanned black, some of it scanned (%d%% black)" % (100 * dark / maxi(n, 1)),
			dark > n / 200 and dark < n * 19 / 20)
	shot("radar_7_camera")

