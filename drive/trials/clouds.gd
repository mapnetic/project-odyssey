extends Node
## The shadows of clouds, tried: --headless --path drive --fixed-fps 60 res://trials/clouds.tscn (exit code: what went wrong)

var bad := 0


func say(ok: bool, t: String) -> void:
	print("ok    " if ok else "BAD   ", t)
	bad += int(not ok)


func _ready() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	add_child(g)
	if g.spider: g.spider.crates.fill(1)                     # (lightly laden)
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
	for m: ShaderMaterial in g.square_mats() + g.wide.below + [g.spider.skin.hull_mat, g.spider.tip_mat, g.car_mat]:
		all += 1
		var at: Variant = m.get_shader_parameter("sky_at")
		seen += int(at is Vector4 and at.w == 1.0 and m.get_shader_parameter("sky_t") == c.pic)
	say(seen == all and all > 8, "on %d of %d squares and pieces of the machine" % [seen, all])
	# a square just laid knows from its first frame what the others are told (Adrian: "squares flicker when I zoom")
	for i in 3000:                                           # (what is read at the start first)
		if not g.wide.laid.values().has(null) and g.wide.jobs.is_empty(): break
		await get_tree().process_frame
		OS.delay_msec(4)
	g.want_width = 1200.0
	var blind := 0
	var new_ := 0
	var old := {}
	for i in 1600:
		if i == 800: g.want_width = 384.0                     # (and in again)
		await get_tree().process_frame
		for k: Vector2i in g.wide.laid:
			var q: Variant = g.wide.laid[k]
			if q == null or old.get(k) == q.mat: continue
			old[k] = q.mat
			new_ += 1
			var at: Variant = q.mat.get_shader_parameter("sky_at")
			var walk: Variant = q.mat.get_shader_parameter("walk")
			blind += int(not (at is Vector4 and at.w == 1.0) or not (walk is Vector3 and walk.z > 0.0))
	say(blind == 0 and new_ > 30, "of %d squares laid while zooming out and in %d do not know of the clouds and the machine" % [new_, blind])
	say(g.wide.mid != null and g.wide.below.size() == 2, "the whole place lies under them")
	c.on = false
	for i in 3: await get_tree().process_frame
	say((g.square_mats()[0].get_shader_parameter("sky_at") as Vector4).w == 0.0, "K: without them")
	print("bad: ", bad)
	get_tree().quit(bad)
