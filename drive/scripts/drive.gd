extends Node3D
## The drive probe (Adrian, 25 Dec 2026: "I think this would suit a game with a car in which you drive on the road"): a
## car on painted-map's picture of a real place at 0.1 m a pixel. The picture stays a picture: the car is a small 3D
## model in front of it, drawn by the same parallel view, and the shaders hide it behind the trees and houses, open them
## round it, light it by the shade it stands in, and lay its shadow on the ground.
##   godot --path drive -- [--place <folder>] [--width <m>] [--auto <seconds> <folder for pictures, or -> [--from <point of the loop>]]

const Place := preload("res://scripts/place.gd")
const Wide := preload("res://scripts/wide.gd")
const Plan := preload("res://scripts/plan.gd")
const Clouds := preload("res://scripts/clouds.gd")
const CarMesh := preload("res://scripts/car_mesh.gd")
const Jeep := preload("res://scripts/jeep_mesh.gd")
const Truck := preload("res://scripts/truck_mesh.gd")
const Spider := preload("res://scripts/spider.gd")
const PLACE_SUN := Vector3(2.35, 1.95, 1.42)     # (day.gd's table, about the hour the picture was drawn for)
const PLACE_SKY := Vector3(0.78, 0.88, 1.08)
const Lidar := preload("res://scripts/lidar.gd")
const Painted := preload("res://scripts/painted.gd")
const Bake := preload("res://scripts/bake.gd")
const Meter := preload("res://scripts/meter.gd")
const FpsTest := preload("res://scripts/fps_test.gd")
const Motor := preload("res://scripts/motor.gd")
const Hold := preload("res://scripts/hold.gd")
const Sound := preload("res://scripts/sound.gd")
const Things := preload("res://scripts/things.gd")
const Dash := preload("res://scripts/dash.gd")
const Crew := preload("res://scripts/crew.gd")
const Archive := preload("res://scripts/archive.gd")
const Charger := preload("res://scripts/charger.gd")
const Goal := preload("res://scripts/goal.gd")
const Drone := preload("res://scripts/drone.gd")
const Now := preload("res://scripts/now.gd")

var jeep := true                         # the courier's off-road car; false (--saloon, and with all that sleeps): the old saloon
var truck := false                       # the truck instead of it (--car: not), in the large place alone
var shift_at := []
var press_at := []
var from_gate := false
var build_at := []
var fold_ := ""
var yaw_ := INF
var spider: Spider                       # the walking machine, the game's own (30 Dec 2026)
var walks := false                       # (it goes: always, in the large place; --truck, --car: not)
var walk_to := []                        # (--walk <x,y x,y ...>: where it goes by itself)
var rubble_mat: ShaderMaterial
var sprints := false                     # (Shift, held; --sprint)
var auto_sprint := Vector2(-1, -1)       # (--sprint <from>,<to>: when, s)
var clock_w := 0.0                       # s, for the water's waves
var clouds: Clouds                       # their shadows over the large place
var sun_dir := Vector3.UP
var freight := 1:                        # what is on its bed (B; Truck.LOADS)
	set(v):
		freight = v
		tons = Truck.TONS[v]
var tons := 4.0                          # how much of it
var track := Jeep.TRACK
var half := Vector2(2.18, 0.80)          # the car's, in plan
var wheel_r := CarMesh.WHEEL_R
var axles := Vector2(CarMesh.AXLE_F, CarMesh.AXLE_R)
var ride := Vector3.ZERO                 # the off-road car's body on its springs over the bumps: up (m), nose up, leaning right (rad)
var ride_v := Vector3.ZERO
var lift := [0.0, 0.0, 0.0, 0.0]         # each wheel over the plane the car stands on, m
var rough := FastNoiseLite.new()         # the grass' tufts and holes, too small for the place's heights

var place := Place.new()
var wide: Wide = null                    # the same, if it is too large to be held at once: its squares come as one drives
var org := Vector3.ZERO
var pos := Vector2.ZERO
var yaw := 0.0
var vel := Vector2.ZERO
var spin := 0.0
var steer := 0.0
var braking := 0.0
var sliding := 0.0
var lean := Vector2.ZERO                 # pitch, roll from what the car does
var lean_v := Vector2.ZERO
var bumped := 0.0
var xray := 0.0
var way_mat: ShaderMaterial
var road_way: RefCounted                      # the road ahead, open through the woods (scripts/way.gd)
var turned := 0.0
var at := Vector2.ZERO                   # the camera's middle on the picture (u, v)
var width := 90.0                       # m across the screen
const WIDE_NEAR := 384.0                 # m across, in the large place: the nearest, 0.1 m a dot of a 4K screen (Adrian, 30 Dec 2026: "make the farthest
                                         # zoom the nearest, and let one zoom out from there") ...
const WIDE_FAR := 1200.0                 # ... and the farthest
var nearest := 90.0                      # m across: nearer, the picture's own dots show
var place_dir := "res://data/magura_sat"   # (--place <folder>)
var want_width := 90.0
var roads_lost := true                   # in the large place: under the grass until mended (key G; --roads whole)
var houses_at := -1
var driven := 0.0
var plan: Plan = null                    # the census, the clearing plan, the scout, the map of them (the large place)

var motor := Motor.new()
var hold := Hold.new()
var sound := Sound.new()
var things := Things.new()
var dash := Dash.new()
var steam := CPUParticles3D.new()
var has := {"wheel": 1, "can": 1, "empty": 0, "bottle": Crew.BOTTLE}     # in the boot
var crew := Crew.new()
var charger: Node3D = null
static var carried := {}                  # over the edge of a place into the next one: where, how fast
var archive: Archive = null              # the drawn map, uncovered as it is scanned
var drone: Drone = null                  # on the roof, if the place has yards to bring something to (Adrian, 28 Dec 2026: the car has no driver)
var now_: Now = null                     # what is there now and the map does not show
var eye_i := 0                           # C: 0 from above, 3 behind the car, 1 its front camera, 2 the back one; the drone out: 1 its own
var chase := 0.0                         # the way the eye behind the car looks: it comes round after it
var chase_at := Vector3.INF
var twins := [[], []]                    # the car, the drone, as they are among the LiDAR's points
var twin_mat: ShaderMaterial
var eye_l := Label.new()
var goal: Goal = null                    # the village's own: the car made ready, then the way out
var whole := false                       # (--all, --free: with all that was built round the driving; else the driving and on foot, the houses closed)
var no_goal := false                      # (--free, or a trial: a sound car, nothing asked)
var choices := []                        # what can be done here: [text, seconds, what, arg]
var said_l := Label.new()
var list_l := RichTextLabel.new()
var hint_l := Label.new()
var key_held := false                    # (a trial's hand on the key)
var test_move := Vector2.ZERO             # (a trial's feet)

var cam := Camera3D.new()
var body := Node3D.new()
var wheels: Array[Node3D] = []
var mats: Array[ShaderMaterial] = []
var car_mat: ShaderMaterial
var mark_mat: ShaderMaterial
var tracks: Array[MeshInstance3D] = []    # pieces of the trail, the last one still growing
var trail := []                          # that piece's: [middle, side, strength], null: a gap
var windows: MeshInstance3D              # the lit ones
var still := false                       # (F5: the light is not repainted)
var fps_test := FpsTest.new()
var code_us := 0                         # what this file's own work has taken so far (F5)
var dust := CPUParticles3D.new()
var hud := CanvasLayer.new()
var help_l := Label.new()
var small: Control
var lidar: Lidar = null                  # the view from the driver's seat (asleep: only with --all, --free, --seat, --echo)
var painted: Painted = null              # the day, its shade, the houses' windows
var way := PackedVector2Array()

var auto := 0.0
var auto_dir := ""
var auto_ten := -1.0
var auto_echo := false                   # (--echo: the LiDAR in its other look)
var auto_seat := false                   # (--seat: from the seat at first; --look <degrees>: the head turned so far to the left)
var auto_look := 0.0
var lows := [0, 0]
var sharp := false                       # the whole screen in all its own dots (F3)
var size_l := Label.new()                # what F3 has just done
var size_t := 0.0
var drawn_px := 1920
var pixels_for := Vector2i.ZERO           # the window's size they were set for
var less := 0                            # 0..2: fewer pixels, by F4 alone (Adrian, 29 Dec 2026: all of the detail, always: "that is the benchmark")
var pace := {"t": 0.0, "n": 0, "worst": 0.0, "last": 0}
var meter := Meter.new()                 # (F6)
var bake: Bake
var back_mat: ShaderMaterial
var suns := {}                            # the shadows rendered in Blender: their hours, their pictures
var sun_i := -1
var oil := {}                             # the piece painted in oils: its hour, its pictures
var oil_on := false
var sun_was := 0
var sun_l := Label.new()
var relit := false                       # (the picture from above follows the hour)
var auto_hour := -1.0                     # (--hour <0..24>: the time it starts at)
var auto_ram := false                    # (--ram: the gas down and no steering, into whatever stands there)
var auto_in := 0.0                       # the deepest a corner of it got into something
var auto_i := 0
var auto_t := 0.0
var load_l: Label                        # what it carries, how its feet hold (spider.gd)
var gates_l: Label                       # a dam's gates, its ford (water.gd)
var flow_ := 0.0
var rise_ := false
var rise_at := 0.0
var auto_at := Vector2.INF                 # (--at <x,y>: standing there: what hides it, how it opens)
var auto_log := {"top": 0.0, "hits": 0, "hidden": 0.0, "off": 0.0, "laps": 0, "stuck": 0.0, "at": []}


