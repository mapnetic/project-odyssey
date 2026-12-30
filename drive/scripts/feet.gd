extends RefCounted
## The walking machine's feet (Adrian, 30 Dec 2026: "shall we make tips that change with the ground?"): four toes round each ankle, that open by themselves
## as a foot comes down: a broad pad on the meadow, claws on a slope and among trees, on a road the toes up and a round sole under them. In the air they
## hang closed, a point. Metres here, not spider_mesh.gd's thirds.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
enum {PAD, CLAW, SOLE}
const TOE := 2.1                         # a toe's length
# how far the toes hang down (radians), the ankle over the ground (m), is the sole there
const GRIP := [Vector3(0.17, 0.48, 0.0), Vector3(0.84, 1.36, 0.0), Vector3(-0.75, 0.50, 1.0)]
const AIR := Vector3(1.30, 2.0, 0.0)
const STEEP := 0.30                      # from this slope on, claws
const WOOD := 5.0                        # m: a tree so near, claws

var s: RefCounted                        # spider.gd
var toe_m := MultiMesh.new()
var sole_m := MultiMesh.new()


func _init(spider: RefCounted) -> void:
	s = spider
	var cm := Mesh_.new()
	toe_m.mesh = cm.toe()
	cm = Mesh_.new()
	sole_m.mesh = cm.sole()
	for m: MultiMesh in [toe_m, sole_m]: m.transform_format = MultiMesh.TRANSFORM_3D
	toe_m.instance_count = 32
	sole_m.instance_count = 8


## what a foot needs at p
func kind(p: Vector2) -> int:
	if s.place.surface_at(p) != 0: return SOLE
	if s.place.slope_at(p).length() > STEEP: return CLAW
	for i: int in s.round_[1]:
		if Vector2(s.trees[i * 3], s.trees[i * 3 + 1]).distance_squared_to(p) < WOOD * WOOD: return CLAW
	return PAD


## a leg sets out for p, or stands there from the start
func to(l: Dictionary, p: Vector2, stands := false) -> void:
	var k := kind(p)
	l.was = k if stands else l.grip
	l.grip = k
	l.slope = s.place.slope_at(p)


## a foot as it is now: GRIP's three, and how far it is on the ground
func now(l: Dictionary) -> Array:
	if l.t < 0.0: return [GRIP[l.grip], 1.0]
	var k := clampf((l.t - l.late) / l.long, 0.0, 1.0)
	var off := 1.0 - smoothstep(0.0, 0.25, k)
	var on := smoothstep(0.62, 0.95, k)
	return [AIR.lerp(GRIP[l.was], off) if off > 0.0 else AIR.lerp(GRIP[l.grip], on), maxf(off, on)]


## leg i's: its ankle, the way up its leg, its foot as now() says, how far the leg is folded
func draw(i: int, at: Vector3, leg: Vector3, foot: Array, fold: float) -> void:
	var l: Dictionary = s.legs[i]
	var up := leg.slerp(Vector3(-l.slope.x, 1.0, l.slope.y).normalized(), foot[1] * (1.0 - fold)).normalized()
	var hang: float = lerpf(foot[0].x, -1.35, fold)                      # (folded: back along the leg)
	var fwd := Vector3(cos(s.g.yaw), 0, -sin(s.g.yaw))
	fwd = (fwd - up * fwd.dot(up))
	if fwd.length() < 0.05: fwd = up.cross(Vector3(0, 0, 1))
	fwd = fwd.normalized()
	for n in 4:
		var out := fwd.rotated(up, PI / 4.0 + PI / 2.0 * n)
		var x := out * cos(hang) - up * sin(hang)
		var y := up * cos(hang) + out * sin(hang)
		toe_m.set_instance_transform(i * 4 + n, Transform3D(Basis(x, y, x.cross(y)), at + out * 0.22))
	var on: float = maxf(foot[0].z * (1.0 - fold), 0.01)
	sole_m.set_instance_transform(i, Transform3D(Basis(fwd, up, fwd.cross(up)) * on, at))
