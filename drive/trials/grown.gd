extends Node
## A game kept goes on when tiles come to its map (tools/join.py): run on the map before, then, with `after`, on the map after:
## --headless --path drive --fixed-fps 60 res://trials/grown.tscn -- --harta <folder> --place <its map> [after]

func _ready() -> void: _go.call_deferred()

func _go() -> void:
	var t := get_tree()
	get_parent().remove_child(self)
	t.root.add_child(self)
	t.change_scene_to_file("res://main.tscn")
	for i in 90: await t.process_frame
	var g := t.current_scene
	var file := "user://grown_trial.save"
	var at := "user://grown_trial.at"
	var bad := 0
	if not OS.get_cmdline_user_args().has("after"):
		for h in g.spider.homes.size() / 6: if h % 3 == 0: g.plan.known[h] = 1.0
		g.pos += Vector2(3, 4)
		var f := FileAccess.open(at, FileAccess.WRITE)
		f.store_var([g.pos, g.plan.known.keys().map(func(h: int) -> Vector2: return g.plan._at_home(h)), g.spider.homes.size() / 6, g.wide.known.size()])
		f.close()
		bad = int(not g.plan.save(file))
		print("kept: %d houses found of %d, %d squares" % [g.plan.known.size(), g.spider.homes.size() / 6, g.wide.known.size()])
	else:
		var was: Array = FileAccess.open(at, FileAccess.READ).get_var()
		var ok: bool = g.plan.load_(file)
		var now: Array = g.plan.known.keys().map(func(h: int) -> Vector2: return g.plan._at_home(h))
		var same: bool = now.size() >= was[1].size() * 0.95 and now.all(func(p: Vector2) -> bool: return was[1].any(func(q: Vector2) -> bool: return p.distance_to(q) < 0.3))
		bad = int(not ok) + int(not same) + int(g.pos.distance_to(was[0]) > 0.1) + int(g.wide.known.size() <= was[3])
		print("gone on: %s, houses found %d as before %s, of %d -> %d, squares %d -> %d, where it stood %s" % [ok, now.size(), same, was[2], g.spider.homes.size() / 6, was[3], g.wide.known.size(), g.pos.distance_to(was[0]) < 0.1])
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file)); DirAccess.remove_absolute(ProjectSettings.globalize_path(at))
	print("bad ", bad)
	t.quit(bad)