func _ready() -> void:
	var dir := place_dir
	var a := OS.get_cmdline_user_args()
	var truck_too := true
	var on_wheels := false
	for i in a.size():
		if a[i] == "--place": dir = a[i + 1]
		if a[i] == "--auto": auto = float(a[i + 1]); auto_dir = a[i + 2]
		if a[i] == "--width": want_width = float(a[i + 1]); width = want_width
		if a[i] == "--echo": auto_echo = true
		if a[i] == "--ten": auto_ten = float(a[i + 1])       # (the squares at 10 cm from this second on)
		if a[i] == "--seat": auto_seat = true
		if a[i] == "--look": auto_look = deg_to_rad(float(a[i + 1]))
		if a[i] == "--hour": auto_hour = float(a[i + 1])
		if a[i] == "--ram": auto_ram = true
		if a[i] == "--free": no_goal = true; whole = true
		if a[i] == "--all": whole = true
		if a[i] == "--saloon": jeep = false
		if a[i] == "--car": truck_too = false
		if a[i] == "--truck": on_wheels = true
		if a[i] == "--spider": walks = true
		if a[i] == "--walk":
			walks = true
			for q: String in a[i + 1].split(" "): walk_to.append(Vector2(float(q.split(",")[0]), float(q.split(",")[1])))
		if a[i] == "--shift":                                # (when it changes from legs to wheels and back, s)
			for q: String in a[i + 1].split(","): shift_at.append(float(q))
		if a[i] == "--gate": from_gate = true
		if a[i] == "--keys":                                 # (for a film: keys pressed, "1:Z 12:P": s, key)
			for q: String in a[i + 1].split(" "): press_at.append([float(q.split(":")[0]), OS.find_keycode_from_string(q.split(":")[1])])
		if a[i] == "--build":                                # (when the nearest house is built one stage on, s)
			for q: String in a[i + 1].split(","): build_at.append(float(q))
		if a[i] == "--rolling": fold_ = a[i + 1]              # (on its wheels from the first; how its legs are folded)
		if a[i] == "--sprint": auto_sprint = Vector2(float(a[i + 1].split(",")[0]), float(a[i + 1].split(",")[1]))
		if a[i] == "--yaw": yaw_ = deg_to_rad(float(a[i + 1]))
		if a[i] == "--load": freight = int(a[i + 1])
		if a[i] == "--tons": tons = float(a[i + 1])
		if a[i] == "--roads": roads_lost = a[i + 1] != "whole"
		if a[i] == "--flow": flow_ = float(a[i + 1])         # (the river at this flow, 0..3; "0>3": rising)
		if a[i] == "--rise": rise_ = true; rise_at = float(a[i + 1]) if i + 1 < a.size() and a[i + 1].is_valid_float() else 0.0
		if a[i] == "--houses": houses_at = int(a[i + 1])     # (all of the trial's at this stage: 0 under the woods, 1 ruins .. 4 finished)
		if a[i] == "--from": auto_i = int(a[i + 1])
		if a[i] == "--at": auto_at = Vector2(float(a[i + 1].split(",")[0]), float(a[i + 1].split(",")[1]))
	if not a.has("--place") and not places().has(dir): dir = places()[0]      # (the village hidden)
	if carried.has("dir"): dir = carried.dir
	place_dir = dir
	if DirAccess.dir_exists_absolute(dir + "/s"):
		wide = Wide.new()
		place = wide
		whole = false; auto_seat = false; auto_echo = false      # (from above alone, for now)
	if not place.open(dir):
		push_error("no place in " + dir)
		get_tree().quit(1)
		return
	if whole or auto_seat or auto_echo: jeep = false         # (the cabin and the troubles are the saloon's)
	if jeep:
		hold.off_road()
		half = Jeep.HALF
		wheel_r = Jeep.R
		axles = Vector2(Jeep.F, Jeep.B)
		if wide and truck_too:
			truck = true
			walks = walks or not on_wheels
		rough.frequency = 0.45
	nearest = clampf(1200.0 * place.size / float(place.d.px[0]), 60.0, 90.0)
	if wide:                                                 # (its squares are at 0.1 m a dot: nearer they look soft)
		nearest = WIDE_NEAR
		if auto <= 0.0: want_width = maxf(want_width, nearest)
		width = want_width
	var js := FileAccess.get_file_as_string(dir + "/oil.json")
	if js != "":
		oil = JSON.parse_string(js)
		if auto <= 0.0 and auto_i == 0: auto_i = int(oil.from)
	org = place.org()
	if wide and auto_i == 0: auto_i = int(place.d.start)
	var sun := Vector2(deg_to_rad(place.d.sun[0]), deg_to_rad(place.d.sun[1]))
	var to_sun := Vector3(sin(sun.x) * cos(sun.y), cos(sun.x) * cos(sun.y), sin(sun.y))
	sun_dir = to_sun
	if wide: clouds = Clouds.new()
	var back: ShaderMaterial
	if wide:
		wide.lost = roads_lost
		if not roads_lost or OS.get_cmdline_user_args().has("--bare"): wide.wood.stand(false)
		if auto_i == int(place.d.start): auto_i = wide.wood.edge(place.loop, auto_i)
		for i in wide.houses.all.size(): wide.houses.put(i, houses_at if houses_at >= 0 else 0 if roads_lost else wide.houses.DONE)
		if wide.water:
			wide.water.put(flow_)
			if rise_:                                         # (--rise: already so many s on its way)
				wide.water.linked = true
				wide.water.change()
				wide.water.since = rise_at
		wide.show_in(self, func(n: String) -> ShaderMaterial:
			var sm := _mat(n, to_sun)
			mats.erase(sm)
			return sm)
	else:
		back = _mat("place", to_sun)
		way_mat = back
		back.set_shader_parameter("map_t", place.tex.map)
		back.set_shader_parameter("under_t", place.tex.under)
	car_mat = _mat("car", to_sun)
	car_mat.set_shader_parameter("paint", Color(0.10, 0.27, 0.36) if jeep else Color(0.56, 0.33, 0.17))
	mark_mat = _mat("mark", to_sun)
	rubble_mat = _mat("car", to_sun)
	var dust_mat := _mat("mark", to_sun)
	dust_mat.set_shader_parameter("puff", 1.0)

	# the picture, on the view's own plane, behind everything
	var up := Vector3(0, Place.CP, -Place.SP)
	var ahead := Vector3(0, -Place.SP, -Place.CP)
	var q := MeshInstance3D.new()
	var m := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var vh := place.size * Place.SP
	var pts := PackedVector3Array()
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		pts.append(_plane(Vector2(place.u0 + c.x * place.size, place.v0 + c.y * vh), up) + ahead * 500.0)
	arr[Mesh.ARRAY_VERTEX] = pts
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	q.mesh = m
	q.material_override = back
	if not wide: add_child(q)

	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 1.0
	cam.far = 1200.0
	cam.cull_mask = 1
	cam.rotation = Vector3(deg_to_rad(-35), 0, 0)
	add_child(cam)

	_build()
	add_child(body)
	if truck: _vehicle()

	var puff := QuadMesh.new()
	puff.size = Vector2(1.5, 1.5)
	dust.mesh = puff
	dust.material_override = dust_mat
	dust.amount = 70
	dust.lifetime = 1.5
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.2, 0.1, 0.7)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 60
	dust.initial_velocity_min = 0.3
	dust.initial_velocity_max = 1.1
	dust.gravity = Vector3(-0.4, 0.15, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35)); sc.add_point(Vector2(1, 1.0))
	dust.scale_amount_curve = sc
	var gr := Gradient.new()
	gr.set_color(0, Color(0.62, 0.55, 0.42, 0.34))
	gr.set_color(1, Color(0.62, 0.55, 0.42, 0.0))
	dust.color_ramp = gr
	dust.emitting = false
	# (the view never turns: the puffs face it once and for all; their node level, their mesh turned)
	var qm := ArrayMesh.new()
	var qa := []
	qa.resize(Mesh.ARRAY_MAX)
	qa[Mesh.ARRAY_VERTEX] = PackedVector3Array([-Vector3.RIGHT - up, Vector3.RIGHT - up, Vector3.RIGHT + up, -Vector3.RIGHT + up])
	qa[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	qa[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	qm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, qa)
	dust.mesh = qm
	add_child(dust)
	steam.mesh = qm
	steam.material_override = dust_mat
	steam.amount = 40
	steam.lifetime = 2.2
	steam.local_coords = false
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	steam.emission_box_extents = Vector3(0.3, 0.05, 0.4)
	steam.direction = Vector3(-0.2, 1, 0)
	steam.spread = 18
	steam.initial_velocity_min = 1.2
	steam.initial_velocity_max = 2.4
	steam.gravity = Vector3(-0.5, 0.3, 0)
	steam.scale_amount_min = 0.5
	steam.scale_amount_max = 1.2
	steam.scale_amount_curve = sc
	var wh := Gradient.new()
	wh.set_color(0, Color(0.95, 0.96, 0.97, 0.5))
	wh.set_color(1, Color(0.95, 0.96, 0.97, 0.0))
	steam.color_ramp = wh
	steam.emitting = false
	steam.layers = 3                                         # (seen from the seat too)
	add_child(steam)
	add_child(sound)
	add_child(things)
	if auto > 0.0 or not whole:                              # (nothing runs out, leaks or bursts)
		motor.troubles = false
		if not whole:
			motor.running = true
			motor.electric = true
			motor.heat = 30.0
			hold.EASE = 0.9                                   # (it gives back what it slows)
	else:
		things.open(place, _w, car_mat, mark_mat, motor.rng, ["well", "can", "can", "can", "wheel"] if no_goal else ["well", "can", "can", "wheel"])

	_hud()
	_start()
	if auto_at != Vector2.INF and walks:
		pos = auto_at
		if not walk_to.is_empty(): yaw = (walk_to[0] - pos).angle()
	crew.open_place(self, dir, _mat("car", to_sun), _mat("car", to_sun))
	if walks: _walks(true)
	if walks and fold_ != "":
		spider.rolls.folds = fold_
		spider.rolls.want = true
		spider.rolls.t = spider.rolls.TAKES
	add_child(crew)
	if whole or auto_seat or auto_echo:
		lidar = Lidar.new()
		hud.add_child(lidar)
		lidar.z_index = -1
		if not lidar.open(self, dir, place, org):
			lidar.queue_free()
			lidar = null
		else:
			painted = lidar.painted
			if auto_echo:
				while lidar.style < 2: lidar.next()
			lidar.show_it(auto_seat or auto_echo)
	if lidar == null and not wide:
		painted = Painted.new()
		if not painted.above(self, dir, place): painted = null
	if painted:
		if place.tex.has("tint"): _relit(back)
		if auto_hour >= 0.0: painted.day.hour = auto_hour
	if relit: _open_suns()
	_pixels()
	get_window().size_changed.connect(_pixels)
	at = _uv(pos)
	if not whole and jeep and painted and relit:
		drone = Drone.new()
		add_child(drone)
		if not drone.open(self, dir):
			drone.queue_free()
			drone = null
		elif auto <= 0.0:
			now_ = Now.new()
			add_child(now_)
			if not now_.open(self, dir):
				now_.queue_free()
				now_ = null
	if drone and auto <= 0.0 and crew.stops.get("station"):
		charger = Charger.new()
		add_child(charger)
		charger.open(self, crew.stops.station)
		motor.drains = true
	if drone and auto <= 0.0:
		archive = Archive.new()
		add_child(archive)
		if not archive.open(self, dir):
			archive.queue_free()
			archive = null
	if whole:
		crew.add_station(lidar.scan if lidar else null)
	if auto <= 0.0 and whole and not no_goal and crew.stops.get("way_out"):
		goal = Goal.new()
		add_child(goal)
		goal.open(self)


## the picture from above in the light of the hour, the lit windows on it
func _relit(back: ShaderMaterial) -> void:
	back_mat = back
	bake = Bake.new()
	add_child(bake)
	bake.open(place, func(n: String) -> ShaderMaterial:
		var m := _mat(n, Vector3.UP)
		mats.erase(m)
		return m)
	for k: String in ["tint", "face"]:
		back.set_shader_parameter(k + "_t", place.tex[k])
	back.set_shader_parameter("film", PackedFloat32Array(place.d.film))
	var wm := _mat("window", Vector3.UP)
	wm.set_shader_parameter("pics", painted.pics)
	var w := MeshInstance3D.new()
	w.mesh = painted.windows
	w.material_override = wm
	add_child(w)
	windows = w
	for m in mats:
		m.set_shader_parameter("relit", 0.0 if m == back else 1.0)              # (the picture: once it is painted)
		m.set_shader_parameter("size", place.size)
	relit = true


## the shadows rendered in Blender, if the place has some (Adrian, 28 Dec 2026: "take the dynamic shadows out, put the
## shadows rendered in Blender... some renders a day, and we only change the pictures"). A trial: N, theirs or the game's;
## T, the next moment of the day
func _open_suns() -> void:
	if not oil.is_empty():
		for k: String in ["file", "under"]:
			oil[k] = ImageTexture.create_from_image(place._image(place_dir + "/" + oil[k]))
		oil_on = auto_hour < 0.0
	var js := FileAccess.get_file_as_string(place_dir + "/suns.json")
	if js.is_empty():
		if oil_on: _suns()
		return
	suns = JSON.parse_string(js)
	suns.pics = []
	for f: String in suns.files:
		suns.pics.append(ImageTexture.create_from_image(place._image(place_dir + "/" + f)))
	sun_i = 0
	if auto_hour >= 0.0:
		for i in suns.hours.size():
			if absf(suns.hours[i] - auto_hour) < absf(suns.hours[sun_i] - auto_hour): sun_i = i
	_suns()


## in the light of the moment sun_i; -1: the game's own shadows, as time passes
func _suns() -> void:
	painted.day.still = sun_i >= 0 or oil_on
	painted.day.own_sun = Vector3.ZERO
	if oil_on:
		painted.day.hour = oil.hour
		if oil.has("sun"):                                              # (painted-map's own sun: from the north, and how high)
			var a := deg_to_rad(oil.sun[0])
			var b := deg_to_rad(oil.sun[1])
			painted.day.own_sun = Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))
	elif sun_i >= 0: painted.day.hour = suns.hours[sun_i]
	for m in mats: m.set_shader_parameter("oil", 1.0 if brushed() else 0.0)
	painted.day.first = true
	painted.day.step = -1
	painted.day.finished = false
	bake.busy = false
	bake.slow = 2.5
	sun_l.text = "" if auto > 0.0 else ("Painted in oils" if brushed() else "Rendered in Blender") + ", %s   ·   N: the older picture" % painted.day.clock() if oil_on else "Shadows: %s, %s" % ["Blender's" if sun_i >= 0 else "the game's", painted.day.clock()] + "   ·   N: " + ("the game's" if sun_i >= 0 else "Blender's" if oil.is_empty() else "in oils") + ("   ·   T: another hour" if sun_i >= 0 and suns.hours.size() > 1 else "")


