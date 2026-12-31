extends Node
## The shadows of clouds, tried: --headless --path drive --fixed-fps 60 res://trials/clouds.tscn (exit code: what went wrong)

var bad := 0


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func _ready() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	add_child(g)
	for i in 30: await get_tree().process_frame
	var c = g.clouds
	var n := 0
	var full := 0
	var edge := 0
	for y in c.N:
		for x in c.N:
			var v: float = c.im.get_pixel(x, y).r
			full += int(v > 0.5); n += 1
			edge = maxi(edge, int(255.0 * absf(v - c.im.get_pixel((x + 1) % c.N, y).r)))
	say(full > n * 0.15 and full < n * 0.45, "%d%% of the land lies under a cloud" % roundi(100.0 * full / n))
	say(edge < 80, "their edges are soft, also where the picture repeats: %d of 255 at most a dot" % edge)
	var was: Vector2 = c.gone
	for i in 600: await get_tree().process_frame
	var way: float = (c.gone - was).length()
	say(way > 5.0, "they go with the wind: %.0f m" % way)
	for i in 3000:
		if g.square_mats().size() >= 8: break
		await get_tree().process_frame
	await get_tree().process_frame
	var seen := 0
	var all := 0
	for m: ShaderMaterial in g.square_mats() + [g.spider.skin.hull_mat, g.spider.tip_mat, g.car_mat]:
		all += 1
		var at: Variant = m.get_shader_parameter("sky_at")
		seen += int(at is Vector4 and at.w == 1.0 and m.get_shader_parameter("sky_t") == c.pic)
	say(seen == all and all > 8, "on %d of %d squares and pieces of the machine" % [seen, all])
	c.on = false
	for i in 3: await get_tree().process_frame
	say((g.square_mats()[0].get_shader_parameter("sky_at") as Vector4).w == 0.0, "K: without them")
	print("bad: ", bad)
	get_tree().quit(bad)
