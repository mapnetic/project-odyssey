extends RefCounted
## The walking machine's feet (Adrian, 30 Dec 2026: "shall we make tips that change with the ground?", then of the first ones, four steel petals: "I don't
## like those soles... I would like some more inspired by real nature"). Four to choose from (U, or --feet spike|insect|hoof|bird): each a few toes, each toe a chain
## of pieces that bend. They change with the ground by themselves: spread flat on the meadow, bent to grip on a slope and among trees, gathered on a road,
## hanging closed in the air. A foot points outward from the machine and stays as it was set down. Metres here, not spider_mesh.gd's thirds.

const Mesh_ := preload("res://scripts/spider_mesh.gd")
enum {PAD, CLAW, SOLE}
const STEEP := 0.30                      # from this slope on, claws
const WOOD := 5.0                        # m: a tree so near, claws

## toes: [turned from the foot's front, to the side (m), size]; long: its pieces' lengths; under: the last one's sole below its hinge
## (the spike's first number: how much of its point is out of the ground)
## then how it stands on the meadow, gripping, on a road, in the air: [how far spread, each piece's way down (radians)]
const FORMS := {
	"spike": {                           # a sharp point that goes into the ground, and four fins that open on it and stop it (Adrian: "I liked it when it had
										 # the sharp tip... if it sinks, some horizontal ones come out of it that stop the sinking, and that's it")
		"toes": [[0.785, 0.14, 1.0], [2.356, 0.14, 1.0], [-2.356, 0.14, 1.0], [-0.785, 0.14, 1.0]], "long": [0.0], "under": 0.0, "hinge": 1.42,
		"high": [1.47, 1.45, 1.85, 1.45], "poses": [[0.0, 0.0], [0.0, 0.0], [0.5, 0.46], [1.0, -1.44]]},
	"hoof": {                            # the chamois': two hooves that part, a hard rim, two dewclaws behind
		"toes": [[0.20, 0.42, 1.0], [-0.20, -0.42, 1.0]], "long": [0.85, 1.30], "under": 0.62,
		"poses": [[1.0, 0.95, 0.0], [2.3, 0.75, 0.50], [0.35, 1.05, 0.0], [0.1, 1.20, 1.05]]},
	"bird": {                            # a heron's: three long toes before, one behind, knuckles, claws
		"toes": [[0.0, 0.0, 1.0], [0.72, 0.12, 0.92], [-0.72, -0.12, 0.92], [PI, 0.0, 0.72]], "long": [1.05, 0.95, 1.15], "under": 0.13,
		"poses": [[1.0, 0.42, 0.14, 0.02], [1.15, 0.10, 0.75, 1.10], [0.75, 0.50, 0.10, -0.06], [0.30, 1.10, 1.40, 1.75]]},
	"insect": {                          # a beetle's: a foot of small joints, two hooks at its end, a pad between them
		"toes": [[0.0, 0.0, 1.0]], "long": [0.85, 0.75, 0.70, 1.15], "under": 0.30,
		"poses": [[1.0, 1.05, 0.62, 0.28, 0.0], [1.0, 0.95, 0.80, 0.65, 0.42], [1.0, 1.05, 0.62, 0.28, -0.05], [1.0, 1.30, 1.40, 1.55, 1.75]]}}

var s: RefCounted                        # spider.gd
var form: Dictionary
var called := "spike"
var all_m := {}                          # of each form: one MultiMesh for each piece of a toe
var piece_m: Array = []                  # the chosen one's
var ends := {}                           # a foot's last pieces, as last drawn (for the trial)
var high: Array[float] = []              # the ankle over the ground, in each pose


func _init(spider: RefCounted) -> void:
	s = spider
	for name: String in FORMS:
		all_m[name] = []
		for mesh: ArrayMesh in Mesh_.new().call(name):
			var m := MultiMesh.new()
			m.mesh = mesh
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.instance_count = 8 * FORMS[name].toes.size()
			all_m[name].append(m)
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1: if a[i] == "--feet" and FORMS.has(a[i + 1]): called = a[i + 1]
	wear(called)


func every() -> Array:
	var got := []
	for name: String in all_m: got += all_m[name]
	return got


## the next ones (U)
func change() -> void:
	var names := FORMS.keys()
	wear(names[(names.find(called) + 1) % names.size()])


