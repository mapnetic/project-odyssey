extends Node
## A place made by tools/game_tiles.py, tried: F9 reaches it, the machine walks over it, its houses and pictures are there, F9 goes on to the village:
## --headless --path drive --fixed-fps 60 res://trials/made.tscn -- --harta <folder> (exit code: what went wrong)

var bad := 0


func _ready() -> void: _go.call_deferred()


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func key(g: Node, k: int, down := true) -> void:
	var e := InputEventKey.new()
	e.pressed = down
	e.physical_keycode = k
	e.keycode = k
	Input.parse_input_event(e)


func _go() -> void:
	var t := get_tree()
	get_parent().remove_child(self)
	t.root.add_child(self)
	t.change_scene_to_file("res://main.tscn")
	for i in 60: await t.process_frame
	var all: PackedStringArray = t.current_scene.places()
	say(not all.is_empty() and not all[-1].begins_with("res://"), "places: %s" % [all])
	for n in all.size():
		var g := t.current_scene
		for i in 1500:
			if g.wide.known_at(g.pos): break
			await t.process_frame
			OS.delay_msec(4)
		say(g.place_dir == all[n] and g.walks and g.wide.known_at(g.pos), "in %s, at %s, %d squares" % [g.place_dir, g.pos.round(), g.wide.known.size()])
		if not all[n].begins_with("res://"):
			var at: Vector2 = g.pos
			key(g, KEY_W)
			for i in 600: await t.process_frame
			key(g, KEY_W, false)
			say(g.pos.distance_to(at) > 15.0 and is_finite(g.spider.z), "it walks: %.0f m in 10 s, %.1f m over the ground" % [g.pos.distance_to(at), g.spider.z - g.place.z_at(g.pos)])
			say(g.spider.homes.size() / 6 > 0 and g.plan.file.contains(g.place_dir.get_file()) and not g.plan.file.contains("res:"), "%d houses stand in the way, kept in %s" % [g.spider.homes.size() / 6, g.plan.file])
			for k: int in [KEY_F8, KEY_F10, KEY_F11, KEY_O, KEY_L, KEY_P, KEY_P, KEY_E, KEY_TAB, KEY_TAB]:          # (what is not here says so, and nothing breaks)
				key(g, k)
				for i in 5: await t.process_frame
				key(g, k, false)
				for i in 5: await t.process_frame
			say(is_instance_valid(g) and g.wide.known_at(g.pos), "the keys of what is not here do no harm")
		key(t.current_scene, KEY_F9)
		for i in 5: await t.process_frame
		key(t.current_scene, KEY_F9, false)
		for i in 60: await t.process_frame
	say(t.current_scene.place_dir == all[0], "and the first again")
	for i in 10: await t.process_frame
	print("bad ", bad)
	t.quit(bad)
