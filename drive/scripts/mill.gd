extends RefCounted
## What clears an old road: a drum under the machine's belly, between its wheels, as a road planer's; it is not seen and not drawn (Adrian, 30 Dec 2026:
## "the clearing tools should be under the machine, hidden"). On wheels, over a road that lies under the grass, it works by itself: bushes and grass go
## under the machine, bare earth comes out behind it, dust and chips fly from beside the wheels.

const FAST := 8.0                        # m/s, at work
const FEEL := 9.0                        # m ahead of the middle: is there more to clear?

var s: RefCounted                        # spider.gd
var g: Node
var on := false                          # it works
var since := 0.0
var cleared := 0                         # (for the trial)
var dust := CPUParticles3D.new()
var chips := CPUParticles3D.new()


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	for p: CPUParticles3D in [dust, chips]:
		var few: bool = p == chips
		p.mesh = g.dust.mesh
		p.material_override = g.dust.material_override
		p.amount = 160 if few else 90
		p.lifetime = 0.9 if few else 2.2
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(5.5, 0.2, 5.0)      # (along the machine, up, across)
		p.direction = Vector3(-0.8, 1.0, 0)
		p.spread = 50.0
		p.initial_velocity_min = 4.0 if few else 1.0
		p.initial_velocity_max = 8.5 if few else 2.6
		p.gravity = Vector3(0, -9.0, 0) if few else Vector3(-0.5, 0.2, 0)
		p.scale_amount_min = 0.35 if few else 3.0
		p.scale_amount_max = 0.75 if few else 5.5
		if not few: p.scale_amount_curve = g.dust.scale_amount_curve
		var gr := Gradient.new()
		gr.set_color(0, Color(0.17, 0.15, 0.06, 1.0) if few else Color(0.50, 0.41, 0.29, 0.60))
		gr.set_color(1, Color(0.24, 0.19, 0.10, 0.9) if few else Color(0.55, 0.47, 0.36, 0.0))
		p.color_ramp = gr
		p.emitting = false
		g.add_child(p)


## every step; is the machine on its wheels?
func live(dt: float, wheels: bool) -> void:
	since += dt
	if since < 0.1: return
	since = 0.0
	on = false
	if wheels and s.place.lost:
		var fwd := Vector2.from_angle(g.yaw)
		for far: float in [0.0, FEEL if s.speed > -0.5 else -FEEL]:
			for o: float in [0.0, 2.2, -2.2, 4.0, -4.0]:
				var p: Vector2 = g.pos + fwd * far + fwd.orthogonal() * o
				if s.place.state_at(p) != 1: continue
				on = true
				if far == 0.0 and absf(s.speed) > 0.3:
					s.place.mark(p, 5.2, 1)
					cleared += 1
	var works: bool = on and absf(s.speed) > 0.5
	for p: CPUParticles3D in [dust, chips]:
		p.emitting = works
		if works:
			p.position = g._w(g.pos, s.place.z_at(g.pos) + 0.5)
			p.rotation.y = g.yaw