func wear(name: String) -> void:
	called = name
	form = FORMS[name]
	piece_m = all_m[name]
	for m: MultiMesh in every(): m.visible_instance_count = -1 if piece_m.has(m) else 0
	high.clear()
	if form.has("high"):
		high.assign(form.high)
		return
	for p: Array in form.poses:
		var h: float = form.under * cos(p[-1])
		for k in form.long.size(): h += form.long[k] * sin(p[k + 1])
		high.append(h)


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
	var aim: float = (l.rest as Vector2).angle() + s.g.yaw
	l.was = k if stands else l.grip
	l.aim_was = aim if stands else l.aim
	l.grip = k
	l.aim = aim
	l.slope = s.place.slope_at(p)


func _mix(a: int, b: int, k: float) -> Array:
	var got := [lerpf(high[a], high[b], k)]
	for i in form.poses[a].size(): got.append(lerpf(form.poses[a][i], form.poses[b][i], k))
	return got


## a foot as it is now: [the ankle over the ground, how far spread, its pieces' ways down], how far it is on the ground, where it points
func now(l: Dictionary) -> Array:
	if l.t < 0.0: return [_mix(l.grip, l.grip, 0.0), 1.0, l.aim]
	var k := clampf((l.t - l.late) / l.long, 0.0, 1.0)
	var off := 1.0 - smoothstep(0.0, 0.25, k)
	var on := smoothstep(0.62, 0.95, k)
	return [_mix(3, l.was, off) if off > 0.0 else _mix(3, l.grip, on), maxf(off, on), lerp_angle(l.aim_was, l.aim, smoothstep(0.1, 0.7, k))]


## leg i's: its ankle, the way up its leg, its foot as now() says, how far the leg is folded
func draw(i: int, at: Vector3, leg: Vector3, foot: Array, fold: float) -> void:
	var l: Dictionary = s.legs[i]
	var up := leg.slerp(Vector3(-l.slope.x, 1.0, l.slope.y).normalized(), foot[1] * (1.0 - fold)).normalized()
	var fwd := Vector3(cos(foot[2]), 0, -sin(foot[2]))
	fwd = (fwd - up * fwd.dot(up))
	if fwd.length() < 0.05: fwd = up.cross(Vector3(0, 0, 1))
	fwd = fwd.normalized()
	var side := up.cross(fwd)
	var many: int = form.toes.size()
	if form.has("hinge"):                                    # (the point goes on where the leg does; its fins lie on the ground)
		var over := leg.cross(fwd).normalized()
		piece_m[0].set_instance_transform(i, Transform3D(Basis(-leg, over.cross(-leg), over).orthonormalized(), at))
		var out_: float = lerpf(maxf(foot[0][1], 0.02), 1.0, fold)
		piece_m[1].set_instance_transform(i, Transform3D(Basis(-leg, over.cross(-leg), over).orthonormalized().scaled_local(Vector3(out_, 1, 1)), at - leg * 1.5))
		var hub: Vector3 = at - leg * form.hinge
		var way: float = lerpf(foot[0][2], -1.42, fold)
		for n in many:
			var o := fwd.rotated(up, form.toes[n][0])
			var x := o * cos(way) - up * sin(way)
			var there := Transform3D(Basis(x, up * cos(way) + o * sin(way), x.cross(up * cos(way) + o * sin(way))), hub + o * form.toes[n][1])
			piece_m[2].set_instance_transform(i * many + n, there)
			ends[n] = there
		return
	for n in many:
		var toe: Array = form.toes[n]
		var size: float = toe[2]
		var turn: float = toe[0]
		if absf(turn) < 3.0: turn *= foot[0][1]
		var out := fwd.rotated(up, turn)
		var p: Vector3 = at + side * toe[1]
		for k in piece_m.size():
			var down: float = foot[0][k + 2]
			if size < 0.99: down = asin(clampf(sin(down) / size, -1.0, 1.0)) if down < 1.2 else down      # (a shorter toe reaches the ground too)
			down = lerpf(down, -1.54, fold)                  # (folded: back along the leg)
			var x := out * cos(down) - up * sin(down)
			var y := up * cos(down) + out * sin(down)
			var there := Transform3D(Basis(x * size, y * size, x.cross(y) * size), p)
			piece_m[k].set_instance_transform(i * many + n, there)
			ends[n] = there
			p += x * form.long[k] * size
