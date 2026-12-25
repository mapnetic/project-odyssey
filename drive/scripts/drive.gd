extends Node3D
## The drive probe (Adrian, 25 Dec 2026: "I think this would suit a game with a car in which you drive on the road"): a
## car on painted-map's picture of a real place at 0.1 m a pixel. The picture stays a picture: the car is a small 3D
## model in front of it, drawn by the same parallel view, and the shaders hide it behind the trees and houses, open them
## round it, light it by the shade it stands in, and lay its shadow on the ground.
##   godot --path drive -- [--place <folder>] [--width <m>] [--auto <seconds> <folder for pictures, or -> [--from <point of the loop>]]

const Place := preload("res://scripts/place.gd")
const CarMesh := preload("res://scripts/car_mesh.gd")
const Lidar := preload("res://scripts/lidar.gd")
const HALF := Vector2(2.18, 0.80)
const BASE := 2.44
#              grass, asphalt, a village street
const GRIP := [5.0, 9.0, 7.0]
const ROLL := [1.5, 0.15, 0.30]          # m/s2 lost to the surface
const TOP := [11.0, 42.0, 30.0]          # m/s past which it drags much more

var place := Place.new()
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
var was_vf := 0.0
var xray := 0.0
var turned := 0.0
var at := Vector2.ZERO                   # the camera's middle on the picture (u, v)
var width := 90.0                       # m across the screen
var want_width := 90.0
var driven := 0.0

var cam := Camera3D.new()
var body := Node3D.new()
var wheels: Array[Node3D] = []
var mats: Array[ShaderMaterial] = []
var car_mat: ShaderMaterial
var mark_mat: ShaderMaterial
var tracks := MeshInstance3D.new()
var trail := []                          # [left, right, side, strength], null: a gap
var dust := CPUParticles3D.new()
var hud := CanvasLayer.new()
var speed_l := Label.new()
var help_l := Label.new()
var small: Control
var lidar: Lidar = null                  # the view from the driver's seat, in its window
var way := PackedVector2Array()

var auto := 0.0
var auto_dir := ""
var auto_echo := false                   # (--echo: the LiDAR in its other look)
var auto_large := false                  # (--large: its window large)
var auto_ram := false                    # (--ram: the gas down and no steering, into whatever stands there)
var auto_in := 0.0                       # the deepest a corner of it got into something
var auto_i := 0
var auto_t := 0.0
var auto_log := {"top": 0.0, "hits": 0, "hidden": 0.0, "off": 0.0, "laps": 0, "stuck": 0.0, "at": []}


func _ready() -> void:
	var dir := "res://data/petresti"
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--place": dir = a[i + 1]
		if a[i] == "--auto": auto = float(a[i + 1]); auto_dir = a[i + 2]
		if a[i] == "--width": want_width = float(a[i + 1]); width = want_width
		if a[i] == "--echo": auto_echo = true
		if a[i] == "--large": auto_large = true
		if a[i] == "--ram": auto_ram = true
		if a[i] == "--from": auto_i = int(a[i + 1])
	if not place.open(dir):
		push_error("no place in " + dir)
		get_tree().quit(1)
		return
	org = Vector3(place.u0 + place.size / 2, place.y0 + place.size / 2, place.zmin)
	var sun := Vector2(deg_to_rad(place.d.sun[0]), deg_to_rad(place.d.sun[1]))
	var to_sun := Vector3(sin(sun.x) * cos(sun.y), cos(sun.x) * cos(sun.y), sin(sun.y))
	var back := _mat("place", to_sun)
	back.set_shader_parameter("map_t", place.tex.map)
	back.set_shader_parameter("under_t", place.tex.under)
	car_mat = _mat("car", to_sun)
	car_mat.set_shader_parameter("paint", Color(0.56, 0.33, 0.17))
	mark_mat = _mat("mark", to_sun)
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
	add_child(q)

	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 1.0
	cam.far = 1200.0
	cam.cull_mask = 1
	cam.rotation = Vector3(deg_to_rad(-35), 0, 0)
	add_child(cam)

	var cm := CarMesh.new()
	var b := MeshInstance3D.new()
	b.mesh = cm.body()
	b.material_override = car_mat
	body.add_child(b)
	b.name = "body"
	var wm := cm.wheel()
	for x: float in [CarMesh.AXLE_F, CarMesh.AXLE_R]:
		for y: float in [0.745, -0.745]:
			var h := Node3D.new()
			h.position = Vector3(x, CarMesh.WHEEL_R, -y)
			var w := MeshInstance3D.new()
			w.mesh = wm
			w.material_override = car_mat
			h.add_child(w)
			body.add_child(h)
			wheels.append(h)
	add_child(body)
	tracks.material_override = mark_mat
	add_child(tracks)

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

	_hud()
	_start()
	lidar = Lidar.new()
	hud.add_child(lidar)
	if not lidar.open(self, dir, place, org):
		lidar.queue_free()
		lidar = null
	else:
		if auto_echo: lidar.next()
		if auto_large: lidar.resize()
	at = _uv(pos)