## is the picture painted with a brush, and so all that is drawn on it (oil.json's "paint": false: the pure render)
func brushed() -> bool:
	return oil_on and oil.get("paint", true)


## how many dots are drawn. 1920 across, in the window as on the whole screen (Adrian: at 4K "the laptop's video card gets very hot"; then, of the whole
## screen drawn at 1920 and stretched, 43 FPS, "but if the window is small it runs at 60"): then all of the frame is so small, letters too, and only
## the finished one is stretched, once. sharp: the whole screen's own dots, 4K (F3). F4: fewer
func _pixels() -> void:
	var w := get_window()
	pixels_for = w.size
	var small_: bool = w.size.x > 1920 and not sharp
	var mode := Window.CONTENT_SCALE_MODE_VIEWPORT if small_ else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var base := Vector2i(1920, roundi(1920.0 * w.size.y / w.size.x)) if small_ else Vector2i(1600, 900)
	if w.content_scale_size != base: w.content_scale_size = base
	if w.content_scale_mode != mode: w.content_scale_mode = mode
	var across := 1920.0 if small_ else float(w.size.x)
	get_viewport().scaling_3d_scale = [1.0, 0.8333, 0.6667][less]
	drawn_px = roundi(across * get_viewport().scaling_3d_scale)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if across > 2500 else Viewport.MSAA_2X   # (such small pixels need none)
	if lidar and lidar.less != less: lidar.ease_off(less)


## F3: 4K, the whole screen's own dots; again: 1080p. (Adrian: "we complicate things: it opens on the whole screen at 1080p, F3 goes to 4K, F3 again to 1080")
func _screen() -> void:
	sharp = not sharp
	less = 0                                                        # (all of it, whatever F4 was)
	_pixels()
	size_t = 3.0


## the pace: how many frames a second, the slowest of them
func _pace(dt: float) -> void:
	if get_window().size != pixels_for: _pixels()                       # (stretched, the frame keeps its size: no signal comes)
	size_t = maxf(size_t - dt, 0.0)
	size_l.text = "%d x %d" % [drawn_px, roundi(drawn_px * float(pixels_for.y) / maxf(pixels_for.x, 1.0))] if size_t > 0.0 else ""
	var now := Time.get_ticks_usec()                                   # (the clock's: the engine's own is smoothed, and stops growing when very slow)
	if auto <= 0.0 and pace.last > 0: dt = (now - pace.last) / 1e6
	pace.last = now
	pace.t += dt
	pace.n += 1
	pace.worst = maxf(pace.worst, dt)
	if pace.t < 1.0:
		return
	var fps: float = pace.n / pace.t
	var card := RenderingServer.get_video_adapter_name()
	var seat := lidar and lidar.visible
	meter.tell(fps, pace.worst * 1000.0, "%s, detail %d of 3 (F4): %d px\n%.1f ms on the card\n%s" % ["from the seat" if seat else "%d m across%s" % [roundi(width), ", map %d cm" % (20 if wide.most < 768 else 10) if wide else ""], 3 - less,
		lidar.view.size.x if seat else drawn_px,
		_cost(lidar.view if seat else get_viewport()), card])
	pace.t = 0.0; pace.n = 0; pace.worst = 0.0


## V: from above, or from the seat; each keeps its own detail
func _change() -> void:
	if not lidar: return
	lows[int(lidar.visible)] = less
	lidar.show_it(not lidar.visible)
	less = lows[int(lidar.visible)]
	_pixels()


## C: the fixed cameras over the whole screen; the radio brings only their LiDAR's points, no picture
func _cameras() -> void:
	if lidar == null:                                         # (made ready when first asked for)
		lidar = Lidar.new()
		hud.add_child(lidar)
		hud.move_child(lidar, 0)
		lidar.z_index = -1
		if not lidar.open(self, place_dir, place, org, true):
			lidar.queue_free()
			lidar = null
			return
		lidar.show_it(false)
	_eye({0: 1, 1: 0} [mini(eye_i, 1)] if drone.out() else {0: 3, 3: 1, 1: 0, 2: 0}[eye_i])


func _eye(i: int) -> void:
	eye_i = i
	if lidar and lidar.visible != (i > 0): _change()
	sun_l.visible = i == 0
	eye_l.position.y = 20.0
	eye_l.text = ["", "DRONE  ·  CAM 1", ""][i] if drone.out() else ["", "CAM 1  ·  FRONT", "CAM 2  ·  BACK", "BEHIND THE CAR"][i]
	if i > 0: eye_l.text += "\nLiDAR only: no picture on this link      C: " + ("its front camera" if i == 3 else "from above")
	chase_at = Vector3.INF
	if i > 0 and twin_mat == null and lidar:
		twin_mat = ShaderMaterial.new()
		twin_mat.shader = preload("res://shaders/car_lidar.gdshader")
		twin_mat.set_shader_parameter("paint", car_mat.get_shader_parameter("paint"))
		_twin(body, twins[0])
		if drone.craft: _twin(drone.craft, twins[1])
	for m: Node3D in twins[0]: m.visible = i == 3 or drone.out()
	for m: Node3D in twins[1]: m.visible = i == 3


## the same meshes once more, for the LiDAR's camera
func _twin(n: Node, to: Array) -> void:
	for k in n.get_children():
		if n == body and drone and k == drone.craft: continue
		_twin(k, to)
	if n is MeshInstance3D and n.material_override == car_mat:
		var t := MeshInstance3D.new()
		t.mesh = n.mesh
		t.material_override = twin_mat
		t.layers = Lidar.SCAN
		n.add_child(t)
		to.append(t)


## the eye behind the car: it comes round after it, never under the ground; the mouse looks round it
func _behind() -> void:
	var dt := get_process_delta_time()
	var to := yaw + (PI if vel.dot(Vector2.from_angle(yaw)) < -1.0 else 0.0)
	lidar.idle += dt
	if lidar.idle > 2.5 and vel.length() > 3.0: lidar.head = lidar.head.lerp(Vector2.ZERO, 1.0 - exp(-dt * 3.0))
	if chase_at == Vector3.INF: chase = to
	chase = lerp_angle(chase, to, 1.0 - exp(-dt * 3.5))
	var a: float = chase + lidar.head.x
	var up: float = clampf(0.27 - lidar.head.y, 0.05, 1.2)
	var mid := body.position + Vector3(0, 1.3, 0)
	var back := 8.2
	var at := mid - Vector3(cos(a) * cos(up), -sin(up), -sin(a) * cos(up)) * back
	var ground := place.z_at(Vector2(at.x + org.x, org.y - at.z)) - org.z
	at.y = maxf(at.y, ground + 1.0)
	chase_at = at if chase_at == Vector3.INF else Vector3(at.x, lerpf(chase_at.y, at.y, 1.0 - exp(-dt * 8.0)), at.z)
	var d := (mid + Vector3(0, 0.5, 0) - chase_at).normalized()
	twin_mat.set_shader_parameter("brake", braking)
	# (fixed's own way is along x)
	lidar.fixed(chase_at, Basis(d, d.cross(Vector3.UP).normalized().cross(d), d.cross(Vector3.UP).normalized()), body.transform, false, 58.0)


