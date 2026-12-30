extends RefCounted
## What clears an old road (Adrian, 30 Dec 2026: "the machine can have the tools it needs to clear the road"): a blade across the machine's nose, a toothed
## drum turning before it. Carried high; on wheels, over a road that lies under the grass, it comes down by itself, and bare earth is left behind it.
## Metres here, in the hull's axes: x forward, y up, z right.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
const AT := 12.2                         # the blade, before the hull's middle
const HELD := -1.55                      # carried: its foot over the hull's middle
const PIVOT := Vector3(8.3, -1.5, 2.5)   # its arms', on the hull (the other one's across)
const FAST := 8.0                        # m/s, at work
const TAKES := 0.9                       # s, down or up

var s: RefCounted                        # spider.gd
var g: Node
var on := false                          # there is something to clear
var k := 0.0                             # how far down
var turned := 0.0
var since := 0.0
var part_m := MultiMesh.new()            # the blade
var drum_m := MultiMesh.new()
var arm_m := MultiMesh.new()
var cleared := 0                         # (for the trial)


func _init(spider: RefCounted) -> void:
	s = spider
	g = s.g
	part_m.mesh = Mesh_.new().blade()
	drum_m.mesh = Mesh_.new().drum()
	arm_m.mesh = Mesh_.new().arm()
	for m: MultiMesh in [part_m, drum_m, arm_m]:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.instance_count = 2 if m == arm_m else 1


## every step; is the machine on its wheels?
func live(dt: float, wheels: bool) -> void:
	since += dt
	if since > 0.1:
		since = 0.0
		on = false
		if wheels and s.place.lost and s.speed > -0.5:
			var fwd := Vector2.from_angle(g.yaw)
			for far: float in [AT + 5.0, AT + 1.0]:          # (the road ahead, or the one under it)
				for o: float in [0.0, 2.2, -2.2, 4.0, -4.0]:
					var p: Vector2 = g.pos + fwd * far + fwd.orthogonal() * o
					if s.place.road_at(p) == 0: continue
					if s.place.state_at(p) == 1: on = true
					if far < AT + 2.0 and k > 0.8 and s.speed > 0.3 and s.place.state_at(p) == 1:
						s.place.mark(p, 5.2, 1)
						cleared += 1
						g.dust.position = g._w(p, s.place.z_at(p) + 0.5)
	k = move_toward(k, 1.0 if on else 0.0, dt / TAKES)
	turned += dt * 14.0 * k


func draw(b: Basis, at: Vector3) -> void:
	var e := smoothstep(0.0, 1.0, k)
	var held := at + b * Vector3(AT, HELD, 0)
	var foot := held
	if e > 0.0:
		var p := Vector2(held.x + g.org.x, -held.z + g.org.y)
		foot.y = lerpf(held.y, minf(held.y, g._w(p, s.place.z_at(p)).y + 0.05), e)
	part_m.set_instance_transform(0, Transform3D(b, foot))
	drum_m.set_instance_transform(0, Transform3D(b * Basis(Vector3(0, 0, 1), -turned), foot + b * Vector3(0.95, 0.72, 0)))
	for i in 2:
		var y := 1.0 if i else -1.0
		var from := at + b * (PIVOT * Vector3(1, 1, y))
		var w := foot + b * Vector3(-0.35, 0.8, PIVOT.z * y) - from
		var ax := w.normalized()
		var sd := (b * Vector3(1, 0, 0)).cross(ax)
		sd = (sd if sd.length() > 0.05 else b * Vector3(0, 0, 1)).normalized()
		arm_m.set_instance_transform(i, Transform3D(Basis(w, sd * 3.0, ax.cross(sd) * 3.0), from))