func _mat(name_: String, to_sun: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % name_)
	m.set_shader_parameter("win", Vector4(place.u0, place.v0, place.size, place.size * Place.SP))
	m.set_shader_parameter("org", org)
	m.set_shader_parameter("to_sun", to_sun)
	m.set_shader_parameter("hide_t", place.tex.hide)
	m.set_shader_parameter("ground_y_t", place.tex.ground_y)
	m.set_shader_parameter("light_t", place.tex.light)
	mats.append(m)
	return m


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
	vel = Vector2.ZERO
	spin = 0.0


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


# --- the driving

func _physics_process(dt: float) -> void:
	if place.loop.is_empty() and place.height.is_empty():
		return
	var gas := Input.get_action_strength("ui_up")
	var brk := Input.get_action_strength("ui_down")
	var turn := Input.get_action_strength("ui_left") - Input.get_action_strength("ui_right")
	if Input.is_physical_key_pressed(KEY_W): gas = 1.0
	if Input.is_physical_key_pressed(KEY_S): brk = 1.0
	if Input.is_physical_key_pressed(KEY_A): turn = 1.0
	if Input.is_physical_key_pressed(KEY_D): turn = -1.0
	var hand := Input.is_physical_key_pressed(KEY_SPACE)
	if Input.get_connected_joypads().size():
		gas = maxf(gas, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
		brk = maxf(brk, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
		var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(jx) > 0.12: turn = -jx
		hand = hand or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if auto > 0.0:
		var c := _auto(dt)
		gas = c.x; brk = c.y; turn = c.z; hand = false

	var fwd := Vector2.from_angle(yaw)
	var left := fwd.orthogonal() * -1.0
	if left.dot(Vector2(-fwd.y, fwd.x)) < 0: left = -left
	var vf := vel.dot(fwd)
	var vl := vel.dot(left)
	var s := place.surface_at(pos)
	var grip: float = GRIP[s]
	var v := absf(vf)

	# along: the engine (its power, its pull), the brakes, the surface, the air, the hill
	var acc := 0.0
	var rev := brk > 0.05 and vf < 0.6                       # (the brake, standing: backwards)
	if rev:
		acc -= brk * 2.6 * clampf(1.0 - v / 7.0, 0.0, 1.0)
	else:
		acc += gas * minf(minf(4.4, grip * 0.6), 40.0 / maxf(v, 1.0))
		acc -= brk * minf(8.0, grip * 0.95) * signf(vf) * clampf(v * 2.0, 0.0, 1.0)
	if hand: acc -= signf(vf) * grip * 0.45 * clampf(v, 0.0, 1.0)
	var idle := 0.35 if gas < 0.05 and not rev else 0.0      # (the engine's own braking)
	acc -= signf(vf) * (ROLL[s] + idle + maxf(0.0, v - TOP[s]) * 1.2 + 0.0011 * v * v) * clampf(v * 3.0, 0.0, 1.0)
	acc -= 9.81 * place.slope_at(pos).dot(fwd) * (0.0 if v < 0.15 and gas < 0.05 and not rev else 1.0)
	vf += acc * dt
	if v < 0.15 and gas < 0.05 and not rev: vf = move_toward(vf, 0.0, dt)

	# across: the wheels' angle (less at speed), the tyres' hold
	var most := minf(0.60, atan(BASE * grip * 1.12 / maxf(v * v, 1.0)))
	steer = move_toward(steer, turn * most, dt * (2.4 if absf(turn) > 0.05 else 3.2))
	steer = clampf(steer, -most - 0.05, most + 0.05)
	var want := vf * tan(steer) / BASE
	spin = lerpf(spin, want * (1.35 if hand and v > 4.0 else 1.0), 1.0 - exp(-dt * (4.0 if hand else 9.0)))
	var hold := grip * (0.35 if hand else 1.0) * dt
	sliding = clampf((absf(vl) - 0.5) / 2.0, 0.0, 1.0)
	vl = move_toward(vl, 0.0, hold)
	vel = fwd * vf + left * vl
	yaw = wrapf(yaw + spin * dt, -PI, PI)
	pos += vel * dt
	driven += vel.length() * dt
	braking = move_toward(braking, 1.0 if (brk > 0.05 and not rev) or hand else 0.0, dt * 10.0)

	_bump()
	# the body on its springs: back under the engine, down at the front under the brakes, out in the curves
	var push := Vector2((vf - was_vf) / dt, vf * spin)
	was_vf = vel.dot(fwd)
	lean_v += (push.clampf(-9, 9) * Vector2(0.008, 0.009) - lean) * 90.0 * dt - lean_v * 9.0 * dt
	lean += lean_v * dt
	turned += vf / CarMesh.WHEEL_R * dt
	bumped = maxf(0.0, bumped - dt)


func _bump() -> void:
	var fwd := Vector2.from_angle(yaw)
	var side := Vector2(-fwd.y, fwd.x)
	for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0),
			Vector2(0.4, 1), Vector2(0.4, -1), Vector2(-0.4, 1), Vector2(-0.4, -1)]:
		var arm := fwd * c.x * HALF.x + side * c.y * HALF.y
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
			var j := -1.2 * vn / (1.0 + ra * ra / 1.9)
			vel += n * j
			var t := Vector2(-n.y, n.x)
			vel -= t * vel.dot(t) * minf(0.25, j * 0.04)
			spin += ra * j / 1.9
			if vn < -1.0 and bumped <= 0.0:
				bumped = 0.4
				auto_log.hits += 1