func _look() -> void:                                        # through the camera that is on
	var was: bool = drone.out()
	if eye_l.has_meta("out") and eye_l.get_meta("out") != was: _eye(0 if eye_i > 1 else eye_i)
	eye_l.set_meta("out", was)
	if eye_i == 0: return
	if eye_i == 3:
		_behind()
		return
	if not was:                                               # (backing: the one behind, as in any car)
		var v := vel.dot(Vector2.from_angle(yaw))
		if absf(v) > 0.5 and (2 if v < 0.0 else 1) != eye_i: _eye(3 - eye_i)
	if was:
		lidar.fixed(_w(drone.p, drone.alt - 0.15), drone.sight(), body.transform, false, drone.fov)
	else:
		var b := body.transform * (body.get_node("body") as Node3D).transform
		var at_ := Vector3(1.95, 0.98, 0.0) if eye_i == 1 else Vector3(-2.16, 1.62, 0.0)
		lidar.fixed(b * at_, b.basis * Basis(Vector3.UP, 0.0 if eye_i == 1 else PI) * Basis(Vector3(0, 0, 1), -0.05 if eye_i == 1 else -0.22), body.transform, false, 70.0)


## what a view costs the graphics card, ms
func _cost(v: Viewport) -> float:
	RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), meter.visible)
	return RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())


func _daylight(dt: float) -> void:
	var day = painted.day
	var t: Vector3 = day.now.to_sun
	var eye := lerpf(1.8, 1.0, smoothstep(0.0, 32.0, day.alt))         # (the eye opens as the light goes)
	var u := {"to_sun": Vector3(t.x, -t.z, t.y), "day_sun": day.now.sun_c / PLACE_SUN * eye, "day_sky": day.now.amb_c / PLACE_SKY * eye,
		"lamp": day.now.lamp}
	var seen := not get_viewport().disable_3d
	if not seen:                                               # (all of the screen is the seat's: nobody sees the picture)
		bake.jump = true
		bake.busy = false
	elif not bake.busy and (day.finished or (bake.jump and not day.first)):
		day.finished = false
		var l := u.duplicate()
		l["shade_t"] = day.new_t
		l["shade_u"] = day.new_t
		if not oil.is_empty():
			l["oil_win"] = Vector4(oil.win[0], oil.win[1], oil.win[2], oil.win[3]) if oil_on else Vector4.ZERO
			l["oil_t"] = oil.file
			l["oil_u"] = oil.under
		if not suns.is_empty():
			l["sun_win"] = Vector4(suns.win[0], suns.win[1], suns.win[2], suns.win[3]) if sun_i >= 0 and not oil_on else Vector4.ZERO
			if sun_i >= 0: l["sun_t"] = suns.pics[sun_i]
		bake.start(l, day.rush or bake.slow > 0.0)
	bake.live(dt)
	day.hold = bake.busy
	if not seen:
		return
	windows.visible = day.now.home_lit > 0.001
	u.merge({"shade_t": day.old_t, "shade_u": day.new_t, "shade_k": day.blend, "home_lit": day.now.home_lit})
	for m in mats:
		for k: String in u: m.set_shader_parameter(k, u[k])
	if bake.ready_:
		var f := bake.fresh
		var o := f if bake.blend() >= 1.0 else 1 - f            # (the older one is soon painted over: the card must not hold it for reading meanwhile)
		for x: Array in [["now_t", bake.pic(f)], ["was_t", bake.pic(o)], ["under_now_t", bake.pic(f, true)], ["under_was_t", bake.pic(o, true)],
				["now_k", bake.blend()], ["relit", 1.0]]:
			back_mat.set_shader_parameter(x[0], x[1])


func _mat(name_: String, to_sun: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name_)
	m.set_shader_parameter("win", Vector4(place.u0, place.v0, place.size, place.size * Place.SP))
	m.set_shader_parameter("org", org)
	m.set_shader_parameter("to_sun", to_sun)
	m.set_shader_parameter("hide_t", place.tex.hide)
	m.set_shader_parameter("hide_m", place.hide_step * 255.0)
	m.set_shader_parameter("ground_y_t", place.tex.ground_y)
	m.set_shader_parameter("light_t", place.tex.light)
	if clouds: m.set_shader_parameter("sky_t", clouds.pic)
	mats.append(m)
	if jeep: _shape(m)
	return m


## the car's body and wheels, as jeep and truck say
func _build() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	wheels.clear()
	var cm: CarMesh = Truck.new() if truck else Jeep.new() if jeep else CarMesh.new()
	var b := MeshInstance3D.new()
	b.mesh = cm.body()
	b.material_override = car_mat
	body.add_child(b)
	b.name = "body"
	if truck and freight > 0:
		var on := MeshInstance3D.new()
		on.mesh = cm.freight(freight)
		on.material_override = car_mat
		b.add_child(on)
	var wm := cm.wheel()
	for x: float in [axles.x, axles.y]:
		for y: float in ([track, -track] if jeep else [0.745, -0.745]):
			var h := Node3D.new()
			h.position = Vector3(x, wheel_r, -y)
			var w := MeshInstance3D.new()
			w.mesh = wm
			w.material_override = car_mat
			h.add_child(w)
			body.add_child(h)
			wheels.append(h)


## the truck or the car, what is on the truck (B); built anew where it stands
func _vehicle() -> void:
	if truck:
		hold.truck([0.0, 0.3, 1.0][freight])
		half = Truck.T_HALF; wheel_r = Truck.T_R; axles = Vector2(Truck.T_F, Truck.T_B); track = Truck.T_TRACK
	else:
		hold.off_road()
		half = Jeep.HALF; wheel_r = Jeep.R; axles = Vector2(Jeep.F, Jeep.B); track = Jeep.TRACK
	hold.EASE = 0.9
	car_mat.set_shader_parameter("paint", Color(0.50, 0.21, 0.07) if truck else Color(0.10, 0.27, 0.36))
	_build()
	for m in mats: _shape(m)


## the game goes on where it was left (played, not a trial nor a film)
func _kept() -> void:
	if auto > 0.0 or not OS.get_cmdline_user_args().is_empty() or get_tree().current_scene != self: return
	plan.keeps = true
	plan.bunker.again()
	if plan.load_(plan.file):
		spider.rolls.tell("As it was left. A new game: Tab, then N")
		if plan.felled() == 0 and wide.houses.timber <= 0.0: plan.gate()       # (nothing begun: by the parcels)
	else: plan.gate()


func _walks(on: bool) -> void:
	walks = on
	if spider == null:
		spider = Spider.new(self)
		if wide:
			wide.houses.meet(spider)
			plan = Plan.new(self)
			_kept.call_deferred()
	vel = Vector2.ZERO
	spin = 0.0
	body.visible = not on
	spider.show_(on)
	for m in square_mats(): m.set_shader_parameter("walk", Vector3.ZERO)
	for m in mats: m.set_shader_parameter("open_k", 3.0 if on else 1.0)
	if not on: car_mat.set_shader_parameter("stand", -1e6)
	hint_l.text = ""


func square_mats() -> Array:
	var got := []
	for s_: Variant in wide.laid.values():
		if s_ != null: got.append(s_.mat)
	return got


## what the picture's shaders know of it: its lamps, the two boxes that throw its shadow
func _shape(m: ShaderMaterial) -> void:
	var up := [0.0, 0.10, 0.10][freight] as float
	for x: Array in ([["lamps", Vector3(3.34, 0.60, 1.18)], ["low_mid", Vector3(-0.05, 0.0, 1.15 + up)], ["low_half", Vector3(3.38, 1.10, 0.58 + up)],
			["high_mid", Vector3(1.75, 0.0, 2.10)], ["high_half", Vector3(0.78, 1.00, 0.45)], ["foot", Vector2(3.25, 0.98)]] if truck else
			[["lamps", Vector3(1.90, 0.50, 0.84)], ["low_mid", Vector3(-0.02, 0.0, 0.80)], ["low_half", Vector3(1.95, 0.84, 0.36)],
			["high_mid", Vector3(-0.72, 0.0, 1.50)], ["high_half", Vector3(1.16, 0.71, 0.45)], ["foot", Vector2(2.0, 0.68)]]):
		m.set_shader_parameter(x[0], x[1])


func _w(p: Vector2, z: float) -> Vector3:                    # the place's metres -> the scene's
	return Vector3(p.x - org.x, z - org.z, -(p.y - org.y))


func _plane(uv: Vector2, up: Vector3) -> Vector3:            # a point of the picture's plane through the scene's origin
	return Vector3(uv.x - org.x, 0, 0) + up * (uv.y - org.y * Place.SP - org.z * Place.CP)


func _uv(p: Vector2) -> Vector2:
	return Vector2(p.x, p.y * Place.SP + place.z_at(p) * Place.CP)


func _start() -> void:
	pos = place.loop[auto_i] if place.loop.size() else Vector2(org.x, org.y)
	if place.loop.size():
		yaw = (place.loop[(auto_i + 2) % place.loop.size()] - pos).angle()
	if wide and place.d.has("begin") and auto <= 0.0:           # (chosen in the studio: tools/life.py)
		pos = Vector2(place.d.begin[0], place.d.begin[1])
		yaw = place.d.begin[2]
	vel = Vector2.ZERO
	spin = 0.0
	if carried.has("dir"):
		if carried.has("pos"):
			pos = carried.pos; yaw = carried.yaw; vel = carried.vel
		carried = {}


