extends Node3D
## The drone on the car's roof (Adrian, 28 Dec 2026: "or the car to be driven from a distance, without a driver... to have fixed
## fpv cameras too... to be able to carry the drone on it?"). The car stops at the gate, the drone takes the parcel into the yard.
## Flown as the operator's quadcopter (Adrian, 29 Dec: "the drone's control with the mouse, exactly the same as in the project with the
## operator"; godot/scripts/quad.gd and cockpit.gd, their figures): the mouse turns it where one looks; W S its power, which stays; A D
## sideways; Space up, Ctrl down; X: no power; the right button: look round; the wheel: zoom. Here besides: the left button lets the parcel
## down (over one, with none: takes it), F up, or back to the car; and it lifts itself over the roofs and crowns in its way.

const CarMesh := preload("res://scripts/car_mesh.gd")
const FAST := 11.0                       # m/s, home by itself
# as quad.gd has them
const AHEAD := 18.0                      # m/s: full ahead
const ASIDE := 8.0                       # m/s
const ACC := 2.0                         # m/s2: to a faster speed, a slower one
const DEC := 5.0
const TAU_V := 1.0                       # s: how slowly the speed comes to the one asked
const THROTTLE_S := 2.5                  # s: W held from none to full (the speed the square of it)
const TURN := deg_to_rad(90.0)           # a second
const TURN_TAU := 0.25
const TURN_PER := 4.0
const RISE := 5.0                        # m/s
const SINK := 4.0
# as cockpit.gd has them
const PER_PX := 0.0022                   # radians for a pixel of the mouse, at FOV
const FOV := 60.0
const ZOOM := Vector2(7.5, 75.0)
const LEAD := deg_to_rad(35.0)           # the aim before the nose at most, and up or down
const LEAD_UP := deg_to_rad(25.0)
const LOOK_DOWN := deg_to_rad(-89.0)
const LOOK_UP := deg_to_rad(60.0)
const LOOK_BACK := 6.0
const AIM_KEYS := deg_to_rad(50.0)       # a second: the arrows
const OVER := 3.0                        # m kept over roofs and crowns, by itself
const LOW := 2.5                         # and over the ground, but to let go
const START := 8.0                       # m: it goes up to
const HIGH := 60.0                       # m: and no higher over the ground
const FAR := 130.0                       # m from the car: its radio's reach
const NEAR := 4.5                        # m from the mark: delivered
const SEAT := Vector3(-0.72, 0.0, 2.20)  # on the car's rack: forward, left, up
const BIG := 1.35                        # (it is to be seen from 60 m up)
const UP := 1.0                          # (its mesh stands so much over its node: car.gdshader darkens what is low)
const CARD := Color(0.47, 0.33, 0.19, 1)

enum {ABOARD, FLYING, LOWERING, HOME}

var g: Node                              # drive.gd
var state := ABOARD
var p := Vector2.ZERO
var v := Vector2.ZERO
var h := 0.0                             # over the ground under it
var alt := 0.0                           # the same, over the sea
var climb := 0.0
var face := 0.0
var tilt := Vector2.ZERO
var loaded := true
var parcels := []                        # those on the ground: {node, p, z, vz, i}
var yards := []                          # {no, at, done}
var next := 0
var tops: PackedByteArray
var tn := 0
var look := 0.0                          # where the mouse points: round (as yaw), up
var nod := 0.0
var turned := Vector2.ZERO               # the right button held: looking round
var round := false
var throttle := 0.0
var ahead := 0.0                         # m/s, along its nose
var aside := 0.0                         # to its right
var turning := 0.0
var level := 0.0                         # the height it holds, over the sea
var fov := FOV
var held := false                        # the mouse is the drone's
var link := 1.0
var aim := Vector2.ZERO                  # where the left button was pressed
var blurs: Array[MeshInstance3D] = []

