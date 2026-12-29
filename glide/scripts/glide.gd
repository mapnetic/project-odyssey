extends Node3D
## A motor glider over painted-map's picture of Magura in 2.5D (Adrian, 29 Dec 2026: "a journey with a plane, or rather
## a motor glider"; "I want it to be 2.5D... that is the best quality of the picture"). The picture lies on a plane
## square to a parallel camera, 35 degrees down from the south; the glider, its shadow, the clouds and the meadows'
## marks stand in the true metres in front of it.

const Land := preload("res://scripts/land.gd")
const Flight := preload("res://scripts/flight.gd")
const Craft := preload("res://scripts/craft.gd")
const Hud := preload("res://scripts/hud.gd")
const SP := Land.SP
const CP := Land.CP
const FORE := Vector3(0.0, -SP, -CP)         # the way the camera looks
const BACK := 9000.0
const BIG := 2.6                             # the glider drawn so many times its size
const BASE := 1680.0                         # m above the sea: the clouds' feet
const NEAR := 260.0                          # m of view's height, at the nearest and the farthest
const FAR := 1300.0
const NAMES := ["Zărnești", "Măgura", "The upper meadow", "The eastern houses", "Peștera"]
const LEGS := [                              # to which meadow, what, why
	[1, "Insulin", "The road up is closed. Măgura has been waiting since Monday."],
	[4, "Letters", "Forty letters from Măgura, for the neighbours down in Peștera."],
	[3, "A radio", "Mended in Peștera. These houses have heard nothing for a month."],
	[2, "Seed potatoes", "For the last house on the hill, before the season ends."],
	[0, "Cheese and good news", "From everyone up here, for Zărnești."]]

var land := Land.new()
var fly: Flight
var hud: Hud
var cam := Camera3D.new()
var craft := Node3D.new()
var prop: MeshInstance3D
var shadow: MeshInstance3D
var sun := Vector3.UP                        # towards it (east, north, up)
var size := 480.0
var size_to := 480.0
var look := Vector2.ZERO
var meta := {}
var tiles := {}                              # Vector2i -> the tile's node, or null while it is read
var got := []                                # read, to be shown: [key, Image]
var gate := Mutex.new()
var clouds := []
var birds := []
var marks := []
var ring: MeshInstance3D
var leg := 0
var done := false
var mouse := true
var hands := Vector2.ZERO                    # a trial's own: turn, nose
var auto := false
var clock := 0.0


func _ready() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/map/map.json"))
	var az := deg_to_rad(meta.sun[0])
	var alt := deg_to_rad(meta.sun[1])
	sun = Vector3(sin(az) * cos(alt), cos(az) * cos(alt), sin(alt))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation.x = -asin(SP)
	cam.near = 10.0
	cam.far = 24000.0
	add_child(cam)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.look_at_from_position(Land.world(sun) * 10.0, Vector3.ZERO)
	light.light_color = Color(1.0, 0.95, 0.85)
	light.light_energy = 1.25
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.12, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.85)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var base: Dictionary = meta.base
	_sheet(ImageTexture.create_from_image(_read("res://data/map/" + base.file, true)), base.u0, base.top, base.w * base.px, base.h * base.px, 40.0)
	fly = Flight.new(land)
	fly.lift_at = lift
	fly.said.connect(func(t: String, good: bool) -> void: hud.say(t, good))
	fly.landed.connect(_landed)
	_build_craft()
	_build_marks()
	_build_clouds()
	hud = Hud.new()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hud)
	hud.game = self
	fly.stand_on(0)
	look = _middle()
	hud.say(LEGS[0][2], true)
	_place(0.0)


func _read(path: String, mips: bool) -> Image:
	var im := Image.new()
	im.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	if mips:
		im.generate_mipmaps()
	return im