## the road goes on past this place's edge, in the one beside it (place.json's "beside": {"west": folder}): the car with it, as fast
func _over_the_edge() -> void:
	if not place.d.has("beside") or place.surface_at(pos) != 1: return
	for k: String in place.d.beside:
		var a := Vector2(-1, 0) if k == "west" else Vector2(1, 0)
		var edge: float = place.u0 if k == "west" else place.u0 + place.size
		if absf(pos.x - edge) > 4.5 or vel.dot(a) < 0.5: continue
		var there := place_dir.get_base_dir() + "/" + str(place.d.beside[k])
		if not FileAccess.file_exists(there + "/oil.json"): continue
		var on := (edge + a.x * 5.0 - pos.x) / Vector2.from_angle(yaw).x
		carried = {"dir": there, "pos": pos + Vector2.from_angle(yaw) * on, "yaw": yaw, "vel": vel}
		if get_tree().current_scene == self: get_tree().reload_current_scene()
		return


func _to_road() -> void:                                     # back on the nearest road, along it
	var best := INF
	var to := pos
	var dir := yaw
	for r: Array in place.d.roads:
		for i in r.size() - 1:
			var a := Vector2(r[i][0], r[i][1])
			var b := Vector2(r[i + 1][0], r[i + 1][1])
			var p := Geometry2D.get_closest_point_to_segment(pos, a, b)
			if p.distance_to(pos) < best and place.free_at(p) > 1.6:
				best = p.distance_to(pos)
				to = p
				dir = (b - a).angle()
	pos = to
	yaw = dir if cos(dir - yaw) >= 0 else dir + PI
	vel = Vector2.ZERO
	spin = 0.0
	trail.append(null)
	if walks: spider.put()


# --- the driving

func _physics_process(dt: float) -> void:
	if place.loop.is_empty() and place.height.is_empty():
		return
	if goal and goal.over:
		return
	var began := Time.get_ticks_usec()
	var out_ := crew.driver() == null                        # (nobody at the wheel)
	var gas := Input.get_action_strength("ui_up")
	var brk := Input.get_action_strength("ui_down")
	var turn := Input.get_action_strength("ui_left") - Input.get_action_strength("ui_right")
	if Input.is_physical_key_pressed(KEY_W): gas = 1.0
	if Input.is_physical_key_pressed(KEY_S): brk = 1.0
	if Input.is_physical_key_pressed(KEY_A): turn = 1.0
	if Input.is_physical_key_pressed(KEY_D): turn = -1.0
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	sprints = Input.is_physical_key_pressed(KEY_SHIFT)
	if Input.get_connected_joypads().size():
		gas = maxf(gas, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
		brk = maxf(brk, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
		var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(jx) > 0.12: turn = -jx
		hand = hand or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	motor.key((Input.is_physical_key_pressed(KEY_E) or key_held) and crew.me.seat == 0, dt)
	if auto > 0.0:
		motor.running = true
		var c := _auto(dt)
		gas = c.x; brk = c.y; turn = c.z; hand = false
		sprints = auto_t >= auto_sprint.x and auto_t < auto_sprint.y

	var fwd := Vector2.from_angle(yaw)
	var left := fwd.orthogonal() * -1.0
	if left.dot(Vector2(-fwd.y, fwd.x)) < 0: left = -left
	if crew.me.seat < 0 and not out_:                        # (this one's keys are not the driver's)
		gas = 0.0; brk = 0.0; turn = 0.0
	if drone and drone.out(): out_ = true                    # (one pair of hands: the car waits)
	if now_ and not out_:                                     # (its sensors have the last word)
		var c := now_.guard(gas, brk, hand, vel.dot(fwd))
		gas = c[0]; brk = c[1]; hand = c[2]
	if out_:
		gas = 0.0; brk = 0.0; turn = 0.0; hand = true
	if not motor.running and vel.length() < 0.15:            # (left in gear: it does not roll)
		gas = 0.0; brk = 0.0
	if walks:
		if plan and auto_t == 0.0 and OS.get_cmdline_user_args().has("--felled"):      # (for a film: the woods round it gone, the houses ruins)
			for k: Vector2i in wide.wood.parcels: if ((Vector2(k) + Vector2(0.5, 0.5)) * wide.wood.PARCEL).distance_to(pos) < 130.0: wide.wood.clear_(k)
			for i in wide.houses.all.size(): wide.houses.put(i, 1)
		if from_gate and plan:
			from_gate = false
			plan.gate(true)
		if not press_at.is_empty() and auto_t >= press_at[0][0]:
			var key := InputEventKey.new()
			key.physical_keycode = press_at.pop_front()[1]
			key.pressed = true
			_unhandled_input(key)
		if wide and not build_at.is_empty() and auto_t >= build_at[0]:
			build_at.pop_front()
			spider.rolls.tell(wide.houses.build(pos))
		if auto > 0.0 and not walk_to.is_empty():
			var way_: Vector2 = walk_to[0] - pos
			if way_.length() < (4.0 if spider.rolls.up() else 9.0): walk_to.pop_front()
			if not shift_at.is_empty() and auto_t >= shift_at[0]:
				shift_at.pop_front()
				spider.rolls.change()
			var off := wrapf(way_.angle() - yaw, -PI, PI)
			gas = 1.0 if absf(off) < 0.6 else 0.25; brk = 0.0; turn = clampf(off * 3.0, -1.0, 1.0)
			if spider.rolls.down(): gas = clampf((14.0 - vel.length()) * 0.6, 0.0, 1.0)
		motor.thirst = 1.0 if spider.rolls.down() else 8.0 if spider.run.on else 3.0       # (legs ask for three times as much)
		motor.step(dt, vel.length(), gas, vel.length() * dt)
		spider.step(dt, gas, brk, turn, hand)
		spider.balls.step(dt)
		spider.birds.step(dt)
		if plan: plan.step(dt)
		spin = spider.spin
		braking = 0.0
		auto_log.top = maxf(auto_log.top, vel.length() * 3.6)
		driven += vel.length() * dt
		code_us += Time.get_ticks_usec() - began
		return
	var vf := vel.dot(fwd)
	var vl := vel.dot(left)
	var s := place.surface_at(pos)
	var v := absf(vf)
	var rev := brk > 0.05 and vf < 0.6                       # (the brake, standing: backwards)
	motor.slows = -hold.acc * signf(vf)
	var pull := motor.step(dt, vf, brk if rev else gas, vel.length() * dt)
	for i in 4:                                              # what each wheel stands on
		hold.under[i] = place.surface_at(pos + fwd * (hold.A if i < 2 else -hold.B) + left * (hold.TRACK if i % 2 == 0 else -hold.TRACK))
	var sl := place.slope_at(pos)
	hold.vf = vf
	hold.vl = vl
	hold.spin = spin
	hold.step(dt, gas, brk, turn, hand, pull, rev, Vector2(sl.dot(fwd), sl.dot(left)), motor.limp())
	vf = hold.vf
	vl = hold.vl
	spin = hold.spin
	steer = hold.steer
	sliding = clampf((absf(vl - hold.B * spin) - 0.8) / 2.5, 0.0, 1.0) if v > 1.0 else 0.0      # (the back wheels, across)
	yaw = wrapf(yaw + spin * dt, -PI, PI)
	fwd = Vector2.from_angle(yaw)
	left = Vector2(-fwd.y, fwd.x)
	vel = fwd * vf + left * vl
	pos += vel * dt
	driven += vel.length() * dt
	if s == 0 and v > 5.0 and motor.rng.randf() < vel.length() * dt / 380.0:     # (a nail, a stone, in the grass)
		motor.hole(motor.rng.randi_range(0, 3))
	elif motor.rng.randf() < vel.length() * dt / 2600.0:
		motor.hole(motor.rng.randi_range(0, 3))
	braking = move_toward(braking, 1.0 if (brk > 0.05 and not rev) or hand else 0.0, dt * 10.0)

	_bump()
	# the body on its springs: back under the engine, down at the front under the brakes, out in the curves
	var push := Vector2(hold.acc, hold.side)
	lean_v += (push.clampf(-9, 9) * (Vector2(0.011, 0.014) if jeep else Vector2(0.008, 0.009)) - lean) * 90.0 * dt - lean_v * 9.0 * dt
	lean += lean_v * dt
	turned += vf / wheel_r * dt
	if jeep: _ride(dt)
	bumped = maxf(0.0, bumped - dt)
	code_us += Time.get_ticks_usec() - began


## the wheels go over the ground each by itself, the body after them on its springs
func _ride(dt: float) -> void:
	var fwd := Vector2.from_angle(yaw)
	var side := Vector2(-fwd.y, fwd.x)
	var z := place.z_at(pos)
	var sl := place.slope_at(pos)
	for i in 4:
		var off := fwd * (axles.x if i < 2 else axles.y) + side * (track if i % 2 == 0 else -track)
		var p := pos + off
		var up := place.z_at(p) - z - sl.dot(off)
		if hold.under[i] == 0: up += rough.get_noise_2dv(p) * 0.11
		lift[i] = lerpf(lift[i], clampf(up, -0.16, 0.16), 1.0 - exp(-dt * 30.0))
	var to := Vector3((lift[0] + lift[1] + lift[2] + lift[3]) / 4.0, (lift[0] + lift[1] - lift[2] - lift[3]) / 2.0 / (axles.x - axles.y),
		(lift[0] + lift[2] - lift[1] - lift[3]) / 2.0 / (2.0 * track))
	ride_v += ((to - ride) * 150.0 - ride_v * 11.0) * dt
	ride += ride_v * dt


func _bump() -> void:
	var fwd := Vector2.from_angle(yaw)
	var side := Vector2(-fwd.y, fwd.x)
	var heavy: float = hold.TURNS if truck else 1.9
	for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0),
			Vector2(0.4, 1), Vector2(0.4, -1), Vector2(-0.4, 1), Vector2(-0.4, -1)]:
		var arm := fwd * c.x * half.x + side * c.y * half.y
		var f := place.free_at(pos + arm)
		if f >= 0.0:
			continue
		var n := place.away_at(pos + arm)
		if n == Vector2.ZERO:
			continue
		pos += n * minf(-f, 0.4)
		var vp := vel + Vector2(-arm.y, arm.x) * spin
		var vn := vp.dot(n)
		if vn < 0.0:
			var ra := arm.cross(n)
			var j := -1.2 * vn / (1.0 + ra * ra / heavy)
			vel += n * j
			var t := Vector2(-n.y, n.x)
			vel -= t * vel.dot(t) * minf(0.25, j * 0.04)
			spin += ra * j / heavy
			if vn < -1.0 and bumped <= 0.0:
				bumped = 0.4
				auto_log.hits += 1
				if auto > 0.0: print("HIT at %s, %.0f km/h, %.1f m/s in, heading for point %d, sliding %.2f" % [pos.round(), vel.length() * 3.6, -vn, auto_i, sliding])
				sound.bump(-vn)
				if vn < -4.5 and motor.rng.randf() < 0.35:
					motor.hole((0 if c.x >= 0.0 else 2) + (0 if c.y > 0.0 or (c.y == 0.0 and motor.rng.randf() < 0.5) else 1))


