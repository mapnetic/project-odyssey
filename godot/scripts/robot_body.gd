extends RefCounted
## BOT-1 as it is seen (step 2: Adrian, 18 Dec 2026, "steps 1 and 2... a weapon in its hand... first person"): its
## body in the cockpit's world, its legs as robot.gd places them (each foot on the ground, the knee where its bones
## meet), so looking down it sees its legs stepping; its shots, a tracer from its muzzle to what they meet and a mark
## where they struck (a flash, then a dark scar fading over 6 s); and its weapon in its hands, drawn apart over the
## view (its own little world and camera, near: as first-person games draw it, never cut by the land's near plane,
## seen in the fog and in the LiDAR alike), swaying as it steps, kicked back as it fires, its muzzle flashing.

const LAYER := 1 << 11                  # its world's layer: the camera's picture and the LiDAR's both draw it
const SEEN := 2                         # (the cockpit's: the sun lights it)
const SHOTS := 24                       # tracers and marks kept at most
const TRACER_S := 0.05                  # s: a tracer seen so long
const FLASH_S := 0.08                   # s: a strike's flash
const SCAR_S := 6.0                     # s: its scar fading
const GUN_AT := Vector3(0.17, -0.19, -0.62)   # m: the weapon held, from the eye (right, down, ahead)

var cockpit: Node
var sub: SubViewport                    # the cockpit's world
var hands: SubViewport                  # the weapon's own
var hands_cam: Camera3D
var hands_view: TextureRect
var gun: Node3D
var flash: MeshInstance3D
var flash_light: OmniLight3D
var body: Node3D
var _parts := {}                        # name -> MeshInstance3D (its body's)
var _tracers: Array[MeshInstance3D] = []
var _flashes: Array[MeshInstance3D] = []
var _scars: Array[MeshInstance3D] = []
var _plates: Array[Node3D] = []        # its range's targets: [post and plate], each hinged at the plate's foot
var _score: Label
var _kick := 0.0                        # the weapon's way back, kicked (eased away)
var _last_fired := 0

var _metal: StandardMaterial3D
var _dark: StandardMaterial3D
var _paint: StandardMaterial3D
var _glow: StandardMaterial3D
var _scar: StandardMaterial3D
var _chip: StandardMaterial3D


func _init(a_cockpit: Node, a_sub: SubViewport, under: Control) -> void:
	cockpit = a_cockpit
	sub = a_sub
	_metal = _mat(Color(0.20, 0.21, 0.22), 0.7, 0.45)
	_dark = _mat(Color(0.08, 0.085, 0.09), 0.5, 0.6)
	_paint = _mat(Color(0.32, 0.34, 0.30), 0.2, 0.7)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.albedo_color = Color(1.0, 0.85, 0.45)
	_glow.disable_fog = true
	_scar = StandardMaterial3D.new()
	_scar.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_scar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scar.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
	_scar.disable_fog = true
	_chip = _scar.duplicate()
	_chip.albedo_color = Color(0.85, 0.78, 0.6, 0.9)
	_build_body()
	_build_shots()
	_build_hands(under)
	_score = Label.new()
	_score.add_theme_font_size_override("font_size", 15)
	_score.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8, 0.9))
	_score.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_score.add_theme_constant_override("outline_size", 4)
	_score.position = Vector2(24.0, 70.0)
	hands_view.add_child(_score)


