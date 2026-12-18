extends RefCounted
## A trial of the map's pace (Adrian, 18 Dec 2026: "the strategic map moves choppily, probably because of the layers;
## can we make it smooth?"): the map filling the screen, the radar's whole land scanned, all the AI's layers computed
## and shown; then the view moved a little each frame (as the following or a drag moves it), then zoomed in steps.
## It prints the frames' times (the mean, the slowest tenth) and how much of each frame the layers' drawing took, and
## checks that the moving view only moved the lines' picture (drawn again only past its margin, in that same frame),
## that zooming scaled it and drew it again once the zoom rested, and that the contours are in pieces.
## --bare: no layer shown; --only <id>: that one alone (roads, contours, water, forest, settlements). With --out: a
## picture of it.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> --harta <folder> [--out <folder>]

const PAN_FRAMES := 180
const ZOOM_FRAMES := 60

var bad := 0
var game: Node
var frames := 0
var out := ""
var phase := "setup"
var times: Array[float] = []
var cpu: Array[float] = []             # (the scripts' and the drawing's own time, ms: the processor's part)
var rcpu: Array[float] = []
var _t := 0
var _n := 0
var _draws0 := 0
var _shot: Image


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	if args.find("--out") >= 0 and args.find("--out") + 1 < args.size():
		out = args[args.find("--out") + 1]


func _report(name: String) -> void:
	var s := times.duplicate()
	s.sort()
	var mean := 0.0
	for t in s:
		mean += t
	mean /= maxf(1.0, s.size())
	var slow: float = s[int(s.size() * 0.9)] if not s.is_empty() else 0.0
	var r_sorted := rcpu.duplicate()
	r_sorted.sort()
	if not r_sorted.is_empty():
		print("  (drawing on the processor: the median frame %.1f ms, the slowest %.1f ms)" % [r_sorted[r_sorted.size() / 2],
				r_sorted[-1]])
	var c := 0.0
	for t in cpu:
		c += t
	var r := 0.0
	for t in rcpu:
		r += t
	print("  %s: %d frames, %.1f ms each on average, the slowest tenth over %.1f ms; the scripts %.1f ms, drawing \
on the processor %.1f ms" % [name, s.size(), mean, slow, c / maxf(1.0, cpu.size()), r / maxf(1.0, rcpu.size())])
	times.clear()
	cpu.clear()
	rcpu.clear()


func tick(_game: Node, _delta: float) -> bool:
	frames += 1
	var now := Time.get_ticks_usec()
	if _t > 0 and phase != "setup":
		times.append((now - _t) / 1000.0)
		cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		var vp := game.get_viewport().get_viewport_rid()
		rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
	_t = now
	if frames < 3:
		return false
	var m: Control = game.rts_map
	var ai: Node = m.ai
	if frames == 3:
		RenderingServer.viewport_set_measure_render_time(game.get_viewport().get_viewport_rid(), true)
		game.set_one_view(true)
		var e := InputEventKey.new()
		e.keycode = KEY_M
		e.pressed = true
		game.get_viewport().push_input(e)
		var r := e.duplicate()
		r.pressed = false
		game.get_viewport().push_input(r)
		return true
	if frames == 8:
		if ai == null or m.radar == null or not m.radar.ok:
			print("  no radar here (run it with --harta)")
			print("the trial: 1 off")
			game.get_tree().quit(1)
			return true
		m.radar.seen.fill(Color(1, 0, 0, 1))        # (the whole land scanned, every layer computed over it)
		for p: Dictionary in ai.products:
			p.cover = m.radar.seen.duplicate()
			(p.cover_tex as ImageTexture).set_image(p.cover)
			p.state = "done"
			var a := OS.get_cmdline_user_args()
			p.shown = a.find("--bare") < 0 and (a.find("--only") < 0 or p.id in a[a.find("--only") + 1].split(","))
		ai._refresh_panel()
		m.set_follow(false)
		m.show_whole()
		m.zoom(2.5, m.size / 2.0)
		m.move(Vector2(PAN_FRAMES * 1.5, PAN_FRAMES * 0.5))   # (so that the moving ends in the middle)
		return true
	if frames < 30:
		return true
	if frames == 30:
		phase = "pan"
		_n = 0
		times.clear()
		_draws0 = ai.renders
		if ai.roads.shown:
			says("the roads drawn into the lines' picture", ai.roads_lines > 100, "%d roads" % ai.roads_lines)
		says("the map from before not drawn under the radar", m._pieces.all(func(p: Sprite2D) -> bool:
				return not p.visible) and not m._beyond.visible)
		m.pace = OS.get_cmdline_user_args().find("--pace") >= 0
		RenderingServer.viewport_set_measure_render_time(game.get_viewport().get_viewport_rid(), true)
		var pieces: int = ai._major.get_child_count() + ai._minor.get_child_count()
		says("the contours in pieces (the ones off the screen not drawn)", pieces > 20, "%d pieces" % pieces)
		return true
	if phase == "pan":
		m.move(Vector2(3.0, 1.0))
		_n += 1
		if _n >= PAN_FRAMES:
			_report("the view moving")
			print("  (F9, the pace on the map: frame %.1f ms, processor %.1f ms, graphics card %.1f ms)" % [m._pace.x,
					m._pace.y, m._pace.z])
			var moved := PAN_FRAMES * Vector2(3.0, 1.0).length()
			says("moving the view: the lines' picture only moved, drawn again only past its margin",
					ai.renders - _draws0 <= int(moved / (ai.CACHE_M * 0.9)) + 1,
					"drawn %d times in %d frames, %.0f px" % [ai.renders - _draws0, PAN_FRAMES, moved])
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("map_speed.png"))
			m.move(Vector2(ai.CACHE_M * 1.5, 0.0))   # (past the margin: drawn again, in this same frame)
			_draws0 = ai.renders
			phase = "same"
			_n = 0
		return true
	if phase == "same":                 # the frame it was drawn again in, and the next one: the same picture
		_n += 1
		if _n == 2:
			_shot = game.get_viewport().get_texture().get_image()
		elif _n == 3:
			var again := game.get_viewport().get_texture().get_image()
			var differ := 0
			for y in range(0, again.get_height(), 4):
				for x in range(0, again.get_width(), 4):
					if again.get_pixel(x, y) != _shot.get_pixel(x, y):
						differ += 1
			says("drawn again past its margin: the new picture in the very frame the view moved (no jump after)",
					ai.renders - _draws0 == 1 and differ < 50, "%d pixels differ, drawn %d times" % [differ,
					ai.renders - _draws0])
			phase = "zoom"
			_n = 0
		return true
	if phase == "zoom":
		m.zoom(1.02 if (_n / 20) % 2 == 0 else 1.0 / 1.02, m.size / 2.0)
		_n += 1
		if _n >= ZOOM_FRAMES:
			_report("zooming")
			phase = "rest"
			_n = 0
		return true
	if phase == "rest":                 # the zoom resting: the lines drawn again at it
		_n += 1
		if _n == 20:
			says("while zooming the lines' picture scaled; the zoom resting, drawn again at it",
					is_equal_approx(ai._cache_s, m.view_s) and is_equal_approx(ai._shown.scale.x * ai.get_window().content_scale_factor, 1.0),
					"drawn at %.4f, the zoom %.4f" % [ai._cache_s, m.view_s])
			if out != "":
				game.get_viewport().get_texture().get_image().save_png(out.path_join("map_speed_zoomed.png"))
			print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
			game.get_tree().quit(1 if bad else 0)
			phase = "end"
		return true
	return true