# --- the picture

## the keys of the one at this keyboard, on foot: where it looks is ahead; with no window, the picture's own directions
func _ask() -> void:
	var p := crew.me
	var k := func(c: Key) -> float: return 1.0 if Input.is_physical_key_pressed(c) else 0.0
	var v := Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_W) - k.call(KEY_S))
	v += Vector2(Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"), Input.get_action_strength("ui_up") - Input.get_action_strength("ui_down"))
	if Input.get_connected_joypads().size():
		var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if j.length() > 0.2: v = j
	v = v.limit_length(1.0)
	if lidar and lidar.visible:
		v = v.rotated(p.yaw - PI / 2)
	elif v.length() > 0.1 and p.seat < 0:
		p.yaw = lerp_angle(p.yaw, v.angle(), 0.25)
	p.ask = {"move": v if test_move == Vector2.ZERO else test_move, "run": Input.is_physical_key_pressed(KEY_SHIFT)}


func _process(dt: float) -> void:
	if place.height.is_empty():
		return
	if goal and goal.over:
		return
	var began := Time.get_ticks_usec()
	_pace(dt)
	_ask()
	crew.live(dt)
	var me := crew.me
	var on_foot := me.seat < 0
	var z := place.z_at(pos)
	var sl := place.slope_at(pos)
	var fwd := Vector2.from_angle(yaw)
	var side := Vector2(-fwd.y, fwd.x)
	var f3 := Vector3(fwd.x, sl.dot(fwd), -fwd.y).normalized()
	var u3 := Vector3(-sl.x, 1.0, sl.y).normalized()
	body.transform = Transform3D(Basis(f3, u3, f3.cross(u3).normalized()).orthonormalized(), _w(pos, z))
	var down := Vector2.ZERO                                 # (low on a flat tyre)
	for i in 4:
		down += Vector2(-1.0 if i < 2 else 1.0, -1.0 if i % 2 == 0 else 1.0) * (1.0 - motor.air[i])
	var sag := lean + down * Vector2(0.026, 0.045) + Vector2(ride.y, ride.z)
	(body.get_node("body") as Node3D).transform = Transform3D(Basis(Vector3(0, 0, 1), sag.x) * Basis(Vector3(1, 0, 0), sag.y), Vector3(0, ride.x if jeep else -0.02 * absf(sag.x - lean.x) * 10.0, 0))
	for i in 4:
		var w := wheels[i]
		w.rotation.y = steer if i < 2 else 0.0
		w.position.y = wheel_r + lift[i]
		(w.get_child(0) as Node3D).rotation.z = -turned

	# is it behind something? the picture opens round it
	var hid := 0.0
	for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(0, 0)]:
		if walks: hid += 0.2 if place.hidden(pos + (fwd * c.x + side * c.y) * 5.0, spider.z - place.z_at(pos)) else 0.0
		elif place.hidden(pos + fwd * c.x * half.x * 0.8 + side * c.y * half.y * 0.7, 0.7): hid += 0.2
	if walks and spider.rolls.t < 0.5: hid = 0.0             # (Adrian: "don't make the forest under the spider transparent any more"; on its wheels it still opens)
	if drone:
		drone.live(dt)
		if drone.out(): hid = 1.0 if place.hidden(drone.p, 0.3) and drone.top_at(drone.p) < 1.2 else 0.0
	if on_foot:
		hid = 1.0 if place.hidden(me.pos, 1.0 + me.z - place.z_at(me.pos)) else 0.0
	xray = lerpf(xray, clampf(hid * 1.6, 0.0, 1.0), 1.0 - exp(-dt * 7.0))
	if road_way == null: road_way = preload("res://scripts/way.gd").new(place, self)
	road_way.live(pos, vel.normalized() if vel.length() > 1.0 else fwd, vel.length(), not on_foot and not walks and not (drone and drone.out()), dt)
	if way_mat: road_way.give(way_mat)
	var on_all := mats
	if clouds: clouds.live(dt)
	clock_w += dt
	if wide:                                                 # (its squares' own, and what is drawn on them: their small window)
		for m in mats: m.set_shader_parameter("win", wide.win)
		on_all = mats.duplicate()
		for m: ShaderMaterial in wide.below: on_all.append(m)
		for s_: Variant in wide.laid.values():
			if s_ != null:
				on_all.append(s_.mat)
				road_way.give(s_.mat)
	var sky := clouds.told() if clouds else Vector4.ZERO
	var stream: RefCounted = wide.water if wide else null
	load_l.visible = wide != null and walks
	if load_l.visible: load_l.text = spider.footing()
	if stream:
		stream.live(dt)
		if walks and stream.gates != Vector2.INF:
			var met: String = stream.met(pos)
			if met != "": spider.rolls.tell(met)
			gates_l.text = stream.line(Vector2(place.d.ford[0], place.d.ford[1]))
	for m in on_all:
		if stream:
			m.set_shader_parameter("flow", stream.told())
			m.set_shader_parameter("water_time", fmod(clock_w, 4000.0))
		m.set_shader_parameter("sky_at", sky)
		m.set_shader_parameter("car", Vector4(pos.x, pos.y, z, yaw))
		m.set_shader_parameter("xray", xray)
		if drone and drone.out(): m.set_shader_parameter("who", Vector4(drone.p.x, drone.p.y, place.z_at(drone.p), 0))
		else: m.set_shader_parameter("who", Vector4(me.pos.x, me.pos.y, me.z, 0) if on_foot else Vector4(pos.x, pos.y, spider.z if walks else z, 0))
		if walks: m.set_shader_parameter("open_k", 3.0)
	car_mat.set_shader_parameter("brake", braking)

	if drone and lidar:
		_look()
	elif lidar:
		if auto_look != 0.0:
			lidar.head.x = auto_look
			lidar.idle = 0.0
		if on_foot:
			lidar.walk(_w(me.pos, me.z + 1.62), me.yaw, me.nod, me.step, body.transform)
		else: lidar.follow(body.transform, sag, vel.dot(fwd), steer, motor, dt)
	if now_: now_.live(dt)
	if auto <= 0.0 and carried.is_empty(): _over_the_edge()
	if archive: archive.live(dt)
	if charger: charger.live(dt)
	if painted:
		painted.day.rush = Input.is_physical_key_pressed(KEY_T) and not painted.day.still
		if not still: painted.day.live(dt, true)
		dash.clock = painted.day.clock()
		if lidar: lidar.pass_time(body.transform)
		if relit and not still: _daylight(dt)
	if not walks: _leave(fwd, side)
	var s := place.surface_at(pos)
	var sp := vel.length()
	dust.emitting = (s != 1 and sp > 4.0) or (sliding > 0.4 and sp > 3.0)
	if not walks: dust.position = _w(pos - fwd * 1.5, z + 0.25)
	dust.speed_scale = 1.0
	if walks: spider.draw()
	if plan: plan.draw()

	var closer := (0.34 if me.home >= 0 else 0.7) if on_foot else 0.8 if drone and drone.out() else 1.0
	width = lerpf(width, want_width * closer * (1.0 + 0.18 * clampf(sp / 25.0, 0.0, 1.0) + (0.25 * spider.glide.open if walks else 0.0)), 1.0 - exp(-dt * 3.0))
	width = minf(width, place.size)
	var view := get_viewport().get_visible_rect().size
	var tall := width * view.y / view.x
	var to := _uv(pos + vel * 0.9)
	if on_foot:
		var on := me.pos if me.home < 0 else me.pos.lerp(crew.houses[me.home].mid, 0.8)      # (in a house: all of it)
		to = Vector2(on.x, on.y * Place.SP + me.z * Place.CP)
	if walks and spider.glide.on(): to.y += maxf(spider.glide.height(), 0.0) * Place.CP * 0.72      # (it rises on the picture; the ground under it is seen too)
	if drone and drone.out(): to = drone.eye()
	at = at.lerp(to, 1.0 - exp(-dt * 2.6))
	var vh: float = place.d.far[3] if wide else place.size * Place.SP
	if tall > vh:
		tall = vh
		width = tall * view.x / view.y
	at.x = clampf(at.x, place.u0 + width / 2, place.u0 + place.size - width / 2)
	at.y = clampf(at.y, place.v0 + tall / 2, place.v0 + vh - tall / 2)
	cam.size = width
	var deep := 0.0
	if wide:                                                 # (so large that the car goes nearer the eye and farther: the eye with it, the picture too)
		deep = body.position.dot(Vector3(0, -Place.SP, -Place.CP))
		wide.holder.position = Vector3(0, -Place.SP, -Place.CP) * (deep + 500.0)
		wide.live(at, Vector2(width, tall) / 2.0, _uv(pos + vel) - _uv(pos), _uv(pos), pos)
		wide.fell.live(get_process_delta_time())
		wide.wood.live(get_process_delta_time())
		for m in mats: m.set_shader_parameter("win", wide.win)      # (it may have moved just now: a frame with the old one was dark)
	cam.position = _plane(at, Vector3(0, Place.CP, -Place.SP)) + Vector3(0, -Place.SP, -Place.CP) * (deep - 500.0)

	dash.speed = sp
	dash.visible = not on_foot and not (lidar and lidar.visible and not drone) and not (drone and drone.out())              # (else they are on the car's own dashboard)
	sound.hear(motor, sp, s, sliding)
	steam.emitting = motor.heat > motor.BOILS - 3.0 and motor.water > 0.05
	steam.position = _w(pos + fwd * 1.7, z + 0.9)
	_tell()
	if way.is_empty() or way[-1].distance_to(pos) > 3.0:
		way.append(pos)
	if small.visible: small.queue_redraw()
	code_us += Time.get_ticks_usec() - began
	if auto > 0.0:
		_auto_pictures(dt)


