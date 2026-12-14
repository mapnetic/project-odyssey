extends RefCounted
## A trial of the sea of fog (the cockpit's painted view; Adrian, 10 Dec: "over the fog the normal camera works, in
## the fog visibility is 0, it is all white, and in the fog only the LiDAR works"; then "a bit 3D, waves that move",
## and "two worlds drawn apart"): its swells (tens of metres, moving; the game's own reckoning of them as the graphics
## card draws them); high over it, its top drawn round the eye, white below, the sky blue above, no land (all of it under
## it),
## the land under it not drawn; just over its top, the land's haze as it was; at its top, the view closing in, all the
## land drawn; a swell passing over the eye; going down in it, the light falling (the bible; Adrian, 12 Dec: "do the
## light that dies out in the fog"): halfway down to the ground a cold grey, deep in it near the strip a heavy gloom,
## the sky too, nothing drawn; the LiDAR on there: it sees (dark, its lines), all the land; off again: the gloom. It prints the lines, then quits (exit
## code 1 when something is off). With --out <folder>: pictures on the way.
##   godot --path godot --rendering-driver opengl3 -- --trial <this file's full path> [--out <folder>]
## (a screen is needed: on a machine without one, under xvfb-run)

var bad := 0
var game: Node
var c: Control
var frames := 0
var out := ""
var steps: Array[Callable] = []
var wait := 0
const TOP := Vector3(-2987.0, -1457.0, 2227.0)   # (Piatra Craiului's top, out of the fog)
const STRIP := Vector3(6800.0, 2200.0, 760.0)    # (near the strip, deep in it)
const OVER := Vector2(4000.0, 1500.0)            # (over the fog, east of the ridge)
const CLOCK := 100.0                             # s: its swells as at this time
var _bake: SubViewport


func check(what: String, value: float, lo: float, hi: float, unit := "") -> void:
	var ok := value >= lo and value <= hi
	if not ok:
		bad += 1
	print("  %s %s: %.3f %s (should be %s to %s)" % ["ok  " if ok else "OFF ", what, value, unit, lo, hi])


func says(what: String, ok: bool, detail := "") -> void:
	if not ok:
		bad += 1
	print("  %s %s%s" % ["ok  " if ok else "OFF ", what, (": " + detail) if detail != "" else ""])


func key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		game.get_viewport().push_input(e)


func start(a_game: Node) -> void:
	game = a_game
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	c = game.cockpit
	c.set_photo(false)                  # (the drawn sky: its colours are what these checks know; the photo's, K)
	steps = [set_up, field, swells, gpu_bake, as_drawn,
		func() -> void: put(Vector3(6000.0, -8000.0, 4200.0), TOP, false),
		high,
		func() -> void: toward_sun(8.0), func() -> void: at_hour(8.0),
		func() -> void: toward_sun(12.0), func() -> void: at_hour(12.0),
		func() -> void: toward_sun(16.0), func() -> void: at_hour(16.0),
		func() -> void: c.set_hour(8.0),
		func() -> void: put(Vector3(OVER.x, OVER.y, top_at(OVER) + 12.0), Vector3(0.0, -3000.0, 1990.0), false),
		over_it,
		func() -> void: put(Vector3(OVER.x, OVER.y, top_at(OVER) - 10.0), Vector3(0.0, -3000.0, 1980.0), false),
		at_its_top,
		passing,
		func() -> void: c.fog_clock = CLOCK,
		func() -> void: var g: float = game.scene.surface_at(STRIP.x, STRIP.y); var m := Vector3(STRIP.x, STRIP.y,
				(g + top_at(Vector2(STRIP.x, STRIP.y))) / 2.0); put(m, m + Vector3(100.0, 100.0, -60.0), false),
		halfway,
		func() -> void: put(STRIP, STRIP + Vector3(100.0, 100.0, -60.0), false),
		deep,
		func() -> void: put(STRIP, STRIP + Vector3(100.0, 100.0, -60.0), true),
		deep_lidar,
		func() -> void: put(STRIP, STRIP + Vector3(100.0, 100.0, -60.0), false),
		deep_again]


func tick(_game: Node, _delta: float) -> bool:   # (the game held: the quadcopter put where it is to be)
	frames += 1
	if frames < 3:
		return false
	if wait > 0:
		wait -= 1
		game.refresh()
		return true
	if steps.is_empty():
		print("the trial: %s" % ("all as it should be" if bad == 0 else "%d off" % bad))
		game.get_tree().quit(1 if bad else 0)
		return true
	var s: Callable = steps.pop_front()
	s.call()
	return true


