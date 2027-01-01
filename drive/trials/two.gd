extends Node
## F9, from the village to the dam and back, tried: --headless --path drive --fixed-fps 60 res://trials/two.tscn (exit code: what went wrong)
## (the scene is changed as the game changes it; this stays under the root)


func _ready() -> void: _go.call_deferred()


func _go() -> void:
	var t := get_tree()
	get_parent().remove_child(self)
	t.root.add_child(self)
	t.change_scene_to_file("res://main.tscn")
	var bad := 0
	for want: String in ["magura_sat", "pecineagu", "magura_sat"]:
		for i in 60: await t.process_frame
		var g := t.current_scene
		for i in 1500:                                       # (its squares are read on other threads)
			if g.wide.known_at(g.pos): break
			await t.process_frame
			OS.delay_msec(4)
		var ok: bool = g.place_dir.contains(want) and g.walks and g.wide.water != null and g.wide.known_at(g.pos)
		print("ok    " if ok else "BAD   ", "in ", g.place_dir, ", at ", g.pos.round())
		bad += int(not ok)
		var e := InputEventKey.new()
		e.pressed = true
		e.physical_keycode = KEY_F9
		e.keycode = KEY_F9
		g._unhandled_input(e) if g.has_method("_unhandled_input") else g._input(e)
	for i in 10: await t.process_frame
	print("bad ", bad)
	t.quit(bad)