var craft := Node3D.new()
var props: Array[Node3D] = []
var box: MeshInstance3D
var box_mesh: ArrayMesh
var shade: MeshInstance3D
var spot: MeshInstance3D                 # where a parcel would fall now
var mark: MeshInstance3D                 # the yard it is for
var over := Control.new()
var say_l := Label.new()


## false: the place has nobody to bring anything to
func open(game: Node, dir: String) -> bool:
	g = game
	var js := FileAccess.get_file_as_string(dir + "/parcels.json")
	if js.is_empty() or not FileAccess.file_exists(dir + "/tops.png"):
		return false
	for y: Dictionary in JSON.parse_string(js): yards.append({"no": y.no, "at": Vector2(y.at[0], y.at[1]), "done": false})
	var im: Image = g.place._image(dir + "/tops.png")
	tops = im.get_data()
	tn = im.get_width()
	_build()
	shade = _disc(0.95, Color(0.05, 0.03, 0.07, 0.62), 0.0)
	spot = _disc(0.75, Color(1.0, 0.97, 0.88, 0.85), 1.0, 0.09)
	mark = _disc(2.6, Color(1.0, 0.62, 0.20, 0.95), 1.0, 0.045)
	mark.layers = 3
	g.hud.add_child(over)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	return true


func _build() -> void:
	var m := CarMesh.new()
	m.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.80, 0.77, 0.66, 1)
	m.block([-0.36, 0.40, 0.21, UP], [-0.30, 0.30, 0.15, UP + 0.17], white, 0.0, true)
	m.block([0.22, 0.42, 0.10, UP + 0.02], [0.24, 0.40, 0.08, UP + 0.12], CarMesh.DARK, 0.0, true)               # (its camera)
	m.block([-0.20, 0.06, 0.09, UP + 0.17], [-0.18, 0.04, 0.07, UP + 0.23], Color(0.75, 0.27, 0.06, 1))
	for x: float in [1.0, -1.0]:
		for y: float in [1.0, -1.0]:
			var a := Vector3(0.20 * x, 0.12 * y, UP + 0.12)
			var b := Vector3(0.62 * x, 0.60 * y, UP + 0.16)
			var w := Vector3(-(b - a).y, (b - a).x, 0).normalized() * 0.045
			m.mid = Vector3(0, 0, UP - 1.0)
			m.quad(a - w, b - w, b + w, a + w, CarMesh.DARK)
			m.block([b.x - 0.07, b.x + 0.07, 0.07, UP + 0.08], [b.x - 0.06, b.x + 0.06, 0.06, UP + 0.24], Color(0.75, 0.27, 0.06, 1), b.y)
	for y: float in [0.24, -0.24]: m.block([-0.30, 0.30, 0.02, UP - 0.16], [-0.30, 0.30, 0.02, UP - 0.12], CarMesh.DARK, y, true)
	var i := MeshInstance3D.new()
	i.mesh = m.st.commit()
	i.material_override = g.car_mat
	i.position.y = -UP
	craft.add_child(i)
	for x: float in [0.62, -0.62]:
		for y: float in [0.60, -0.60]:
			var q := CarMesh.new()
			q.st.begin(Mesh.PRIMITIVE_TRIANGLES)
			q.block([-0.36, 0.36, 0.030, UP], [-0.36, 0.36, 0.024, UP + 0.012], CarMesh.DARK)
			var n := MeshInstance3D.new()
			n.mesh = q.st.commit()
			n.material_override = g.car_mat
			n.position = Vector3(x, 0.26 - UP, -y)
			craft.add_child(n)
			props.append(n)
	var b_ := CarMesh.new()
	b_.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b_.block([-0.24, 0.24, 0.19, UP], [-0.24, 0.24, 0.19, UP + 0.27], CARD, 0.0, true)
	b_.block([-0.035, 0.035, 0.194, UP], [-0.035, 0.035, 0.194, UP + 0.275], Color(0.66, 0.55, 0.36, 1))
	box_mesh = b_.st.commit()
	box = _parcel(craft)
	box.scale = Vector3.ONE / BIG
	box.position.y = -0.21 - UP / BIG
	craft.scale = Vector3.ONE * BIG
	add_child(craft)
	for i_ in 4:                                                                       # (the props' blur)
		var n := _disc(0.40 * BIG, Color(0.93, 0.90, 0.82, 0.34), 0.0)
		blurs.append(n)