func set_up() -> void:
	print("the sea of fog (its top varying, fog.json; the view in full, the quadcopter flown)")
	game._reset(true)
	c.set_full(true)
	c.fog_clock = CLOCK
	key(KEY_D)
	wait = 3


func top_at(at: Vector2) -> float:      # its top there, as its swells are at its clock now
	c._fog_t = c.fog_clock
	return c.fog_top_at(at.x, at.y)


func field() -> void:                   # (Adrian: "cover the crests completely, nothing seen, but the waves stay")
	print("its top, varying (fog.json: over all of the land, following it in broad swells):")
	var sc: Object = game.scene
	says("read", not sc.fog.is_empty(), "%d by %d points" % [int(sc.fog.nx), int(sc.fog.ny)] if not sc.fog.is_empty() else "none")
	var r: Vector3 = game.ridge_top
	var out := 0
	var n := 0
	var all_out := 0
	var all_n := 0
	var low := INF
	var high := -INF
	var least := INF                    # (its top over the ground, at the least)
	for i in range(0, sc.g_ny, 3):
		for j in range(0, sc.g_nx, 3):
			var x: float = sc.g_x0 + j * sc.g_cell
			var y: float = sc.g_y1 - i * sc.g_cell
			var b: float = c.fog_base(x, y)
			var o := 1 if sc.ground_at(x, y) > b else 0
			all_out += o
			all_n += 1
			least = minf(least, b - sc.ground_at(x, y))
			low = minf(low, b)
			high = maxf(high, b)
			if Vector2(x - r.x, y - r.y).length() <= 5000.0:
				out += o
				n += 1
	says("over all of the land", c.fog_covers and all_out == 0 and out == 0, "none of %d places out" % all_n)
	check("over the ground at the least (over its lowest swells too: FOG_LOW)", least, c.FOG_LOW + 10.0, 300.0, "m")
	check("its top, lowest", low, 200.0, 1500.0, "m")
	check("its top, highest", high, 2000.0, 3400.0, "m")
	check("over Piatra Craiului's top", c.fog_base(r.x, r.y) - r.z, 60.0, 900.0, "m")


func swells() -> void:
	print("its swells (the game's own reckoning, over 8 km by 8 km):")
	var tops: Array[float] = []
	var moved := 0.0
	for i in 21:
		for j in 21:
			var at := OVER + Vector2(j - 10, i - 10) * 400.0
			c.fog_clock = CLOCK
			var h: float = top_at(at) - c.fog_base(at.x, at.y)
			tops.append(h)
			c.fog_clock = CLOCK + 10.0
			moved += absf(top_at(at) - c.fog_base(at.x, at.y) - h) / 441.0
	c.fog_clock = CLOCK
	var mean := 0.0
	for h in tops:
		mean += h / tops.size()
	check("their top on the whole, over its field's", mean, -6.0, 6.0, "m")
	check("high to low", tops.max() - tops.min(), 20.0, 70.0, "m")
	check("lowest, over its lowest kept (FOG_LOW)", tops.min(), -c.FOG_LOW, 0.0, "m")
	check("in 10 s, a place's top rises or falls (on the whole)", moved, 1.5, 15.0, "m")


func gpu_bake() -> void:                # (the graphics card's swells at 64 places, as the shaders draw them)
	put(Vector3(6000.0, -8000.0, 4200.0), TOP, false)
	_bake = SubViewport.new()
	_bake.size = Vector2i(64, 1)
	_bake.disable_3d = true
	_bake.transparent_bg = false
	_bake.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(64, 1)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
