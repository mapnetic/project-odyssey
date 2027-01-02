extends Node
## How the hull leans, up a hill, down it and along it, walking: it follows the slope, no steeper: --headless --path drive --fixed-fps 60 res://trials/lean.tscn

func _ready() -> void: _go.call_deferred()


func _go() -> void:
	var t := get_tree()
	get_parent().remove_child(self)
	t.root.add_child(self)
	t.change_scene_to_file("res://main.tscn")
	for i in 120: await t.process_frame
	var g := t.current_scene
	var bad := 0
	var hills := []                                          # open slopes of 12 to 22 degrees, 60 m of them
	for y in range(-1000, 1000, 40):
		for x in range(-900, 900, 40):
			var p := Vector2(x, y)
			if hills.size() >= 4 or not g.wide.known_at(p): continue
			var sl: Vector2 = g.place.slope_at(p)
			if sl.length() < 0.22 or sl.length() > 0.40: continue
			var d := sl.normalized()
			var rise: float = (g.place.z_at(p + d * 35.0) - g.place.z_at(p - d * 35.0)) / 70.0
			if absf(rise - sl.length()) > 0.05 or g.place.wood and g.place.wood.at(p, 45.0, 0.0).size() > 0: continue
			if hills.all(func(h: Array) -> bool: return h[0].distance_to(p) > 200.0): hills.append([p, d])
	for h: Array in hills:
		for way: Array in [["up", 0.0], ["down", PI], ["along", PI / 2]]:
			g.pos = h[0] - (h[1] as Vector2).rotated(way[1]) * 25.0
			g.yaw = (h[1] as Vector2).rotated(way[1]).angle()
			g.vel = Vector2.ZERO
			g.at = Vector2(g.pos.x, g.pos.y * 0.573576436 + g.place.z_at(g.pos) * 0.819152044)
			g.spider.put()
			var off := 0.0
			var most := 0.0
			var n := 0
			var s := 0.0
			for i in 480:
				g.spider.step(1.0 / 60.0, 1.0, 0.0, 0.0, false)
				if i < 120: continue
				var fwd := Vector2.from_angle(g.yaw)
				var real: float = atan((g.place.z_at(g.pos + fwd * 14.0) - g.place.z_at(g.pos - fwd * 14.0)) / 28.0)
				off += g.spider.tip.x - real
				most = maxf(most, absf(g.spider.tip.x) - absf(real))
				s += real
				n += 1
			var over := rad_to_deg(off / n)
			var ok := rad_to_deg(most) < 6.0
			bad += int(not ok)
			print("ok    " if ok else "BAD   ", "%s %s: slope %.0f deg, hull %.0f, at most %.0f steeper than the ground" % [h[0], way[0], rad_to_deg(s / n), rad_to_deg(s / n) + over, rad_to_deg(most)])
			await t.process_frame
	print("bad ", bad, " of ", hills.size() * 3)
	t.quit(bad)