func _parcel(to: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = box_mesh
	n.material_override = g.car_mat
	to.add_child(n)
	return n


func _disc(r: float, c: Color, ring: float, thin := 0.1) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(r, r) * 2.0
	n.mesh = q
	var m: ShaderMaterial = g._mat("aim", Vector3.UP)
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("ring", ring)
	m.set_shader_parameter("thin", thin)
	n.material_override = m
	n.visible = false
	add_child(n)
	return n


func top_at(q: Vector2) -> float:                            # of what stands there, over the ground
	var i := clampi(int((q.x - g.place.u0) / g.place.size * tn), 0, tn - 1)
	var j := clampi(int((g.place.y0 + g.place.size - q.y) / g.place.size * tn), 0, tn - 1)
	return tops[j * tn + i] / 5.0


func _high(q: Vector2) -> float:                             # the highest thing round there, over the sea
	var m := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(1.3, 0), Vector2(-1.3, 0), Vector2(0, 1.3), Vector2(0, -1.3)]:
		m = maxf(m, g.place.z_at(q + o) + top_at(q + o))
	return m


func out() -> bool:
	return state != ABOARD


func _roof() -> Vector2:
	return g.pos + Vector2.from_angle(g.yaw) * SEAT.x


func say(t: String) -> void:
	g.crew.me.say(t)


# --- F, the mouse and the left button

func use() -> void:
	match state:
		ABOARD:
			if g.vel.length() > 0.6:
				say("Stop first: it lifts off a car that stands.")
				return
			state = FLYING
			p = _roof()
			v = Vector2.ZERO
			face = g.yaw
			alt = g.place.z_at(p) + SEAT.z
			climb = 0.0
			level = g.place.z_at(p) + START
			fov = FOV
			_take()
		FLYING: state = HOME
		LOWERING, HOME: _take()


func _take() -> void:                                        # by hand, from as it is
	state = FLYING
	throttle = 0.0
	ahead = v.dot(Vector2.from_angle(face))
	aside = v.dot(Vector2.from_angle(face - PI / 2))
	turning = 0.0
	look = face
	nod = 0.0
	turned = Vector2.ZERO
	round = false
	_hold(true)


func _hold(on: bool) -> void:
	held = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:                       # (another window before it: the mouse let go)
	if g and out():
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT: _hold(false)
		elif what == NOTIFICATION_APPLICATION_FOCUS_IN: _hold(true)


func _own_eye() -> bool:
	return g.lidar != null and g.lidar.visible


func _input(e: InputEvent) -> void:
	if g == null or not out(): return
	if e is InputEventMouseMotion:
		if held: aim_by(e.screen_relative)
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					if held: drop()
					else: _hold(true)
			MOUSE_BUTTON_RIGHT: round = e.pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if not _own_eye(): return                    # (from above: the map's)
				if e.pressed: fov = clampf(fov * pow(0.88, 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0), ZOOM.x, ZOOM.y)
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


## the mouse moved, px: the aim with it, never far round from the nose
func aim_by(move: Vector2) -> void:
	var k := PER_PX * (fov / FOV if _own_eye() else 1.0)
	if round and _own_eye():
		turned = Vector2(clampf(turned.x - move.x * k, -PI, PI), clampf(turned.y - move.y * k, LOOK_DOWN, LOOK_UP))
		return
	look = face + clampf(wrapf(look - face, -PI, PI) - move.x * k, -LEAD, LEAD)
	nod = clampf(nod - move.y * k, -LEAD_UP, LEAD_UP)


