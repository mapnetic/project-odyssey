extends Node
## The window and its dots, tried where there is a screen: godot --path drive res://trials/window.tscn (exit code: what went wrong)
var bad := 0
func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)

func _ready() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 30: await get_tree().process_frame
	var w := get_window()
	say(w.size == DisplayServer.screen_get_size() and g.drawn_px == 1920, "it opens on the whole screen at %s, drawn %d across" % [w.size, g.drawn_px])
	w.mode = Window.MODE_WINDOWED
	for q: Array in [[false, 0, 1920], [true, 0, 3840], [true, 2, 2560], [false, 2, 1280], [false, 0, 1920]]:
		w.size = Vector2i(3840, 2160)                        # (as the whole of a 4K screen)
		g.sharp = q[0]
		g.less = q[1]
		g._pixels()
		for i in 6: await get_tree().process_frame
		var t := Time.get_ticks_usec()
		for i in 10: await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - t) / 10000.0
		var tex := get_viewport().get_texture().get_image().get_size()
		say(absi(g.drawn_px - int(q[2])) < 4 and int(tex.x) == (3840 if q[0] else 1920), "a 4K window, sharp %s, detail %d: drawn %d across, the frame %d; %.0f ms here" % [q[0], 3 - q[1], g.drawn_px, tex.x, ms])
	if OS.get_cmdline_user_args().has("--shot"):
		for i in 30: await get_tree().process_frame
		print("SHOT")
		for i in 400: await get_tree().process_frame
	w.size = Vector2i(1920, 1080)
	for i in 30: await get_tree().process_frame
	say(w.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and g.drawn_px == 1920, "the window again: %s, mode %d, drawn %d" % [w.size, w.content_scale_mode, g.drawn_px])
	print("bad: ", bad)
	get_tree().quit(bad)
