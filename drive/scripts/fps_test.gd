extends Label
## F5: where a frame's time goes on this very machine. The parts are switched off one at a time, some three seconds each, the
## screen's own rhythm not waited for; then the list, to be photographed. (Adrian, 28 Dec 2026: with fewer dots it is no faster, "so
## we should look elsewhere".)

const PARTS := [["all as it is", ""], ["the light not repainted", "light"], ["no dials, no letters", "hud"], ["no picture, no car", "picture"],
	["no shadow of the machine", "shade"], ["no machine", "shade machine"], ["no clouds", "clouds"], ["the other way: 1080p for 4K, or 4K for 1080p", "small"],
	["fewer dots (detail 1)", "dots"], ["none of these", "light hud picture shade machine dots clouds"], ["all as it is, again", ""]]

var g: Node
var at := -1
var t := 0.0
var got := []                             # ms a frame, of it the code's
var n := 0
var last := 0
var was := {}


func _init() -> void:
	add_theme_font_size_override("font_size", 20)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_theme_constant_override("outline_size", 8)
	position = Vector2(40, 60)
	z_index = 20
	visible = false


func go() -> void:
	if at >= 0: return
	if visible:                            # (the list is there: away with it)
		visible = false
		return
	was = {"vsync": DisplayServer.window_get_vsync_mode(), "less": g.less, "sharp": g.sharp}
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	got = []
	visible = true
	_part(0)


func _part(i: int) -> void:
	at = i
	t = 0.0; n = 0
	var off: PackedStringArray = (PARTS[i][1] as String).split(" ")
	g.still = "light" in off
	g.hud.visible = not "hud" in off
	g.cam.cull_mask = 0 if "picture" in off else 1
	if g.spider:
		g.spider.no_shade = "shade" in off
		g.spider.node.visible = not "machine" in off
	if g.clouds: g.clouds.strong = 0.0 if "clouds" in off else 1.0
	g.less = 2 if "dots" in off else was.less
	g.sharp = was.sharp != ("small" in off)
	g._pixels()
	text = "Measuring, %d of %d. Hands off for a moment..." % [i + 1, PARTS.size()]


func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var d := (now - last) / 1000.0
	last = now
	if at < 0: return
	t += d
	if t < 700.0:                          # (what was on its way comes first)
		g.code_us = 0
		return
	n += 1
	if t < 3200.0: return
	got.append([(t - 700.0) / n, g.code_us / 1000.0 / n])
	if at + 1 < PARTS.size():
		_part(at + 1)
		return
	at = -1
	if g.spider:
		g.spider.no_shade = false
		g.spider.node.visible = g.walks
	g.still = false; g.hud.visible = true; g.cam.cull_mask = 1
	g.less = was.less
	g.sharp = was.sharp
	g._pixels()
	DisplayServer.window_set_vsync_mode(was.vsync)
	var s := "Where a frame's time goes (F5: away with this)\n\n"
	for i in PARTS.size():
		s += "%5.1f ms   %3.0f FPS   %s\n" % [got[i][0], 1000.0 / got[i][0], PARTS[i][0]]
	var hz := DisplayServer.screen_get_refresh_rate()
	s += "\nthe game's own code: %.1f ms   the screen: %d x %d, drawn %d across, %s Hz\n%s" % [got[0][1], get_window().size.x, get_window().size.y, g.drawn_px,
		roundi(hz) if hz > 1.0 else "?", RenderingServer.get_video_adapter_name()]
	text = s
	print(s)