## its own camera's way to look, held level
func sight() -> Basis:
	var up := clampf(nod + turned.y, LOOK_DOWN, LOOK_UP) if state != LOWERING else -1.1
	return Basis(Vector3.UP, look + turned.x) * Basis(Vector3(0, 0, 1), up)


func drop() -> void:
	if state != FLYING:
		return
	if not loaded and _under() < 0:
		say("No parcel on it. F: back to the car for the next one." if left() > 0 else "Nothing left to bring. F: back to the car.")
	elif top_at(p) > 1.2:
		say("Not here: a roof or a tree is under it.")
	elif g.place.free_at(p) < 0.5:
		say("Too close to a wall or a fence.")
	else:
		state = LOWERING
		aim = p


func _under() -> int:                                        # the parcel on the ground beneath
	for i in parcels.size():
		if parcels[i].i < 0 and parcels[i].p.distance_to(p) < 1.6: return i
	return -1


func left() -> int:
	return yards.reduce(func(a: int, y: Dictionary) -> int: return a + (0 if y.done else 1), 0)


func _let_go() -> void:
	_take()
	if loaded:
		loaded = false
		var n := _parcel(self)
		parcels.append({"node": n, "p": p, "z": h - 0.29, "vz": 0.0, "i": -1, "yaw": face, "new": true})
	else:
		var i := _under()
		if i >= 0:
			parcels[i].node.queue_free()
			parcels.remove_at(i)
			loaded = true


func _landed(k: Dictionary) -> void:
	k.new = false
	var y: Dictionary = yards[next]
	var d: float = k.p.distance_to(y.at)
	if d > NEAR:
		say("That is not No. %s's yard, %d m off. The left button over the parcel takes it up again." % [y.no, roundi(d)])
		return
	y.done = true
	k.i = next
	for i in yards.size():
		if not yards[i].done:
			next = i
			break
	say("No. %s has its parcel, %.1f m from the mark.  %s" % [y.no, d, "All delivered." if left() == 0 else "F: back for the next one."])


# --- each frame

func live(dt: float) -> void:
	var fwd := Vector2.from_angle(g.yaw)
	var cam_on: bool = g.lidar != null and g.lidar.visible
	if state == ABOARD:
		if not loaded and left() > 0: loaded = true
		var car: Transform3D = g.body.transform * (g.body.get_node("body") as Node3D).transform
		craft.transform = car * Transform3D(Basis.IDENTITY, Vector3(SEAT.x, SEAT.z, 0) + Vector3(0, 0.0, 0))
		p = _roof()
		face = g.yaw
		link = 1.0
		if held: _hold(false)
	else:
		_fly(dt)
		var b := Basis(Vector3.UP, face)
		var f2 := Vector2.from_angle(face)
		var lean := Vector2(tilt.dot(f2), tilt.dot(Vector2(-f2.y, f2.x)))
		craft.transform = Transform3D(b * Basis(Vector3(0, 0, 1), -lean.x) * Basis(Vector3(1, 0, 0), -lean.y), g._w(p, alt))
	craft.transform = craft.transform.scaled_local(Vector3.ONE * BIG)
	for i in 4:
		blurs[i].visible = state != ABOARD
		blurs[i].transform = Transform3D(craft.transform.basis.orthonormalized(), craft.transform * (props[i].position + Vector3(0, UP + 0.03, 0)))
	box.visible = loaded
	for i in 4: props[i].rotation.y += dt * (0.0 if state == ABOARD else 31.0 if i % 3 == 0 else -31.0)
	for k: Dictionary in parcels:
		if k.z > 0.0 or k.new:
			k.vz -= 9.8 * dt
			k.z += k.vz * dt
			if k.z <= 0.0:
				k.z = 0.0
				k.vz = -k.vz * 0.25 if k.vz < -1.5 else 0.0
				if k.vz == 0.0 and k.new: _landed(k)
		k.node.transform = Transform3D(Basis(Vector3.UP, k.yaw), g._w(k.p, g.place.z_at(k.p) + k.z - UP))
	# on the ground: its shade, where a parcel would fall, the yard
	var air := state != ABOARD
	shade.visible = air and g.painted.day.now.lamp < 0.5
	spot.visible = air and state != HOME and top_at(p) < 1.2
	if air:
		var t: Vector3 = g.painted.day.now.to_sun                                  # (the scene's: y up)
		var s: Vector2 = p - Vector2(t.x, -t.z) / maxf(t.y, 0.25) * (alt - g.place.z_at(p))
		_lay(shade, s, top_at(s))
		_lay(spot, p, 0.0)
	mark.visible = left() > 0
	if mark.visible: _lay(mark, yards[next].at, 0.0)
	mark.material_override.set_shader_parameter("scan", 1.0 if cam_on else 0.0)
	over.size = g.get_viewport().get_visible_rect().size
	over.queue_redraw()