# --- the picture

func _process(dt: float) -> void:
	if place.height.is_empty():
		return
	var z := place.z_at(pos)
	var sl := place.slope_at(pos)
	var fwd := Vector2.from_angle(yaw)
	var side := Vector2(-fwd.y, fwd.x)
	var f3 := Vector3(fwd.x, sl.dot(fwd), -fwd.y).normalized()
	var u3 := Vector3(-sl.x, 1.0, sl.y).normalized()
	body.transform = Transform3D(Basis(f3, u3, f3.cross(u3).normalized()).orthonormalized(), _w(pos, z))
	(body.get_node("body") as Node3D).transform = Transform3D(Basis(Vector3(0, 0, 1), lean.x) * Basis(Vector3(1, 0, 0), lean.y), Vector3.ZERO)
	for i in 4:
		var w := wheels[i]
		w.rotation.y = steer if i < 2 else 0.0
		(w.get_child(0) as Node3D).rotation.z = -turned

	# is it behind something? the picture opens round it
	var hid := 0.0
	for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(0, 0)]:
		if place.hidden(pos + fwd * c.x * 1.7 + side * c.y * 0.6, 0.7): hid += 0.2
	xray = lerpf(xray, clampf(hid * 1.6, 0.0, 1.0), 1.0 - exp(-dt * 7.0))
	for m in mats:
		m.set_shader_parameter("car", Vector4(pos.x, pos.y, z, yaw))
		m.set_shader_parameter("xray", xray)
	car_mat.set_shader_parameter("brake", braking)

	if lidar:
		lidar.follow(body.transform, lean, vel.length(), steer, dt)
	_leave(fwd, side)
	var s := place.surface_at(pos)
	var sp := vel.length()
	dust.emitting = (s != 1 and sp > 4.0) or (sliding > 0.4 and sp > 3.0)
	dust.position = _w(pos - fwd * 1.5, z + 0.25)
	dust.speed_scale = 1.0

	width = lerpf(width, want_width * (1.0 + 0.18 * clampf(sp / 25.0, 0.0, 1.0)), 1.0 - exp(-dt * 3.0))
	width = minf(width, place.size)
	var view := get_viewport().get_visible_rect().size
	var tall := width * view.y / view.x
	var to := _uv(pos + vel * (0.4 if lidar and lidar.visible and lidar.large else 0.9))
	if lidar:                                                # (room for the LiDAR's window)
		to += lidar.aside() * Vector2(width, tall)
	at = at.lerp(to, 1.0 - exp(-dt * 2.6))
	var vh := place.size * Place.SP
	if tall > vh:
		tall = vh
		width = tall * view.x / view.y
	at.x = clampf(at.x, place.u0 + width / 2, place.u0 + place.size - width / 2)
	at.y = clampf(at.y, place.v0 + tall / 2, place.v0 + vh - tall / 2)
	cam.size = width
	if lidar:
		var c := (_uv(pos) - at) / Vector2(width, tall)
		lidar.clear_of(Vector2(0.5 + c.x, 0.5 - c.y) * view, dt)
	cam.position = _plane(at, Vector3(0, Place.CP, -Place.SP)) - Vector3(0, -Place.SP, -Place.CP) * 500.0

	speed_l.text = "%d km/h" % roundi(sp * 3.6)
	if way.is_empty() or way[-1].distance_to(pos) > 3.0:
		way.append(pos)
	small.queue_redraw()
	if auto > 0.0:
		_auto_pictures(dt)


