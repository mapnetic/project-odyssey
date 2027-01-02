extends Node
## A map made in the studio as a place to play in (tools/life.py): --headless --path drive --fixed-fps 60 res://trials/life.tscn -- --harta <folder> --place <its map>

var bad := 0


func say(ok: bool, t: String) -> void:
	print(("ok    " if ok else "BAD   ") + t)
	bad += int(not ok)


func _ready() -> void: _go.call_deferred()


func _go() -> void:
	var t := get_tree()
	get_parent().remove_child(self)
	t.root.add_child(self)
	t.change_scene_to_file("res://main.tscn")
	for i in 60: await t.process_frame
	var g := t.current_scene
	var s: RefCounted = g.spider
	var d: Dictionary = g.place.d
	g.plan.anew()
	g.plan.gate()
	var begin := Vector2(d.begin[0], d.begin[1])
	say(g.pos.distance_to(begin) < 2.0, "a game begins at %s" % begin)
	# the bunker
	var b: RefCounted = g.plan.bunker
	say(b.here and b.pos.distance_to(begin) < 170.0, "the bunker is %.0f m from there" % b.pos.distance_to(begin))
	b.key(KEY_F11)
	for i in 120: await t.process_frame
	say(b.near(), "F11: before its doors")
	g.plan.key(KEY_E)
	say(b.asking, "E: it asks which parts")
	b._close()
	# what is found
	var f: RefCounted = g.plan.finds
	say(f.all.size() > 2, "%d things to find" % f.all.size())
	var got := 0
	for one: Dictionary in f.all:
		g.pos = one.pos + Vector2(20, 0)
		s.put()
		for i in 3: await t.process_frame
		f.take()
		if one.kind == "mast":
			for i in 300:
				await t.process_frame
				if one.got: break
		got += int(one.got)
		f.card.visible = false
	say(got == f.all.size(), "each can be taken: %d" % got)
	# the water
	var w: RefCounted = g.wide.water
	say(w != null and w.blocks != "", "it has its streams")
	s.to_water()
	for i in 60: await t.process_frame
	var ford := Vector2(d.ford[0], d.ford[1])
	w.put(0.0)
	var low: float = w.across(ford)
	w.put(3.0)
	var top: float = w.across(ford)
	say(low < 0.6 and top > low + 0.8, "F8, the stream: %.1f m, in flood %.1f" % [low, top])
	g.pos = ford
	s.put()
	for i in 90: await t.process_frame
	say(s.wet > w.FORD and w.pace(s.wet) < 0.9, "the machine stands in %.1f m of it, slowed to %.2f" % [s.wet, w.pace(s.wet)])
	say(g.pos.distance_to(ford) > 0.05 and (g.pos - ford).dot(w.run(ford)) > 0, "and pushed down the stream: %.2f m" % g.pos.distance_to(ford))
	var last := 0
	var more := true
	var said := []
	for k in 7:
		w.put(k * 0.5)
		var n := 0
		for y in range(-60, 61, 2): for x in range(-60, 61, 2): n += int(w.depth(ford + Vector2(x, y)) > 0.1)
		more = more and n >= last
		last = n
		said.append(n * 4)
	say(more, "it spreads as it rises, m2 round there: %s" % [said])
	w.put(0.0)
	w.change()
	say(w.to == 3.0, "O: it rises")
	w.live(30.0)
	say(not w.busy() and w.now == 3.0, "and is a flood in half a minute")
	for i in 900:
		await t.process_frame
		OS.delay_msec(4)
		if i > 60 and not g.wide.laid.values().has(null) and g.wide.jobs.is_empty(): break
	var told := 0
	for q: Variant in g.wide.laid.values(): told += int(q != null and q.mat.get_shader_parameter("water_t") != null)
	say(told > 0, "%d squares show it, %d blocks read" % [told, w.held.size()])
	print("bad ", bad)
	t.quit(bad)