## A picture laid on the plane, its upper left corner at u0, top.
func _sheet(tex: Texture2D, u0: float, up: float, w: float, h: float, deep: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_repeat = false
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.rotation.x = cam.rotation.x
	n.position = plane(Vector2(u0 + w / 2.0, up - h / 2.0), deep)
	add_child(n)
	return n


## A place on the picture, so far behind the plane's front (m).
func plane(uv: Vector2, deep := 0.0) -> Vector3:
	return Vector3(uv.x, uv.y * CP, -uv.y * SP) + FORE * (6000.0 + deep)


func _paint(col: Color, lit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if not lit:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_craft() -> void:
	add_child(craft)
	var body := MeshInstance3D.new()
	body.mesh = Craft.body()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.metallic_specular = 0.4
	body.material_override = m
	craft.add_child(body)
	prop = MeshInstance3D.new()
	var d := CylinderMesh.new()
	d.top_radius = 0.95; d.bottom_radius = 0.95; d.height = 0.02
	prop.mesh = d
	prop.rotation.x = PI / 2.0
	prop.position = Vector3(0, 1.25, 0.9)
	prop.material_override = _paint(Color(0.9, 0.9, 0.95, 0.35))
	craft.add_child(prop)
	shadow = MeshInstance3D.new()
	shadow.mesh = Craft.shade()
	shadow.material_override = _paint(Color(0.02, 0.04, 0.05, 0.5))
	add_child(shadow)


func _flat(corners: Array, col: Color, at: Node3D) -> void:       # a quad in true metres
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(Land.world(corners[i]))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = _paint(col)
	at.add_child(n)


func _build_marks() -> void:
	for s: Dictionary in land.strips:
		var n := Node3D.new()
		add_child(n)
		marks.append(n)
		var a := deg_to_rad(s.heading)
		var f := Vector2(sin(a), cos(a))
		var r := Vector2(cos(a), -sin(a))
		var at := func(q: Vector2, up := 0.0) -> Vector3:
			return Vector3(s.x + f.x * q.x + r.x * q.y, s.y + f.y * q.x + r.y * q.y, land.strip_height(s, q) + up)
		var hl: float = s.length / 2.0
		var hw: float = s.width / 2.0
		_flat([at.call(Vector2(-hl, -hw)), at.call(Vector2(hl, -hw)), at.call(Vector2(hl, hw)), at.call(Vector2(-hl, hw))], Color(0.80, 0.86, 0.52, 0.20), n)
		var k := -hl
		while k <= hl + 0.1:                        # white boards down both sides, longer at the corners
			var long := 5.0 if absf(k) > hl - 1.0 else 2.5
			for side: float in [-1.0, 1.0]:
				_flat([at.call(Vector2(k - long, side * hw - 0.6), 0.3), at.call(Vector2(k + long, side * hw - 0.6), 0.3),
					at.call(Vector2(k + long, side * hw + 0.6), 0.3), at.call(Vector2(k - long, side * hw + 0.6), 0.3)], Color(1, 1, 0.97), n)
			k += s.length / 8.0
		var foot: Vector3 = at.call(Vector2(0, hw + 9.0))      # the windsock
		_flat([foot + Vector3(-0.2, 0, 0), foot + Vector3(0.2, 0, 0), foot + Vector3(0.2, 0, 9), foot + Vector3(-0.2, 0, 9)], Color(0.95, 0.95, 0.95), n)
		var w := Land.WIND.normalized()
		for i in 4:
			var p0 := foot + Vector3(w.x * i * 2.0, w.y * i * 2.0, 8.6 - i * 0.25)
			var p1 := foot + Vector3(w.x * (i + 1) * 2.0, w.y * (i + 1) * 2.0, 8.35 - i * 0.25)
			var t0 := 0.95 - i * 0.14
			var t1 := 0.95 - (i + 1) * 0.14
			_flat([p0 + Vector3(0, 0, t0), p1 + Vector3(0, 0, t1), p1 - Vector3(0, 0, t1), p0 - Vector3(0, 0, t0)],
				Color(0.93, 0.32, 0.10) if i % 2 == 0 else Color(1, 1, 1), n)
	ring = MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.965; t.outer_radius = 1.0; t.rings = 64
	ring.mesh = t
	ring.material_override = _paint(Color(1.0, 0.86, 0.35, 0.8))
	add_child(ring)


func _build_clouds() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var pics := []
	for i in 4:
		var im := Image.new()
		im.load_png_from_buffer(FileAccess.get_file_as_bytes("res://data/clouds/cloud_%d.png" % i))
		im.fix_alpha_edges()
		im.generate_mipmaps()
		pics.append(ImageTexture.create_from_image(im))
	var wing := SurfaceTool.new()
	wing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector3 in [Vector3(0, 0, -0.35), Vector3(1, 0.22, 0.1), Vector3(0, 0, 0.25), Vector3(0, 0, -0.35), Vector3(0, 0, 0.25), Vector3(-1, 0.22, 0.1),
			Vector3(-0.1, 0, 0.2), Vector3(0.1, 0, 0.2), Vector3(0, 0, 0.7)]:
		wing.add_vertex(q)
	var bird := wing.commit()
	var dark := _paint(Color(0.10, 0.08, 0.07))
	for q: Array in [[900, 1500, 3.4], [-150, 420, 3.0], [1750, 250, 2.8], [560, -1050, 3.6], [-1250, -480, 3.2], [2250, 2300, 2.6],
			[-700, -1900, 2.8], [1500, -1650, 3.0], [-2300, -1500, 2.6], [2450, -900, 2.6]]:
		var c := {x = float(q[0]), y = float(q[1]), s = float(q[2]), r = r.randf_range(105.0, 150.0), high = BASE + r.randf_range(-40.0, 60.0), size = r.randf_range(0.42, 0.62), fade = 1.0}
		var tex: Texture2D = pics[clouds.size() % 4]
		c.node = _sheet(tex, 0, 0, 716.8 * c.size, 448.0 * c.size, 0)
		c.node.mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		c.shade = _sheet(tex, 0, 0, 716.8 * c.size, 448.0 * c.size * 0.8, 0)
		c.shade.mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		c.shade.mesh.material.albedo_color = Color(0.02, 0.04, 0.07, 0.42)
		clouds.append(c)
		for i in 5:
			var b := MeshInstance3D.new()
			b.mesh = bird
			b.material_override = dark
			add_child(b)
			birds.append({node = b, cloud = c, r = r.randf_range(28.0, 75.0), at = r.randf() * TAU, share = r.randf_range(0.3, 0.85), w = r.randf_range(9.0, 12.0)})


## The thermals under the clouds: the air's rise here (m/s), a little sink round each.
func lift(x: float, y: float, z: float) -> float:
	var w := 0.0
	for c: Dictionary in clouds:
		var d := Vector2(x - c.x, y - c.y).length() / (c.r as float)
		if d > 4.0:
			continue
		var g := land.height(c.x, c.y)
		var up := smoothstep(20.0, 170.0, z - g) * (1.0 - smoothstep(c.high - 130.0, c.high + 10.0, z))
		w += c.s * (1.35 * exp(-d * d) - 0.35 * exp(-d * d / 3.6)) * up
	return w


func goal() -> Dictionary:
	return land.strips[LEGS[leg][0]]


func _landed(i: int) -> void:
	if i < 0:
		hud.say("Down, off the marks. E: the motor, and up again.", false)
	elif i == LEGS[leg][0] and not done:
		var what: String = LEGS[leg][1]
		if leg == LEGS.size() - 1:
			done = true
			hud.say("%s delivered. Everyone has what they needed. The sky is yours." % what, true)
		else:
			leg += 1
			hud.help = false
			hud.say("%s delivered. Next: %s to %s. %s" % [what, LEGS[leg][1].to_lower(), NAMES[LEGS[leg][0]], LEGS[leg][2]], true)
	else:
		hud.say(NAMES[i], true)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.relative.length() > 1.5:
		mouse = true
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			size_to = maxf(NEAR, size_to / 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			size_to = minf(FAR, size_to * 1.12)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E:
				if fly.state != Flight.DOWN and fly.battery > 0.02:
					fly.motor = not fly.motor
			KEY_R:
				fly.stand_on(maxi(fly.strip, 0) if fly.strip >= 0 else 0)
				fly.battery = maxf(fly.battery, 0.8)
			KEY_H:
				hud.help = not hud.help
			KEY_F3:
				hud.fps = not hud.fps
			KEY_ESCAPE:
				get_tree().quit()


func _steer() -> Vector2:                     # the bank asked for (-1 to 1), the nose
	if auto:
		return hands
	var turn := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var nose := float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	fly.brake = Input.is_physical_key_pressed(KEY_SPACE)
	if turn != 0.0:
		mouse = false
	elif mouse:                                 # towards the cursor, over the ground
		var d := get_viewport().get_mouse_position() - screen(fly.p)
		var way := Vector2(d.x, -d.y / SP)
		if d.length() > 26.0:
			turn = clampf(wrapf(atan2(way.x, way.y) - fly.hdg, -PI, PI) * 1.5, -1.0, 1.0)
	return Vector2(turn, nose)


func _physics_process(dt: float) -> void:
	var c := _steer()
	fly.step(dt, c.x, c.y)


func _process(dt: float) -> void:
	clock += dt
	size = lerpf(size, size_to, 1.0 - exp(-dt * 6.0))
	_place(dt)
	_show_tiles()
	hud.queue_redraw()


func _middle() -> Vector2:                    # between the glider and the ground under it, a little ahead
	var g := fly.p
	g.z = land.height(g.x, g.y)
	var ahead := Vector2(sin(fly.hdg), cos(fly.hdg) * SP) * fly.v * 2.2
	return (Land.uv(fly.p) * 0.62 + Land.uv(g) * 0.38) + ahead


func screen(p: Vector3) -> Vector2:           # a place, on the screen (the canvas' own points)
	return cam.unproject_position(Land.world(p)) * (get_viewport().get_visible_rect().size / Vector2(cam.get_viewport().get_visible_rect().size))


func _shade_at(p: Vector3) -> Vector3:        # where the sun throws its shadow
	var g := land.height(p.x, p.y)
	var q := p
	for i in 5:
		q = p - sun * ((p.z - g) / sun.z)
		g = lerpf(g, land.height(q.x, q.y), 0.8)
	q.z = land.height(q.x, q.y)
	return q


func _place(dt: float) -> void:
	var f := fly
	var fw := Vector3(sin(f.hdg) * cos(f.path), cos(f.hdg) * cos(f.path), sin(f.path))
	var b := Basis.looking_at(Land.world(fw), Vector3.UP).rotated(Land.world(fw).normalized(), f.bank)
	craft.transform = Transform3D(b.scaled(Vector3.ONE * maxf(BIG, size / 230.0)), Land.world(f.p) + Vector3(0, BIG - 1.0, 0))
	prop.visible = f.power > 0.05
	var s := _shade_at(f.p)
	var sw := Land.world(sun)
	var flat := Basis(Vector3(1, 0, 0), Vector3(-sw.x / sw.y, 0.02, -sw.z / sw.y), Vector3(0, 0, 1))
	shadow.transform = Transform3D(flat * craft.transform.basis, Land.world(s) + Vector3(0, 0.6, 0))
	var high := f.over()
	(shadow.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.55, 0.3, clampf(high / 600.0, 0.0, 1.0))
	# the camera, kept on the picture
	var vp := get_viewport().get_visible_rect().size
	var half := Vector2(size * vp.x / vp.y, size) / 2.0
	look = look.lerp(_middle(), 1.0 - exp(-dt * 2.2))
	var box: Array = meta.box
	look.x = clampf(look.x, box[0] + half.x, box[2] - half.x)
	look.y = clampf(look.y, box[1] + half.y, box[3] - half.y)
	cam.size = size
	cam.position = Vector3(look.x, look.y * CP, -look.y * SP) - FORE * BACK
	# the clouds
	var here := Land.uv(f.p)
	for c: Dictionary in clouds:
		c.x += Land.WIND.x * 0.22 * dt
		c.y += Land.WIND.y * 0.22 * dt
		var at := Vector3(c.x, c.y, c.high + 60.0)
		var uv := Land.uv(at)
		var away: Vector2 = (here - uv) / (Vector2(716.8, 448.0) * c.size * 0.5)
		c.fade = lerpf(c.fade, lerpf(0.16, 0.96, smoothstep(0.75, 1.35, away.length())), 1.0 - exp(-dt * 3.0))
		c.node.position = Land.world(at)
		c.node.mesh.material.albedo_color.a = c.fade
		c.shade.position = plane(Land.uv(_shade_at(at)), -20.0)
	for q: Dictionary in birds:
		var c: Dictionary = q.cloud
		var a: float = q.at + clock * q.w / q.r
		var g := land.height(c.x, c.y)
		var p := Vector3(c.x + cos(a) * q.r, c.y - sin(a) * q.r, lerpf(g + 60.0, c.high - 60.0, q.share))
		var bb := Basis.looking_at(Land.world(Vector3(-sin(a), -cos(a), 0.0)), Vector3.UP).rotated(Vector3.UP, 0.0)
		q.node.transform = Transform3D(bb * Basis(Vector3(0, 0, 1), -0.35) * Basis.from_scale(Vector3(2.6, 2.6 * (1.0 + 1.4 * sin(clock * 1.3 + q.at * 5.0)), 2.6)), Land.world(p))
	var t := goal()
	ring.visible = not done
	var beat := fmod(clock * 0.45, 1.0)
	ring.transform = Transform3D(Basis.from_scale(Vector3.ONE * lerpf(40.0, 130.0, beat)), Land.world(Vector3(t.x, t.y, t.z + 3.0)))
	(ring.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - beat)


# the fine picture's tiles round the view, read on other threads
func _show_tiles() -> void:
	var px: float = meta.px * meta.tile
	var vp := get_viewport().get_visible_rect().size
	var half := Vector2(size * vp.x / vp.y, size) / 2.0
	var a := Vector2i(floori((look.x - half.x - meta.u0) / px - 0.3), floori((meta.top - look.y - half.y) / px - 0.3))
	var b := Vector2i(floori((look.x + half.x - meta.u0) / px + 0.3), floori((meta.top - look.y + half.y) / px + 0.3))
	for j in range(maxi(a.y, 0), mini(b.y, int(meta.rows) - 1) + 1):
		for i in range(maxi(a.x, 0), mini(b.x, int(meta.cols) - 1) + 1):
			var k := Vector2i(i, j)
			if tiles.has(k):
				continue
			var path := "res://data/map/%d_%d.webp" % [j, i]
			tiles[k] = null
			if FileAccess.file_exists(path):
				WorkerThreadPool.add_task(_fetch.bind(k, path))
	gate.lock()
	var one: Array = got.pop_front() if not got.is_empty() else []
	gate.unlock()
	if not one.is_empty():
		var im: Image = one[1]
		var k: Vector2i = one[0]
		tiles[k] = _sheet(ImageTexture.create_from_image(im), meta.u0 + k.x * px, meta.top - k.y * px, im.get_width() * meta.px, im.get_height() * meta.px, 10.0)
	for k: Vector2i in tiles.keys():
		if tiles[k] != null and (k.x < a.x - 2 or k.x > b.x + 2 or k.y < a.y - 2 or k.y > b.y + 2):
			tiles[k].queue_free()
			tiles.erase(k)


func _fetch(k: Vector2i, path: String) -> void:
	var im := _read(path, true)
	gate.lock()
	got.append([k, im])
	gate.unlock()