func _lay(n: Node3D, q: Vector2, up: float) -> void:
	var s: Vector2 = g.place.slope_at(q)
	var u := Vector3(-s.x, 1.0, s.y).normalized()
	var x := Vector3(1.0, s.x, 0.0).normalized()
	n.transform = Transform3D(Basis(x, u, x.cross(u).normalized()), g._w(q, g.place.z_at(q) + up + 0.06))


func _hand(dt: float) -> Vector2:                            # flown: the way asked of it, m/s
	var k := func(a: Key, b := KEY_NONE) -> float: return float(Input.is_physical_key_pressed(a) or (b != KEY_NONE and Input.is_physical_key_pressed(b)))
	var gas: float = k.call(KEY_W) - k.call(KEY_S)
	var over_: float = k.call(KEY_D) - k.call(KEY_A)
	var up: float = k.call(KEY_SPACE, KEY_UP) - k.call(KEY_CTRL, KEY_DOWN)
	var turn: float = k.call(KEY_RIGHT) - k.call(KEY_LEFT)
	if Input.get_connected_joypads().size():
		var j := func(a: JoyAxis) -> float: return Input.get_joy_axis(0, a) if absf(Input.get_joy_axis(0, a)) > 0.15 else 0.0
		gas = clampf(gas - j.call(JOY_AXIS_LEFT_Y), -1, 1)
		over_ = clampf(over_ + j.call(JOY_AXIS_LEFT_X), -1, 1)
		turn = clampf(turn + j.call(JOY_AXIS_RIGHT_X), -1, 1)
		up = clampf(up - j.call(JOY_AXIS_RIGHT_Y), -1, 1)
	if Input.is_physical_key_pressed(KEY_X): throttle = 0.0
	throttle = clampf(throttle + gas * dt / THROTTLE_S, 0.0, 1.0)
	if turn != 0.0: look -= turn * AIM_KEYS * dt
	look = face + clampf(wrapf(look - face, -PI, PI), -LEAD, LEAD)
	if not round: turned = turned.lerp(Vector2.ZERO, 1.0 - exp(-LOOK_BACK * dt))
	turning += (clampf(wrapf(look - face, -PI, PI) * TURN_PER, -TURN, TURN) - turning) * minf(1.0, dt / TURN_TAU)
	face = wrapf(face + turning * dt, -PI, PI)
	ahead = maxf(0.0, ahead + clampf((throttle * throttle * AHEAD - ahead) / TAU_V, -DEC, ACC) * dt)
	aside += (over_ * ASIDE - aside) * minf(1.0, dt / TAU_V)
	if up != 0.0: level = alt + up * (RISE if up > 0.0 else SINK) * 0.6      # (let go, it stops there, in about 0.6 s)
	return Vector2.from_angle(face) * ahead + Vector2.from_angle(face - PI / 2) * aside