func _leave(fwd: Vector2, side: Vector2) -> void:            # the tracks: on the grass always, elsewhere when it slides
	var on := 0.5 if place.surface_at(pos) == 0 else 0.0
	on = maxf(on, sliding * 0.7)
	if vel.length() < 0.5:
		return
	var p := pos + fwd * CarMesh.AXLE_R
	if on < 0.05:
		if trail.size() and trail[-1] != null: trail.append(null)
		return
	if trail.size() and trail[-1] != null and (trail[-1][0] as Vector2).distance_to(p) < 0.5:
		return
	trail.append([p, side, on])
	if trail.size() > 700:
		trail = trail.slice(trail.size() - 700)
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	for i in range(1, trail.size()):
		if trail[i] == null or trail[i - 1] == null:
			continue
		for off: float in [0.68, -0.68]:
			var e := []
			for k: Array in [trail[i - 1], trail[i]]:
				for w: float in [-0.1, 0.1]:
					var g: Vector2 = k[0] + k[1] * (off + w)
					e.append([_w(g, place.z_at(g) + 0.03), Color(0.16, 0.14, 0.08, k[2] * minf(1.0, i / 120.0)), Vector2(0.0 if w < 0 else 1.0, 0)])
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
	tracks.mesh = m


func _hud() -> void:
	var l := hud
	add_child(l)
	var dress := func(b: Label, px: int) -> void:
		b.add_theme_font_size_override("font_size", px)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		b.add_theme_constant_override("outline_size", 6)
		l.add_child(b)
	dress.call(speed_l, 40)
	speed_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_l.offset_left = -260; speed_l.offset_top = -78; speed_l.offset_right = -28; speed_l.offset_bottom = -18
	speed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dress.call(help_l, 15)
	help_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	help_l.position = Vector2(346, 836)
	help_l.text = "W A S D or the arrows: drive   ·   Space: handbrake   ·   the wheel: nearer, farther   ·   R: back on the road\nL: the LiDAR's look, off   ·   Tab: its size   ·   H: hide this   ·   Esc: quit"
	small = Control.new()                                    # the whole place, small: the way driven on it
	l.add_child(small)
	small.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	var sz := Vector2(300, 300 * Place.SP)
	small.offset_left = 24; small.offset_right = 24 + sz.x; small.offset_top = -24 - sz.y; small.offset_bottom = -24
	small.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, sz)
		small.draw_rect(r.grow(3), Color(0.05, 0.05, 0.05, 0.75))
		small.draw_texture_rect(place.tex.map, r, false, Color(0.8, 0.8, 0.8))
		var pt := func(p: Vector2) -> Vector2:
			var uv := _uv(p)
			return Vector2((uv.x - place.u0) / place.size, 1.0 - (uv.y - place.v0) / (place.size * Place.SP)) * sz
		if way.size() > 1:
			var ln := PackedVector2Array()
			for p in way: ln.append(pt.call(p))
			small.draw_polyline(ln, Color(1.0, 0.82, 0.25, 0.95), 2.0, true)
		small.draw_circle(pt.call(pos), 4.5, Color(0.1, 0.1, 0.1))
		small.draw_circle(pt.call(pos), 3.2, Color(1.0, 0.45, 0.1)))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_R: _to_road()
			KEY_L: if lidar: lidar.next()
			KEY_TAB: if lidar: lidar.resize()
			KEY_H: help_l.visible = not help_l.visible; small.visible = help_l.visible
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: want_width = maxf(45.0, want_width / 1.12)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: want_width = minf(place.size, want_width * 1.12)


