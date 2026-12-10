extends RefCounted
## A trial of the sea of fog (the cockpit's painted view; Adrian, 10 Dec: "over the fog the normal camera works, in
## the fog visibility is 0, it is all white, and in the fog only the LiDAR works"): high over it, its top drawn round
## the eye, white below, the sky blue above, the peaks out of it; just over its top, the land's haze as it was; at its
## top, the view closing in; deep in it near the strip, all white, the sky too, its top not drawn; the LiDAR on there:
## it sees (dark, its lines), no white; off again: white. It prints the lines, then quits (exit code 1 when something
## is off). With --out <folder>: pictures on the way.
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
	steps = [set_up,
		func() -> void: put(Vector3(6000.0, -8000.0, 4200.0), TOP, false),
		high,
		func() -> void: put(Vector3(4000.0, 1500.0, 2012.0), Vector3(0.0, -3000.0, 1990.0), false),
		over_it,
		func() -> void: put(Vector3(4000.0, 1500.0, 1990.0), Vector3(0.0, -3000.0, 1980.0), false),
		at_its_top,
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
	print("the sea of fog (its top %.0f m; the view in full, the quadcopter flown)" % c.FOG_TOP)
	game._reset(true)
	c.set_full(true)
	key(KEY_D)
	wait = 3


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
	c.set_lidar(lidar, true)
	game.refresh()
	wait = 12


func picture(name: String) -> Image:
	var img := game.get_viewport().get_texture().get_image()
	if out != "":
		img.save_png(out.path_join(name + ".png"))
	return img


## Of the view (right of the panel), between the heights given (0 the top, 1 the bottom): how much of it is white
## as the fog is, how much bluish (the sky), how much the land's green or brown, how bright it is on the whole.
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
			if p.r > 0.8 and p.g > 0.8 and p.b > 0.8 and maxf(p.r, maxf(p.g, p.b)) - minf(p.r, minf(p.g, p.b)) < 0.08:
				white += 1
			elif p.b > p.r + 0.12:
				blue += 1
			elif p.g >= p.b + 0.04:
				land += 1
	return {"white": float(white) / n, "blue": float(blue) / n, "land": float(land) / n, "light": light / n}


func high() -> void:
	print("high over it (4200 m), looking at Piatra Craiului:")
	var img := picture("fog_1_high")
	var below := share(img, 0.62, 0.95)
	var above := share(img, 0.08, 0.3)
	var middle := share(img, 0.4, 0.62)
	says("its top drawn", c._fog[0].visible)
	check("seen", c.seen_far(), 10000.0, 1e9, "m")
	check("white below", below.white, 0.6, 1.0)
	check("the sky blue above", above.blue, 0.8, 1.0)
	check("peaks out of it (land in the middle)", middle.land, 0.002, 0.5)


func over_it() -> void:
	print("just over its top (2012 m):")
	var img := picture("fog_2_over")
	says("its top drawn", c._fog[0].visible)
	check("seen", c.seen_far(), 10000.0, 1e9, "m")
	check("white below", share(img, 0.62, 0.95).white, 0.5, 1.0)
	check("the sky blue above", share(img, 0.08, 0.3).blue, 0.8, 1.0)


func at_its_top() -> void:
	print("at its top (1990 m, 10 m in):")
	picture("fog_3_its_top")
	says("its top drawn", c._fog[0].visible)
	check("seen", c.seen_far(), 3.0, 300.0, "m")
	check("the sky fogged", c._env.fog_sky_affect, 0.3, 1.0)


func deep() -> void:
	print("deep in it, near the strip (760 m):")
	var img := picture("fog_4_deep")
	says("its top not drawn", not c._fog[0].visible)
	check("seen", c.seen_far(), 0.0, 5.0, "m")
	check("the sky fogged", c._env.fog_sky_affect, 0.99, 1.0)
	var all := share(img, 0.05, 0.95)
	check("white", all.white, 0.85, 1.0)
	check("no land", all.land, 0.0, 0.02)


func deep_lidar() -> void:
	print("there, the LiDAR on:")
	var img := picture("fog_5_lidar")
	says("its top not drawn", not c._fog[0].visible)
	var all := share(img, 0.05, 0.95)
	check("white", all.white, 0.0, 0.1)
	check("dark (the LiDAR's)", all.light, 0.0, 0.5)


func deep_again() -> void:
	print("the LiDAR off again:")
	var img := picture("fog_6_again")
	check("seen", c.seen_far(), 0.0, 5.0, "m")
	check("white", share(img, 0.05, 0.95).white, 0.85, 1.0)