## Its range's targets, as many as robot.gd sets out: a post, and a plate on a hinge at its foot (orange, a white
## ring on it), knocked flat backwards when hit.
func _plates_for(n: int) -> void:
	while _plates.size() < n:
		var root := Node3D.new()
		sub.add_child(root)
		var l := SEEN | LAYER
		var post := _mesh(root, _rod(0.03), _dark, l)
		_place_rod(post, Vector3.ZERO, Vector3(0.0, 0.74, 0.0))
		var hinge := Node3D.new()
		hinge.name = "hinge"
		hinge.position = Vector3(0.0, 0.75, 0.0)
		root.add_child(hinge)
		var face := StandardMaterial3D.new()
		face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		face.albedo_color = Color(0.95, 0.42, 0.08)
		face.disable_fog = true
		var pl := _mesh(hinge, _box(Vector3(0.5, 0.7, 0.03)), face, l)
		pl.name = "plate"
		pl.position = Vector3(0.0, 0.35, 0.0)
		var ring_m := StandardMaterial3D.new()
		ring_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_m.albedo_color = Color(0.95, 0.95, 0.9)
		ring_m.disable_fog = true
		var ring := CylinderMesh.new()
		ring.top_radius = 0.12
		ring.bottom_radius = 0.12
		ring.height = 0.01
		ring.radial_segments = 16
		var r := _mesh(hinge, ring, ring_m, l)
		r.position = Vector3(0.0, 0.35, -0.02)
		r.rotation = Vector3(PI / 2.0, 0.0, 0.0)
		_plates.append(root)
	for i in _plates.size():
		_plates[i].visible = i < n


func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	m.disable_fog = true
	return m


func _mesh(parent: Node, mesh: Mesh, mat: Material, layer: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.layers = layer
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _rod(radius: float) -> CylinderMesh:   # a unit long rod (scaled along its length)
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = 1.0
	c.radial_segments = 10
	c.rings = 1
	return c


func _build_body() -> void:
	body = Node3D.new()
	sub.add_child(body)
	var l := SEEN | LAYER
	_parts.torso = _mesh(body, _box(Vector3(0.38, 0.5, 0.24)), _paint, l)
	_parts.pelvis = _mesh(body, _box(Vector3(0.34, 0.16, 0.2)), _metal, l)
	for i in 2:
		_parts["thigh%d" % i] = _mesh(body, _rod(0.07), _paint, l)
		_parts["shin%d" % i] = _mesh(body, _rod(0.055), _metal, l)
		_parts["knee%d" % i] = _mesh(body, _sphere(0.075), _dark, l)
		_parts["foot%d" % i] = _mesh(body, _box(Vector3(0.13, 0.07, 0.27)), _dark, l)
	body.visible = false


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = 2.0 * r
	s.radial_segments = 12
	s.rings = 6
	return s


func _build_shots() -> void:
	for i in SHOTS:
		var t := _mesh(sub, _rod(0.012), _glow, LAYER | 1)
		t.visible = false
		_tracers.append(t)
		var f := _mesh(sub, _sphere(0.05), _glow, LAYER | 1)
		f.visible = false
		_flashes.append(f)
		var s := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.06
		disc.bottom_radius = 0.06
		disc.height = 0.01
		disc.radial_segments = 10
		s.mesh = disc
		s.material_override = _scar.duplicate()
		s.layers = LAYER | 1
		s.visible = false
		sub.add_child(s)
		_scars.append(s)


## The weapon's own world, drawn over the cockpit's view (under its HUD): a camera at the eye, the weapon before it.
func _build_hands(under: Control) -> void:
	hands = SubViewport.new()
	hands.own_world_3d = true
	hands.transparent_bg = true
	hands.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cockpit.add_child(hands)
	hands_cam = Camera3D.new()
	hands_cam.near = 0.02
	hands_cam.far = 5.0
	hands.add_child(hands_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_energy = 1.1
	hands.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	hands.add_child(we)
	gun = Node3D.new()
	hands_cam.add_child(gun)
	_mesh(gun, _box(Vector3(0.05, 0.08, 0.32)), _metal, 1)                      # its body
	var barrel := _mesh(gun, _rod(0.012), _dark, 1)                              # the barrel, ahead
	barrel.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3(1.0, 0.3, 1.0)), Vector3(0.0, 0.016, -0.3))
	_mesh(gun, _box(Vector3(0.058, 0.062, 0.18)), _dark, 1).position = Vector3(0.0, 0.004, -0.2)   # the handguard
	var mag := _mesh(gun, _box(Vector3(0.034, 0.15, 0.06)), _dark, 1)            # the magazine
	mag.transform = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.0, -0.1, -0.04))
	_mesh(gun, _box(Vector3(0.04, 0.07, 0.2)), _paint, 1).position = Vector3(0.0, -0.012, 0.22)   # the stock
	_mesh(gun, _box(Vector3(0.022, 0.03, 0.07)), _dark, 1).position = Vector3(0.0, 0.056, 0.02)   # the sight
	_mesh(gun, _box(Vector3(0.03, 0.09, 0.04)), _dark, 1).transform = Transform3D(Basis(Vector3.RIGHT, -0.3),
			Vector3(0.0, -0.075, 0.08))                                          # the grip
	var arm := _mesh(gun, _rod(0.035), _paint, 1)                                # its right forearm, to the grip
	_place_rod(arm, Vector3(0.0, -0.09, 0.09), Vector3(0.09, -0.22, 0.36))
	_mesh(gun, _box(Vector3(0.06, 0.07, 0.08)), _metal, 1).position = Vector3(0.0, -0.085, 0.09)  # its hand
	var arm2 := _mesh(gun, _rod(0.035), _paint, 1)                               # its left, under the handguard
	_place_rod(arm2, Vector3(-0.01, -0.04, -0.2), Vector3(-0.2, -0.2, 0.02))
	_mesh(gun, _box(Vector3(0.07, 0.06, 0.08)), _metal, 1).position = Vector3(-0.01, -0.04, -0.2)
	flash = _mesh(gun, _sphere(0.035), _glow, 1)
	flash.position = Vector3(0.0, 0.016, -0.47)
	flash.visible = false
	flash_light = OmniLight3D.new()
	flash_light.light_color = Color(1.0, 0.8, 0.5)
	flash_light.omni_range = 1.5
	flash_light.light_energy = 0.0
	flash_light.position = flash.position
	gun.add_child(flash_light)
	gun.position = GUN_AT
	hands_view = TextureRect.new()
	hands_view.texture = hands.get_texture()
	hands_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hands_view.stretch_mode = TextureRect.STRETCH_SCALE
	hands_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hands_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	hands_view.offset_top = under.offset_top
	hands_view.visible = false
	cockpit.add_child(hands_view)
	cockpit.move_child(hands_view, under.get_index() + 1)