#include "res://shaders/fog_top.gdshaderinc"
uniform vec2 first;
uniform vec2 per;
void fragment() {
	vec2 p = first + per * floor(FRAGCOORD.x);
	float v = clamp((fog_base(p) + fog_swell(p, 0.0).x) / 4096.0, 0.0, 1.0) * 255.0;   // (its whole top: 3 bytes)
	float a = floor(v);
	float b = floor(fract(v) * 255.0);
	COLOR = vec4(a / 255.0, b / 255.0, fract(fract(v) * 255.0), 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("first", Vector2(-9000.0, -6000.0))
	m.set_shader_parameter("per", Vector2(173.3, 97.1))
	rect.material = m
	_bake.add_child(rect)
	game.add_child(_bake)


func as_drawn() -> void:
	print("its swells as the graphics card draws them:")
	var img := _bake.get_texture().get_image()
	var off := 0.0
	for i in 64:
		var p := img.get_pixel(i, 0)
		var gpu := (roundf(p.r * 255.0) + (roundf(p.g * 255.0) + p.b) / 255.0) / 255.0 * 4096.0
		var cpu: float = top_at(Vector2(-9000.0, -6000.0) + Vector2(173.3, 97.1) * i)
		off = maxf(off, absf(gpu - cpu))
	check("the game's own reckoning off theirs, at most", off, 0.0, 0.05, "m")
	_bake.queue_free()


func put(at: Vector3, look: Vector3, lidar: bool) -> void:   # (the quadcopter there, hovering, the eye on look)
	var q: Object = game.quad
	q.falling = false
	q.spinning = 0.0
	q.braking = false
	q.state = 1
	q.x = at.x
	q.y = at.y
	q.z = at.z
	q.v = 0.0
	q.vz = 0.0
	q.throttle = 0.0
	var d := look - at
	c.aim_yaw = atan2(d.x, d.y)
	c.aim_pitch = atan2(d.z, Vector2(d.x, d.y).length())
	q.hdg = c.aim_yaw
	game._set_lidar(lidar, true)        # (its own window, over the desk: the pictures)
	game.lidar_win.set_maxed(lidar)
	game.refresh()
	wait = 12


func picture(name: String) -> Image:
	var img := game.get_viewport().get_texture().get_image()
	if out != "":
		img.save_png(out.path_join(name + ".png"))
	return img


## Of the view (right of the panel), between the heights given (0 the top, 1 the bottom): how much of it is the
## fog's (white, or the cool blue-grey of its hollows), how much bluish (the sky), how much the land's green or brown, how bright it is on the whole.
func share(img: Image, top: float, bottom: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var white := 0
	var blue := 0
	var land := 0
	var light := 0.0
	var n := 0
	for y in range(int(top * h), int(bottom * h), 4):
		for x in range(int(0.25 * w), int(0.95 * w), 4):
			var p := img.get_pixel(x, y)
			n += 1
			light += p.get_luminance()
			if p.b > p.r + 0.17:            # (the sky)
				blue += 1
			elif minf(p.r, minf(p.g, p.b)) > 0.55 and maxf(p.r, maxf(p.g, p.b)) - minf(p.r, minf(p.g, p.b)) < 0.2:
				white += 1                      # (its white: the warm of its sides lit by a low sun, the cool
			                                    # blue-grey of its hollows)
			elif p.g >= p.b + 0.04:
				land += 1
	return {"white": float(white) / n, "blue": float(blue) / n, "land": float(land) / n, "light": light / n}


func high() -> void:
	print("high over it (4200 m), looking at Piatra Craiului:")
	var img := picture("fog_1_high")
	var below := share(img, 0.62, 0.95)
	var above := share(img, 0.08, 0.3)
	var middle := share(img, 0.4, 0.62)
	says("its top drawn", c._fog.visible)
	says("the land under its lowest not drawn (two worlds)", c._under_fog.size() > 0
			and c._under_fog.all(func(m: MeshInstance3D) -> bool: return not m.visible), "%d pieces" % c._under_fog.size())
	check("seen", c.seen_far(), 10000.0, 1e9, "m")
	check("white below", below.white, 0.6, 1.0)
	check("the sky blue above", above.blue, 0.6, 1.0)   # (a low morning sun: its horizon warmer, paler)
	check("no land seen (all of it under it)", middle.land, 0.0, 0.0005)
	says("none of the painted land drawn", c._ground.all(func(m: MeshInstance3D) -> bool: return not m.visible)
			and not c._beyond.visible and not c._near.visible, "%d pieces" % c._ground.size())


func toward_sun(h: float) -> void:     # (high over it, the eye towards the sun, a little down, at that hour)
	c.set_hour(h)
	var at := Vector3(6000.0, -8000.0, 4200.0)
	var way := Vector2(c.to_sun.x, c.to_sun.y).normalized()
	put(at, at + Vector3(way.x * 20000.0, way.y * 20000.0, -2400.0), false)


func at_hour(h: float) -> void:        # (the time of day: the sun's path, its light on the fog)
	print("at %02d:00, high over it, towards the sun:" % roundi(h))
	var img := picture("fog_7_hour_%02d" % roundi(h))
	var up := rad_to_deg(asin(c.to_sun.z))
	check("the sun up", up, 10.0 if h != 12.0 else 34.0, 16.0 if h != 12.0 else 40.0, "degrees")
	check("towards the sun: the fog bright", share(img, 0.62, 0.95).light, 0.6, 1.0)
	var shade: Image = c._shade_bake.get_texture().get_image()
	var dark := 0
	var n := 0
	for y in range(0, shade.get_height(), 8):
		for x in range(0, shade.get_width(), 8):
			n += 1
			if shade.get_pixel(x, y).r > 0.5:
				dark += 1
	print("    (its shade: %d by %d, %.3f of it dark)" % [shade.get_width(), shade.get_height(), float(dark) / n])


func over_it() -> void:
	print("just over its top (12 m over it):")
	var img := picture("fog_2_over")
	check("the eye in it (below 0: over it; the eye 1 m over the quadcopter)", c.fog_deep, -13.5, -12.5, "m")
	says("its top drawn", c._fog.visible)
	check("seen", c.seen_far(), 10000.0, 1e9, "m")
	check("white below", share(img, 0.62, 0.95).white, 0.5, 1.0)
	check("the sky blue above", share(img, 0.08, 0.3).blue, 0.6, 1.0)   # (its mounds round it higher now)


func at_its_top() -> void:
	print("at its top (10 m in):")
	picture("fog_3_its_top")
	says("its top drawn", c._fog.visible)
	says("between the two worlds: all the land drawn", c.camera.cull_mask == c.CAMERA_LAYERS
			and c._under_fog.all(func(m: MeshInstance3D) -> bool: return m.visible))
	check("seen", c.seen_far(), 3.0, 300.0, "m")
	check("the sky fogged", c._env.fog_sky_affect, 0.3, 1.0)


func passing() -> void:                 # (the eye held 3 m over its top; later a swell over it)
	print("a swell passing over the eye (held where it is):")
	var z := top_at(OVER) + 3.0
	var later := -1.0
	for k in range(1, 720):
		c.fog_clock = CLOCK + k * 0.5
		if top_at(OVER) > z + 6.0:
			later = c.fog_clock
			break
	says("one rises over it within 6 minutes", later > 0.0, "%.1f s on" % (later - CLOCK))
	c.fog_clock = CLOCK
	put(Vector3(OVER.x, OVER.y, z), Vector3(0.0, -3000.0, z - 20.0), false)
	wait = 0
	var before: float = c.fog_deep
	if later > 0.0:
		c.fog_clock = later
	game.refresh()
	check("first, over it", before, -4.5, -3.5, "m")
	check("then in it", c.fog_deep, 4.0, 40.0, "m")
	check("seen, then", c.seen_far(), 0.5, 300.0, "m")


func deep() -> void:
	print("deep in it, near the strip (760 m, %d m over the ground):" % roundi(STRIP.z - game.scene.surface_at(STRIP.x, STRIP.y)))
	var img := picture("fog_4_deep")
	says("its top not drawn", not c._fog.visible)
	says("nothing of the painted world drawn (two worlds)", c.camera.cull_mask == 0)
	check("seen", c.seen_far(), 0.0, 5.0, "m")
	check("the sky fogged", c._env.fog_sky_affect, 0.99, 1.0)
	var all := share(img, 0.05, 0.95)
	check("a heavy gloom: how bright", all.light, 0.0, 0.1)
	check("all of it one (no land, no sky)", all.land + all.blue, 0.0, 0.02)
	check("the gloom's coolness (blue over red)", c._env.fog_light_color.b - c._env.fog_light_color.r, 0.005, 0.05)


func halfway() -> void:
	print("halfway down in it, near the strip (%d m under its top):" % roundi(c.fog_deep))
	var img := picture("fog_3b_halfway")
	says("nothing of the painted world drawn", c.camera.cull_mask == 0)
	var all := share(img, 0.05, 0.95)
	check("a cold grey: how bright", all.light, 0.3, 0.6)
	check("all of it one (no land, no sky)", all.land + all.blue, 0.0, 0.02)
	check("its coolness (blue over red)", c._env.fog_light_color.b - c._env.fog_light_color.r, 0.05, 0.15)


func deep_lidar() -> void:
	print("there, the LiDAR on:")
	var img := picture("fog_5_lidar")
	var f: Control = game.lidar_feed
	says("its window drawn, under no fog (the LiDAR sees through it)", f.live() and not f.env.fog_enabled
			and f.camera.cull_mask & c.Lidar.LAYER != 0)
	says("all its land drawn", c._ground_l.all(func(m: MeshInstance3D) -> bool: return m.visible))
	says("the camera's picture still deep in the fog", c.camera.cull_mask == 0)
	var all := share(img, 0.05, 0.95)
	check("white", all.white, 0.0, 0.1)
	check("dark (the LiDAR's)", all.light, 0.0, 0.5)


func deep_again() -> void:
	print("the LiDAR off again:")
	var img := picture("fog_6_again")
	check("seen", c.seen_far(), 0.0, 5.0, "m")
	check("the gloom again: how bright", share(img, 0.05, 0.95).light, 0.0, 0.1)