func _leave(fwd: Vector2, side: Vector2) -> void:            # the tracks: on the grass always, elsewhere when it slides
	var on := 0.5 if place.surface_at(pos) == 0 else 0.0
	on = maxf(on, sliding * 0.7)
	if vel.length() < 0.5:
		return
	var p := pos + fwd * axles.y
	if on < 0.05:
		if trail.size() and trail[-1] != null: trail.append(null)
		return
	if trail.size() and trail[-1] != null and (trail[-1][0] as Vector2).distance_to(p) < 0.5:
		return
	trail.append([p, side, on])
	if tracks.is_empty() or trail.size() > 30:                # (a piece of 15 m is full: the next; the oldest goes)
		if trail.size() > 2: trail = trail.slice(-2)
		var n := MeshInstance3D.new()
		n.material_override = mark_mat
		add_child(n)
		tracks.append(n)
		if tracks.size() > 24: tracks.pop_front().queue_free()
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var wide := 0.2 if truck else 0.14 if jeep else 0.1
	for i in range(1, trail.size()):
		if trail[i] == null or trail[i - 1] == null:
			continue
		for off: float in [hold.TRACK, -hold.TRACK]:
			var e := []
			for k: Array in [trail[i - 1], trail[i]]:
				for w: float in [-wide, wide]:
					var g: Vector2 = k[0] + k[1] * (off + w)
					e.append([_w(g, place.z_at(g) + 0.03), Color(0.16, 0.14, 0.08, k[2]), Vector2(0.0 if w < 0 else 1.0, 0)])
			for j: int in [0, 1, 3, 0, 3, 2]:
				v.append(e[j][0]); c.append(e[j][1]); t.append(e[j][2])
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	tracks[-1].mesh = m


func _hud() -> void:
	var l := hud
	add_child(l)
	var dress := func(b: Label, px: int) -> void:
		b.add_theme_font_size_override("font_size", px)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		b.add_theme_constant_override("outline_size", 6)
		l.add_child(b)
	dash.m = motor
	l.add_child(dash)
	dress.call(hint_l, 20)
	hint_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint_l.offset_left = -400; hint_l.offset_right = 400; hint_l.offset_top = -170; hint_l.offset_bottom = -130
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dress.call(size_l, 26)
	size_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	size_l.offset_left = -420; size_l.offset_right = 420; size_l.offset_top = 40; size_l.offset_bottom = 90
	size_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dress.call(said_l, 21)
	said_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	said_l.offset_left = -420; said_l.offset_right = 420; said_l.offset_top = -270; said_l.offset_bottom = -180
	said_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	said_l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	said_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said_l.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.075, 0.08, 0.90)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(18)
	list_l.add_theme_stylebox_override("normal", box)
	list_l.bbcode_enabled = true
	list_l.fit_content = true
	list_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_l.add_theme_font_size_override("normal_font_size", 19)
	list_l.add_theme_font_size_override("bold_font_size", 21)
	list_l.position = Vector2(24, 24)
	list_l.size = Vector2(560, 100)
	list_l.visible = false
	list_l.z_index = 5
	l.add_child(list_l)
	dress.call(help_l, 15)
	help_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help_l.position = Vector2(346, 777)
	help_l.text = "W A S D or the arrows: drive   ·   Space: handbrake   ·   E: the key, held to start   ·   F, stopped: get out, on foot: doors\nthe wheel: nearer, farther   ·   R: back on the road   ·   J: what is left to do   ·   V: from the seat, from above\nfrom the seat: the mouse looks round, C: ahead   ·   L: its looks\nT, held: time runs   ·   M: sound   ·   F3: 4K, 1080p   ·   F4: detail   ·   F5: where the time goes   ·   F6: FPS   ·   H: hide this   ·   Esc: quit"
	if not whole:
		help_l.position.x = 24
		help_l.text = "W A S D or the arrows: drive   ·   Space: handbrake   ·   F, stopped: the drone   ·   C: LiDAR, from behind, from its nose\nthe drone: W A S D, Space: the parcel, F: back; through its camera (C): the mouse turns it, W A S D, Space Ctrl: up, down, left button: the parcel\nthe wheel: nearer, farther   ·   R: back on the road   ·   P: the archive's map, all of what is there   ·   M: sound\nF3: 4K, 1080p   ·   F4: detail   ·   F5: where the time goes   ·   F6: FPS   ·   H: hide this   ·   Esc: quit"
		if wide: help_l.text = "W A S D or the arrows: drive   ·   Shift, held: sprint   ·   Space: handbrake   ·   R: back on the road   ·   the wheel: nearer, farther   ·   G: roads, houses whole\nQ: on wheels, on legs   ·   F: empty, it glides down a hill   ·   U: its new look, the first   ·   B: a container set down   ·   V: a full one taken up again   ·   Y: four full ones\nZ: the scout, to find the houses   ·   Tab: the map   ·   P: the clearing plan   ·   X: the round drones clear the old roads (with materials: mend them)\nI: the house near it: cleared, then built out of a container near it   ·   K: clouds   ·   F10: empty, to a hilltop, to glide   ·   M: sound   ·   L: listen   ·   E: look\nF3: 4K, 1080p   ·   F4: detail   ·   F5: where the time goes   ·   F6: FPS   ·   F7: 20, 10 cm   ·   O: the river rises, falls   ·   F8: the river   ·   F9: the dam, the village   ·   F11: the bunker   ·   H: hide this   ·   Esc: quit"
	fps_test.g = self
	load_l = Label.new()
	dress.call(load_l, 18)
	load_l.position = Vector2(24, 18)
	gates_l = Label.new()
	dress.call(gates_l, 18)
	gates_l.position = Vector2(24, 44)
	var over := CanvasLayer.new()
	over.layer = 5
	add_child(over)
	over.add_child(fps_test)
	l.add_child(meter)
	dress.call(sun_l, 17)
	dress.call(eye_l, 18)
	eye_l.position = Vector2(24, 52)
	sun_l.position = Vector2(24, 20)
	meter.anchor_top = 1.0; meter.anchor_bottom = 1.0
	meter.offset_left = 24.0; meter.offset_right = 24.0 + Meter.W
	var over_ := -212.0 if whole else -132.0
	meter.offset_top = over_ - Meter.H; meter.offset_bottom = over_
	meter.z_index = 6
	meter.visible = auto <= 0.0
	small = Control.new()                                    # the whole place, small: the way driven on it
	l.add_child(small)
	small.visible = whole                                    # (asleep since 28 Dec 2026: "take the small map out, we don't need it now")
	small.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var sz := Vector2(300, 300 * Place.SP)
	small.offset_left = 24; small.offset_right = 24 + sz.x; small.offset_top = -24 - sz.y; small.offset_bottom = -24
	small.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, sz)
		small.draw_rect(r.grow(3), Color(0.05, 0.05, 0.05, 0.75))
		var by := Color(0.8, 0.8, 0.8)
		if relit:
			var k: Vector3 = (painted.day.now.sun_c / PLACE_SUN * 0.7 + painted.day.now.amb_c / PLACE_SKY * 0.3)
			by = Color(minf(0.8, 0.30 + k.x * 0.5), minf(0.8, 0.34 + k.y * 0.5), minf(0.8, 0.46 + k.z * 0.4))
		small.draw_texture_rect(place.tex.map, r, false, by)
		var pt := func(p: Vector2) -> Vector2:
			var uv := _uv(p)
			return Vector2((uv.x - place.u0) / place.size, 1.0 - (uv.y - place.v0) / (place.size * Place.SP)) * sz
		if way.size() > 1:
			var ln := PackedVector2Array()
			for p in way: ln.append(pt.call(p))
			small.draw_polyline(ln, Color(1.0, 0.82, 0.25, 0.95), 2.0, true)
		if goal: goal.mark(small, pt)
		small.draw_circle(pt.call(crew.me.pos), 4.5, Color(0.1, 0.1, 0.1))
		small.draw_circle(pt.call(crew.me.pos), 3.2, Color(1.0, 0.45, 0.1)))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and plan and plan.key(e.physical_keycode): return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and plan and plan.click(e.position): return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_R: _to_road() if not (goal and goal.over) else goal.again()
			KEY_J: if goal: goal.unfold()
			KEY_V, KEY_TAB:
				if walks: spider.crates.up()                              # (a container taken up again)
				elif not drone: _change()
			KEY_L: if lidar and lidar.visible: lidar.next()
			KEY_E: if whole and motor.running and vel.length() < 1.0 and crew.me.seat == 0: motor.stop()
			KEY_F:
				if drone: drone.use()
				elif walks: spider.glide.change()                         # (down from the hill through the air)
				elif not wide: crew.use(crew.me)
			KEY_SPACE: if drone and drone.out() and not drone.eyed: drone.drop()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: _choose(e.physical_keycode - KEY_1)
			KEY_M: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
			KEY_C:
				if drone: _cameras()
				elif lidar: lidar.ahead()
			KEY_N, KEY_T:
				if not oil.is_empty() and e.physical_keycode == KEY_N and (oil_on or sun_i < 0):       # (in oils, Blender's, the game's)
					oil_on = not oil_on
					sun_i = 0 if not suns.is_empty() else -1
					_suns()
				elif not suns.is_empty() and not oil_on and (e.physical_keycode == KEY_N or (sun_i >= 0 and suns.hours.size() > 1)):
					if e.physical_keycode == KEY_T: sun_i = (sun_i + 1) % suns.hours.size()
					elif sun_i >= 0:
						sun_was = sun_i
						sun_i = -1
					else: sun_i = sun_was
					_suns()
			KEY_Q: if walks: spider.rolls.change()
			KEY_U: if walks and not spider.plain.is_empty(): spider.wear(not spider.skin.on)      # (its look: Blender's, the first)
			KEY_X: if walks: spider.balls.change()                        # (its two round drones: out, back)
			KEY_G:                                                        # (the roads and the houses of the trial as they were, as they are)
				if wide:
					wide.lose(not wide.lost)
					wide.wood.stand(wide.lost)
					wide.houses.ruin(wide.lost)
					if plan: plan.forget()
					wide.again()
			KEY_I: if wide and walks: spider.rolls.tell(wide.houses.build(pos))       # (the nearest house, one stage on)
			KEY_B:                                                        # (what is on it)
				if walks: spider.crates.down()                            # (a container set down)
				elif truck:
					freight = (freight + 1) % Truck.LOADS.size()
					_vehicle()
			KEY_Y:                                                        # (for trying things: four full ones on board)
				if walks:
					if not spider.balls.job.has("build"): spider.crates.fill(4)
					spider.rolls.tell("Four full containers on board")
			KEY_P: if archive: archive.show_it(not archive.on)
			KEY_K: if clouds: clouds.on = not clouds.on                   # (their shadows: with, without)
			KEY_O: if wide and wide.water and walks: spider.rolls.tell(wide.water.change())      # (the river: up, down)
			KEY_F9:                                                       # (to the dam, the places made in the studio, the village)
				if wide:
					if plan and plan.keeps: plan.save(plan.file); plan.bunker.keep()
					var all := places()
					carried = {"dir": all[(all.find(place_dir) + 1) % all.size()]}
					get_tree().reload_current_scene()
			KEY_F10: if walks: spider.to_hill()                           # (empty, to try the gliding)
			KEY_F8: if walks: spider.to_water()                           # (to it, and back)
			KEY_F6: meter.visible = not meter.visible
			KEY_F7:                                                       # (the map at 0.2 m a dot, at 0.1)
				if wide:
					wide.coarser = not wide.coarser
					meter.visible = true
			KEY_F5: fps_test.go()
			KEY_F4:                                                       # (the detail, by hand alone)
				less = (less + 1) % 3
				_pixels()
				meter.visible = true
			KEY_F3: _screen()
			KEY_H: help_l.visible = not help_l.visible; small.visible = help_l.visible and whole
	elif e is InputEventMouseMotion:
		if crew.me.seat < 0:
			crew.me.yaw = wrapf(crew.me.yaw - e.screen_relative.x * 0.0028, -PI, PI)
			crew.me.nod = clampf(crew.me.nod - e.screen_relative.y * 0.0028, -1.2, 1.2)
		elif lidar: lidar.turn(e.screen_relative)    # (the hand, whatever the window)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT and lidar: lidar.ahead()
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: want_width = maxf(nearest, want_width / 1.12)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: want_width = minf(WIDE_FAR if wide else place.size, want_width * 1.12)


