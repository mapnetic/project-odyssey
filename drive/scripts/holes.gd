extends RefCounted
## The ground under the walking machine's pointed feet (Adrian: "the tips should go a little into the soft ground; on rock they should not"): how soft it is
## (tools/firm.py), and the holes they leave, which close again in a while.

const DEEP := 0.8                        # m: how far a tip goes into a meadow
const WIDE := 2.0                        # m across: a hole with the earth round it
const MANY := 72
const LAST := 50.0                       # s

var firm := PackedByteArray()
var box := [0.0, 0.0, 2.0, 0, 0]         # west, north, m a cell, cells across and down
var g: Node
var m := MultiMesh.new()
var all := []                            # [at, depth 0..1, when, seed]
var next := 0
var clock := 0.0


func _init(game: Node, dir: String) -> void:
	g = game
	var b := FileAccess.get_file_as_bytes(dir + "/firm.bin")
	if not b.is_empty():
		b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
		box = [b.decode_float(0), b.decode_float(4), b.decode_float(8), b.decode_s32(12), b.decode_s32(16)]
		firm = b.slice(20)
	var q := PlaneMesh.new()
	q.size = Vector2(WIDE, WIDE)
	m.mesh = q
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.instance_count = MANY
	for i in MANY:
		all.append([Vector3.ZERO, 0.0, -1e9, fmod(i * 0.618, 1.0)])
		m.set_instance_custom_data(i, Color(0, 0, 0, 0))
		m.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	var mat: ShaderMaterial = g._mat("hole", g.sun_dir)
	mat.render_priority = -1             # (under the machine)
	n.material_override = mat
	n.extra_cull_margin = 1000.0
	g.add_child(n)


## how far a tip goes in at p (m): none on rock, scree or a road
func deep_at(p: Vector2) -> float:
	if g.place.surface_at(p) != 0: return 0.0
	var x := int((p.x - box[0]) / box[2])
	var y := int((box[1] - p.y) / box[2])
	var rock := 0.0 if firm.is_empty() or x < 0 or y < 0 or x >= box[3] or y >= box[4] else firm[y * int(box[3]) + x] / 255.0
	return DEEP * (1.0 - smoothstep(0.15, 0.45, rock))


func open(at: Vector3) -> int:           # a foot comes down here: its hole
	next = (next + 1) % MANY
	all[next] = [at, 0.0, clock, all[next][3]]
	var sl: Vector2 = g.place.slope_at(Vector2(at.x, at.y))
	var up := Vector3(-sl.x, 1.0, sl.y).normalized()
	var x := Vector3(up.y, -up.x, 0.0).normalized()
	m.set_instance_transform(next, Transform3D(Basis(x, up, x.cross(up)), g._w(Vector2(at.x, at.y), at.z + 0.03)))
	return next


func press(i: int, k: float) -> void:    # (as deep as it ever was)
	all[i][1] = maxf(all[i][1], k)
	all[i][2] = clock


func live(dt: float) -> void:
	clock += dt
	for i in MANY:
		var h: Array = all[i]
		var old: float = clock - h[2]
		if old < LAST + 1.0: m.set_instance_custom_data(i, Color(h[1], 1.0 - smoothstep(LAST * 0.6, LAST, old), h[3], 0.0))