func _fly(dt: float) -> void:
	var home := _roof()
	var ground: float = g.place.z_at(p)
	var to := Vector2.ZERO
	if state == FLYING: to = _hand(dt)
	var high := _high(p)
	for s: float in [0.4, 0.8, 1.2, 1.8, 2.4]: high = maxf(high, _high(p + v * s))
	var want := maxf(high + OVER, ground + (LOW if state == FLYING else START))
	if state == FLYING:
		level = clampf(level, ground + LOW, ground + HIGH)
		want = maxf(want, level)
	elif state == LOWERING:
		to = ((aim - p) * 2.0).limit_length(4.0)
		want = ground + 0.75 if v.length() < 1.2 and p.distance_to(aim) < 0.5 else alt
	elif state == HOME:
		var d := home - p
		to = (d * 1.4).limit_length(FAST)
		look = lerp_angle(look, face, 1.0 - exp(-dt * 5.0))
		turned = turned.lerp(Vector2.ZERO, 1.0 - exp(-LOOK_BACK * dt))
		if d.length() < 1.2:
			want = g.place.z_at(home) + SEAT.z + (0.0 if d.length() < 0.10 else 0.9)
			to = (d * 3.0).limit_length(2.0)
			face = lerp_angle(face, g.yaw, 1.0 - exp(-dt * 5.0))
	# no faster than it can climb over what is ahead
	var asked := to.length()
	if asked > 0.1 and state != LOWERING and not (state == HOME and p.distance_to(home) < 1.2):
		var u := to / asked
		for d: float in [2.6, 5.0, 8.0, 12.0, 17.0, 23.0, 30.0]:
			var need := _high(p + u * d) + 1.5 - alt
			if need > 0.0: to = to.limit_length(maxf(d - 2.0, 0.0) / (need / 5.0) + 0.1)
	# the radio's reach
	var away: Vector2 = p - g.pos
	link = clampf(1.0 - away.length() / FAR, 0.0, 1.0)
	var out_ := away.normalized()
	var most := sqrt(2.0 * DEC * maxf(FAR * 0.96 - away.length(), 0.0))
	if to.dot(out_) > most: to -= out_ * (to.dot(out_) - most)
	var before := v
	if state == FLYING:                                      # (its own slowness is in what it is asked: _hand)
		v += ((to - v) * 12.0).limit_length(14.0) * dt
		if to.length() < asked - 0.5: ahead = minf(ahead, maxf(0.0, v.dot(Vector2.from_angle(face))) + 0.5)
	else:
		v += (to - v) * (2.6 if to.length() > v.length() else 4.6) * dt      # (it stops sooner than it starts)
	p += v * dt
	var e: float = 2.0
	p = Vector2(clampf(p.x, g.place.u0 + e, g.place.u0 + g.place.size - e), clampf(p.y, g.place.y0 + e, g.place.y0 + g.place.size - e))
	tilt = tilt.lerp(((v - before) / maxf(dt, 0.001) * 0.028 + v * 0.016).limit_length(0.45), 1.0 - exp(-dt * 9.0))
	var fall := -SINK if state == FLYING else -5.0
	climb = lerpf(climb, clampf((want - alt) * 2.2, fall, 9.0 if high + OVER > alt else RISE), 1.0 - exp(-dt * 5.0))
	alt = maxf(alt + climb * dt, g.place.z_at(p) + 0.35)
	h = alt - g.place.z_at(p)
	if state == LOWERING and h < 0.95 and v.length() < 0.5 and p.distance_to(aim) < 0.35: _let_go()
	elif state == HOME and p.distance_to(home) < 0.12 and absf(alt - g.place.z_at(home) - SEAT.z) < 0.12: state = ABOARD


## where the picture looks when it is out
func eye() -> Vector2:
	return Vector2(p.x, p.y * g.Place.SP + (g.place.z_at(p) + h * 0.4) * g.Place.CP) + v * Vector2(0.5, 0.5 * g.Place.SP)


# --- over the picture: the yard's number, or the way to it; the radio

