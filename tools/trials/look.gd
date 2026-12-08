extends RefCounted
## A trial: the game started, a few moments flown without hands, a picture of each saved; then it quits.
##   godot --path godot -- --trial <this file's full path> [--out <folder>]
## (under a virtual screen: xvfb-run -a -s "-screen 0 1600x900x24" godot --path godot --rendering-driver opengl3 ...)

var out := "user://"
var shots: Array = []               # [name, what to do before it]
var n := -1
var wait := 0


func start(game: Node) -> void:
	game._set_craft(false)          # (the glider, the drone to be: the mother probe has mother.gd)
	var args := OS.get_cmdline_user_args()
	var at := args.find("--out")
	if at >= 0 and at + 1 < args.size():
		out = args[at + 1]
	var g: Object = game.glider
	var sc: Object = game.scene
	var m: Control = game.rts_map
	shots = [
		["1_strip", func() -> void: pass],
		["2_whole", func() -> void:
			m.show_whole()],
		["3_climb", func() -> void:                 # full throttle from the strip, 60 s
			game._reset(false)
			for i in 50 * 75:
				g.step(0.02, 1, 0, 0, false)
			m.set_follow(true)
			print("after 75 s of full throttle: state %d, %d m above the ground, %d km/h, climb %.2f m/s, fuel %.1f L" % [
					g.state, roundi(g.agl()), roundi(g.v * 3.6), g.vz, g.fuel])],
		["4_circling", func() -> void:              # in the thermal nearest the strip, banked, the engine off, 5 minutes
			var st: Dictionary = sc.strip
			var best: Dictionary = sc.thermals[0]
			for t: Dictionary in sc.thermals:
				if Vector2(t.x - st.x, t.y - st.y).length() < Vector2(best.x - st.x, best.y - st.y).length():
					best = t
			game._reset(true)
			g.x = best.x; g.y = best.y + 49.0; g.hdg = PI / 2.0; g.z = best.z + 600.0; g.v = 24.0; g.vset = 24.0
			for i in 80:
				g.step(0.02, 0, 1, 0, false)
			var z0: float = g.z
			for i in 50 * 300:
				g.step(0.02, 0, 0, 0, false)
			m.set_follow(true)
			print("circling 5 min in the %.1f m/s thermal by the strip: bank %d, gained %d m, air %s" % [
					best.w, roundi(rad_to_deg(g.bank)), roundi(g.z - z0), str(g.air)])],
		["5_behind", func() -> void:                # where the land hides it most from the map's eye: faint behind the mountain
			var best := Vector3.ZERO
			var most := 0.0
			var x := -6000.0
			while x <= 8000.0:
				var y := -4000.0
				while y <= 6000.0:
					var z: float = sc.ground_at(x, y) + 100.0
					var c: float = m.cover(x, y, z)
					if c > most:
						most = c
						best = Vector3(x, y, z)
					y += 200.0
				x += 200.0
			game._reset(true)
			g.x = best.x; g.y = best.y; g.z = best.z
			m.clear_trail()
			m.note()
			m.set_follow(true)
			m.zoom(m.zoom_max / m.view_s, m.size / 2.0)
			m.centre_on(m.probe_px())
			print("behind the mountain (%d m of it nearer the eye): the glider at %d m, seen %.2f" % [roundi(most), roundi(g.z), m.seen_part])],
		["6_crest", func() -> void:                 # the same place, climbed until it stands half over the crest
			while m.seen_part < 0.4 and g.z < 4000.0:
				g.z += 5.0
				m.note()
			m.clear_trail()
			m.set_follow(true)
			print("half over the crest at %d m: seen %.2f" % [roundi(g.z), m.seen_part])],
		["7_final", func() -> void:                 # on the way down to the strip, 1.5 km before it: the seat's view of it
			var st: Dictionary = sc.strip
			var h := deg_to_rad(st.heading + 180.0)
			game._reset(true)
			g.x = st.x - sin(h) * (st.length / 2.0 + 1500.0); g.y = st.y - cos(h) * (st.length / 2.0 + 1500.0)
			g.z = st.z + 130.0; g.hdg = h; g.v = 26.0; g.vset = 26.0
			for i in 25:
				g.step(0.02, 0, 0, 0, true)
			m.set_follow(true, true)],
		["8_wall", func() -> void:                  # along the north-western wall, under its crest
			game._reset(true)
			g.x = -4700.0; g.y = -2200.0; g.z = 1750.0; g.hdg = deg_to_rad(215.0)
			for i in 25:
				g.step(0.02, 0, 0, 0, false)
			m.set_follow(true, true)],
		["9_seat_full", func() -> void:             # the same moment, the cockpit view filling the picture
			game.cockpit.set_full(true)],
	]


func tick(game: Node, _delta: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait == 0:
			var img: Image = game.get_viewport().get_texture().get_image()
			img.save_png(out.path_join(shots[n][0] + ".png"))
			if game.cockpit.visible:        # and the view from the seat alone, pixel for pixel
				game.cockpit.sub.get_texture().get_image().save_png(out.path_join(shots[n][0] + "_seat.png"))
		return true
	n += 1
	if n >= shots.size():
		game.get_tree().quit()
		return true
	shots[n][1].call()
	game.refresh(1.0)
	wait = 4
	return true