# --- what can be done here (crew.gd), told

func _choose(i: int) -> void:
	if goal and goal.choose(i):
		return
	if i < choices.size():
		crew.start(crew.me, choices[i])


func _tell() -> void:
	var p := crew.me
	var h := ""
	choices = []
	list_l.visible = false
	if auto > 0.0:
		return
	if not p.doing.is_empty():
		var n := int(24.0 * p.doing.t / p.doing.all)
		_panel("[b]%s[/b]\n\n%s[color=#4a5258]%s[/color]" % [p.doing.say, "▬".repeat(mini(n, 24)), "▬".repeat(maxi(0, 24 - n))])
	elif p.seat >= 0:
		if walks: h = spider.rolls.said if spider.rolls.said_t > 0.0 else ""
		elif vel.length() < 0.6:
			if drone: h = drone.hint()
			elif not whole:
				h = "F: get out" if driven > 5.0 else ""
			elif things.near(pos) >= 0:
				h = "F: get out, there is something here"
			elif motor.flat() >= 0 or motor.why == "overheated" or (motor.why == "no fuel" and motor.fuel <= 0.0):
				h = "F: get out and look"
			elif not motor.running:
				h = "Hold E: the key"
		if motor.cranking > 2.5:
			h = "It turns over, but it does not catch"
	else:
		var w := crew.ways(p)
		choices = w.do
		if w.title != "":
			var t: String = "[b]" + w.title + "[/b]\n" + "\n".join(w.see)
			for c in choices.size():
				t += "\n[b]%d[/b]   %s" % [c + 1, choices[c][0]]
			if w.title == "The car":
				t += "\n\n[color=#9aa3aa]" + crew.boot() + "[/color]"
			_panel(t)
		var d := crew.at_door(p)
		var by_car: bool = p.home < 0 and crew.car_gap(p.pos) < 1.1
		if p.home >= 0:
			h = "F: go out" if d >= 0 else ""
		elif d >= 0 and crew.car_gap(p.pos) > 0.8:
			h = "F: go in"
		elif by_car:
			h = "F: get in" if p.hands == "" else ""
	hint_l.text = h
	said_l.text = p.said if p.said_t > 0.0 else ""


func _panel(t: String) -> void:
	list_l.visible = not (goal and goal.asking)
	if list_l.text != t:
		list_l.text = t


# --- the car that drives itself round the loop: the check, and the pictures

func _auto(dt: float) -> Vector3:
	if walks and not walk_to.is_empty(): return Vector3.ZERO   # (its own way: _physics_process)
	if auto_at != Vector2.INF:
		pos = auto_at
		if yaw_ != INF: yaw = yaw_
		return Vector3.ZERO
	if auto_ram:
		for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			auto_in = maxf(auto_in, -place.free_at(pos + (c * half).rotated(yaw)))
		auto_log["in"] = snappedf(auto_in, 0.01)
		auto_log.top = maxf(auto_log.top, vel.length() * 3.6)
		return Vector3(1, 0, 0) if fmod(auto_t, 8.0) < 5.0 else Vector3(0, 1, 1)
	var lp := place.loop
	var nl := lp.size()
	var side := func(k: int) -> Vector2: return (lp[(k + 2) % nl] - lp[k % nl]).normalized().rotated(-PI / 2)
	var here: Vector2 = lp[auto_i]
	var narrow: bool = place.surface_at(here) == 1 and place.surface_at(here + side.call(auto_i) * 2.9) != 1
	while lp[auto_i].distance_to(pos) < (4.5 if narrow else 6.0) + vel.length() * (0.35 if narrow else 0.45):
		auto_i += 1
		if auto_i >= nl:
			auto_i = 0
			auto_log.laps += 1
	var keep := 0.0                                          # its own side of the road (a narrow one: nearer its middle)
	if place.surface_at(lp[auto_i]) == 1: keep = 0.5 if narrow else 1.9
	var aim: Vector2 = lp[auto_i] + side.call(auto_i) * keep
	var want := wrapf((aim - pos).angle() - yaw, -PI, PI)
	var near := auto_i                                       # (and back to the line where it is, not only toward its far end)
	for k in range(1, 14):
		var o := (auto_i - k + nl) % nl
		if lp[o].distance_to(pos) < lp[near].distance_to(pos): near = o
	var right: Vector2 = side.call(near)
	want += clampf((pos - lp[near]).dot(right) - keep, -2.0, 2.0) * (0.16 if narrow else 0.12)
	var v := vel.length()
	var ok := 9.0 if narrow else 19.0                        # no faster than lets it slow down for each turn ahead
	for k in range(-4, 34, 2):                               # (from the turn it is still in)
		var a := lp[(near + k + nl) % nl]
		var b := lp[(near + k + 3 + nl) % nl]
		var c := lp[(near + k + 6 + nl) % nl]
		var bend := absf(wrapf((c - b).angle() - (b - a).angle(), -PI, PI)) / 6.0
		ok = minf(ok, sqrt(clampf((1.7 if wide else 3.0) / maxf(bend, 0.004), 6.0 if wide else 12.0, 361.0) + 2.0 * 2.0 * maxf(0.0, k * 2.0 - 2.0)))
	auto_log.top = maxf(auto_log.top, v * 3.6)
	if place.surface_at(pos) == 0: auto_log.off += dt
	if xray > 0.5:
		auto_log.hidden += dt
		if not auto_i in auto_log.at: auto_log.at.append(auto_i)
	if v < 0.5 and auto_t > 3.0: auto_log.stuck += dt
	if wide and (pos.distance_to(lp[near]) > 12.0 or (v < 0.5 and auto_t > 3.0 and fmod(auto_log.stuck, 2.0) > 1.95)):      # (lost: back on its way)
		pos = lp[near]
		yaw = (lp[(near + 2) % nl] - pos).angle()
		vel = Vector2.ZERO
		auto_i = near
		auto_log["back"] = auto_log.get("back", 0) + 1
		print("BACK on the way at %s" % pos.round())
	return Vector3(clampf((ok - v) * 0.5, 0, 1), clampf((v - ok - 0.3) * 0.7, 0, 1), clampf(want * 3.0, -1, 1))


var _shot := 0.0
var _shots := 0


func _auto_pictures(dt: float) -> void:
	auto_t += dt
	_shot += dt
	if _shot >= 1.0 and auto_dir != "-":
		_shot = 0.0
		get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [auto_dir, _shots], 0.9)
		_shots += 1
	if wide and auto_ten >= 0.0 and auto_t >= auto_ten:
		auto_ten += 2.0                                      # (and back, two seconds later)
		wide.change()
	if auto_t >= auto:
		auto_log["m"] = roundi(driven)
		if wide: auto_log["squares"] = wide.told
		print("AUTO ", auto_log)
		get_tree().quit()


## the places there are: the village, the dam, and those made by the studio's "Render for the game" (the folder harta beside the game's; tools/for_game.py);
## but those hidden in the studio's list (harta/game/hidden.json)
func places() -> PackedStringArray:
	var l := PackedStringArray()
	var a := OS.get_cmdline_user_args()
	var from := ProjectSettings.globalize_path("res://").path_join("../../harta").simplify_path()
	if a.find("--harta") >= 0: from = a[a.find("--harta") + 1]
	from = from.path_join("game")
	var t := FileAccess.get_file_as_string(from.path_join("hidden.json")) if FileAccess.file_exists(from.path_join("hidden.json")) else ""
	var hid: Variant = JSON.parse_string(t) if not t.is_empty() else null
	for n: String in ["magura_sat", "pecineagu"]:
		if not (hid is Array and hid.has(n)): l.append("res://data/" + n)
	if DirAccess.dir_exists_absolute(from):
		for n: String in DirAccess.get_directories_at(from):
			if FileAccess.file_exists(from.path_join(n).path_join("place.json")): l.append(from.path_join(n))
	if l.is_empty(): l.append("res://data/magura_sat")       # (all hidden: the game must open somewhere)
	return l


func _exit_tree() -> void:
	if plan and plan.keeps:
		plan.save(plan.file)
		plan.bunker.keep()
	if wide: wide.close()