# --- the car that drives itself round the loop: the check, and the pictures

func _auto(dt: float) -> Vector3:
	if auto_ram:
		for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			auto_in = maxf(auto_in, -place.free_at(pos + (c * HALF).rotated(yaw)))
		auto_log["in"] = snappedf(auto_in, 0.01)
		auto_log.top = maxf(auto_log.top, vel.length() * 3.6)
		return Vector3(1, 0, 0) if fmod(auto_t, 8.0) < 5.0 else Vector3(0, 1, 1)
	var lp := place.loop
	var nl := lp.size()
	while lp[auto_i].distance_to(pos) < 6.0 + vel.length() * 0.45:
		auto_i += 1
		if auto_i >= nl:
			auto_i = 0
			auto_log.laps += 1
	var aim := lp[auto_i]
	if place.surface_at(aim) == 1:                           # (its own side of the road)
		aim += (lp[(auto_i + 2) % nl] - aim).normalized().rotated(-PI / 2) * 1.9
	var want := wrapf((aim - pos).angle() - yaw, -PI, PI)
	var bend := 0.0                                          # the sharpest turn over the braking distance ahead
	for k in range(0, 14, 2):
		var a := lp[(auto_i + k) % nl]
		var b := lp[(auto_i + k + 3) % nl]
		var c := lp[(auto_i + k + 6) % nl]
		bend = maxf(bend, absf(wrapf((c - b).angle() - (b - a).angle(), -PI, PI)) / 6.0)
	var v := vel.length()
	var ok := clampf(sqrt(4.0 / maxf(bend, 0.004)), 4.0, 19.0)
	auto_log.top = maxf(auto_log.top, v * 3.6)
	if place.surface_at(pos) == 0: auto_log.off += dt
	if xray > 0.5:
		auto_log.hidden += dt
		if not auto_i in auto_log.at: auto_log.at.append(auto_i)
	if v < 0.5 and auto_t > 3.0: auto_log.stuck += dt
	return Vector3(clampf((ok - v) * 0.5, 0, 1), clampf((v - ok - 0.5) * 0.4, 0, 1), clampf(want * 3.0, -1, 1))


var _shot := 0.0
var _shots := 0


func _auto_pictures(dt: float) -> void:
	auto_t += dt
	_shot += dt
	if _shot >= 1.0 and auto_dir != "-":
		_shot = 0.0
		get_viewport().get_texture().get_image().save_jpg("%s/%03d.jpg" % [auto_dir, _shots], 0.9)
		_shots += 1
	if auto_t >= auto:
		auto_log["m"] = roundi(driven)
		print("AUTO ", auto_log)
		get_tree().quit()