func _place_rod(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:   # a unit rod from a to b (its parent's frame)
	var along := b - a
	var len := along.length()
	if len < 1e-4:
		m.visible = false
		return
	var y := along / len
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	m.transform = Transform3D(Basis(x, y * len, z), (a + b) * 0.5)
	m.visible = true


## Each frame: r the robot (null: none out), flown: walked now (its weapon drawn over the view), dt.
func update(r: Object, flown: bool, dt: float) -> void:
	var g := func(v: Vector3) -> Vector3: return Vector3(v.x, v.z, -v.y)
	body.visible = r != null
	var cam: Camera3D = cockpit.camera
	hands_view.visible = flown and cockpit.visible
	hands.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hands_view.visible else SubViewport.UPDATE_DISABLED
	if r == null:
		for t in _tracers + _flashes + _scars:
			t.visible = false
		for p in _plates:
			p.visible = false
		return
	# its range
	var targets: Array = r.targets
	_plates_for(targets.size())
	for i in targets.size():
		var tg: Dictionary = targets[i]
		var root := _plates[i]
		root.transform = Transform3D(Basis(Vector3.UP, -float(tg.face)), g.call(tg.at))
		var hinge := root.get_node("hinge") as Node3D
		hinge.rotation = Vector3(deg_to_rad(85.0) * ease(float(tg.fall), 0.6), 0.0, 0.0)
		var m := (hinge.get_node("plate") as MeshInstance3D).material_override as StandardMaterial3D
		m.albedo_color = Color(1.0, 0.95, 0.8) if tg.t >= 0.0 and tg.t < 0.08 else Color(0.95, 0.42, 0.08)
	_score.text = "RANGE  ·  %d of %d down  ·  %d hit%s" % [targets.filter(func(t: Dictionary) -> bool:
			return t.fall > 0.5).size(), targets.size(), r.hits, "" if r.hits == 1 else "s"]
	var hdg: float = r.hdg
	var turn := Basis(Vector3.UP, -hdg)              # (Godot's: its face to the north turned to its heading)
	var hips: Vector3 = g.call(r.hips())
	_parts.pelvis.transform = Transform3D(turn, hips)
	var back := turn * Vector3(0.0, 0.0, 0.14)       # (its body a little behind its eye: looking down, its legs)
	_parts.torso.transform = Transform3D(turn, hips + Vector3(0.0, 0.33, 0.0) + back)
	_parts.torso.visible = not flown         # (its own eye: its legs seen, not its chest and hips, the view's bottom under it)
	_parts.pelvis.visible = not flown
	for i in 2:
		var hp: Vector3 = g.call(r.hip(i))
		var kn: Vector3 = g.call(r.knee(i))
		var ft: Vector3 = g.call(r.feet[i])
		_place_rod(_parts["thigh%d" % i], hp, kn)
		_place_rod(_parts["shin%d" % i], kn, ft + Vector3(0.0, 0.05, 0.0))
		_parts["knee%d" % i].position = kn
		_parts["foot%d" % i].transform = Transform3D(turn, ft + Vector3(0.0, 0.035, 0.0) + turn * Vector3(0.0, 0.0, -0.05))
	# its shots
	var shots: Array = r.shots
	var n := shots.size()
	for i in SHOTS:
		var k := n - 1 - i
		var tr := _tracers[i]
		var fl := _flashes[i]
		var sc := _scars[i]
		if k < 0:
			tr.visible = false; fl.visible = false; sc.visible = false
			continue
		var sh: Dictionary = shots[k]
		var a: Vector3 = g.call(sh.from)
		var b: Vector3 = g.call(sh.to)
		var t: float = sh.t
		if t < TRACER_S:                 # (a tracer: its stretch along the way, moving out)
			var s0 := clampf(t / TRACER_S, 0.0, 1.0)
			_place_rod(tr, a.lerp(b, maxf(s0 - 0.3, 0.0)), a.lerp(b, minf(s0 + 0.35, 1.0)))
		else:
			tr.visible = false
		var struck: String = sh.hit
		fl.visible = struck != "" and t < FLASH_S
		if fl.visible:
			fl.position = b
			fl.scale = Vector3.ONE * (1.0 - t / FLASH_S + 0.3)
		sc.visible = (struck == "ground" or struck == "tree") and t < SCAR_S   # (a plate: no scar, it falls)
		if sc.visible:
			var m := sc.material_override as StandardMaterial3D
			m.albedo_color = (_scar if struck == "ground" else _chip).albedo_color
			m.albedo_color.a *= 1.0 - t / SCAR_S
			sc.position = b + Vector3(0.0, 0.01, 0.0)
	if not flown:
		return
	# its weapon, over the view
	if hands.size != sub.size:
		hands.size = sub.size
	hands_cam.fov = cam.fov
	var fired: int = r.fired
	if fired != _last_fired:
		_kick = 1.0
		_last_fired = fired
	_kick = maxf(0.0, _kick - dt / 0.09)
	var ph: float = r.phase
	var bob: float = r.bob
	var sway := Vector3(sin(ph) * 0.008, -bob * 0.4 + absf(sin(ph)) * 0.004, 0.0)
	gun.position = GUN_AT + sway + Vector3(0.0, 0.004 * _kick, 0.035 * _kick)
	gun.rotation = Vector3(0.05 * _kick, 0.0, 0.0)
	var lit := _kick > 0.55
	flash.visible = lit
	flash.scale = Vector3.ONE * (0.8 + randf() * 0.8)
	flash_light.light_energy = 2.0 if lit else 0.0