func _draw_over() -> void:
	var f := over.get_theme_default_font()
	var sz := over.size
	var amber := Color(1.0, 0.72, 0.32)
	if left() > 0 and not (g.lidar and g.lidar.visible):
		var y: Dictionary = yards[next]
		var a: Vector2 = g.cam.unproject_position(g._w(y.at, g.place.z_at(y.at))) * sz / Vector2(g.get_viewport().get_visible_rect().size)
		var in_ := Rect2(Vector2.ZERO, sz).grow(-15.0)
		var t := "No. " + str(y.no)
		if in_.has_point(a):
			var up := Vector2(-22, -1.45 * sz.x / g.width * 2.6 * 0.5736 - 6.0)
			over.draw_string_outline(f, a + up, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7, Color(0, 0, 0, 0.6))
			over.draw_string(f, a + up, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, amber)
		else:
			var c := sz / 2
			var d := (a - c).normalized()
			var q := c + d * minf((c.x - 60.0) / maxf(absf(d.x), 0.001), (c.y - 60.0) / maxf(absf(d.y), 0.001))
			var n := d.orthogonal()
			over.draw_colored_polygon(PackedVector2Array([q + d * 16, q - d * 8 + n * 11, q - d * 8 - n * 11]), amber)
			var from: Vector2 = p if out() else g.pos
			var tq := q - d * 40.0 + Vector2(-34, 6)
			t += "   %d m" % roundi(from.distance_to(y.at))
			over.draw_string_outline(f, tq, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, Color(0, 0, 0, 0.6))
			over.draw_string(f, tq, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, amber)
	if state == FLYING: _draw_aim()
	if out():
		var o := Vector2(sz.x - 470.0, sz.y - 64.0)
		over.draw_rect(Rect2(o, Vector2(446, 40)), Color(0.07, 0.075, 0.08, 0.85))
		over.draw_string(f, o + Vector2(14, 26), "DRONE   power %d%%   %d km/h   %d m up   %s" % [roundi(throttle * 100), roundi(v.length() * 3.6), roundi(h), "parcel" if loaded else "empty"], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.92, 0.90, 0.84))
		for i in 5:
			over.draw_rect(Rect2(o + Vector2(388 + i * 9, 28 - i * 4), Vector2(6, 4 + i * 4)), amber if link * 5.0 > i else Color(1, 1, 1, 0.15))


## where the mouse points: from above a line from its nose; through its camera a ring in the middle, and its nose's mark
func _draw_aim() -> void:
	var c := Color(1.0, 0.95, 0.82, 0.85)
	if not _own_eye():
		var way := func(a: float, m: float) -> Vector2: return g.cam.unproject_position(g._w(p + Vector2.from_angle(a) * m, alt))
		for i in 6: over.draw_line(way.call(look, 1.8 + i * 1.2), way.call(look, 2.4 + i * 1.2), Color(c, 0.75 - i * 0.07), 2.0, true)
		over.draw_arc(way.call(look, 10.0), 9.0, 0, TAU, 24, c, 2.0, true)
		return
	var cam: Camera3D = g.lidar.cam
	var k := over.size / Vector2(g.lidar.view.size)
	for m: Array in [[Vector2(look, nod), 14.0], [Vector2(face, 0.0), 4.0]]:
		var b := Basis(Vector3.UP, m[0].x) * Basis(Vector3(0, 0, 1), m[0].y)
		var to := cam.global_position + b.x * 100.0
		if not cam.is_position_behind(to): over.draw_arc(cam.unproject_position(to) * k, m[1], 0, TAU, 28, c, 2.0, true)


func hint() -> String:
	match state:
		ABOARD: return "" if left() == 0 else "F: send the drone to No. %s" % yards[next].no
		FLYING:
			if loaded: return "The mouse: where it goes   ·   W S: power   ·   left button: let the parcel down   ·   F: back"
			return "Left button: take the parcel up   ·   F: back to the car" if _under() >= 0 else "F: back to the car"
		HOME: return "Coming back   ·   F: take it over"
	return ""
