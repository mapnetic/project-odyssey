extends Node3D
## What can be found by the roads: petrol cans, a wheel, a well with water. Small 3D things on the picture; the LiDAR
## draws them amber, so the window finds what the picture hides behind a fence.

const CarMesh := preload("res://scripts/car_mesh.gd")
const NEAR := 5.5                         # m from the car's middle

var all := []                             # {kind, pos, node, node2}
var by_road := []


func open(place: RefCounted, w: Callable, mat: Material, blob: Material, rng: RandomNumberGenerator, kinds := ["well", "can", "can", "can", "wheel"]) -> void:
	for r: Array in place.d.roads:
		for i in r.size() - 1:
			var a := Vector2(r[i][0], r[i][1])
			var b := Vector2(r[i + 1][0], r[i + 1][1])
			var side := (b - a).normalized().orthogonal()
			for k in int(a.distance_to(b) / 4.0) + 1:
				for s: float in [-1.0, 1.0]:
					for off: float in [4.2, 5.4]:
						var p := a.lerp(b, minf(1.0, k * 4.0 / maxf(a.distance_to(b), 0.1))) + side * s * off
						if place.surface_at(p) == 0 and place.free_at(p) > 0.9:
							by_road.append(p)
	for kind: String in kinds:
		for tries in 200:
			if by_road.is_empty():
				return
			var p: Vector2 = by_road[rng.randi_range(0, by_road.size() - 1)]
			var ok := true
			for t: Dictionary in all:
				ok = ok and p.distance_to(t.pos) > 55.0
			if ok or tries == 199:
				_put(kind, p, place, w, mat, blob, rng)
				break


func _put(kind: String, p: Vector2, place: RefCounted, w: Callable, mat: Material, blob: Material, rng: RandomNumberGenerator) -> void:
	var c := CarMesh.new()
	c.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.5
	match kind:
		"can":
			c.block([-0.24, 0.24, 0.11, 0.0], [-0.24, 0.20, 0.11, 0.50], Color(0.42, 0.05, 0.03, 1))
			c.block([-0.14, 0.12, 0.03, 0.50], [-0.12, 0.10, 0.03, 0.58], Color(0.10, 0.02, 0.02, 1))
		"wheel":
			c.block([-0.32, 0.32, 0.13, 0.0], [-0.23, 0.23, 0.32, 0.14], CarMesh.DARK)
			c.block([-0.15, 0.15, 0.15, 0.14], [-0.14, 0.14, 0.14, 0.17], CarMesh.STEEL)
		"well":
			r = 1.3
			c.block([-0.75, 0.75, 0.75, 0.0], [-0.72, 0.72, 0.72, 0.80], Color(0.42, 0.40, 0.36, 1))
			c.block([-0.52, 0.52, 0.52, 0.80], [-0.52, 0.52, 0.52, 0.81], Color(0.01, 0.015, 0.02, 1))
			for s: float in [-1.0, 1.0]:
				c.block([-0.06, 0.06, 0.06, 0.0], [-0.06, 0.06, 0.06, 1.95], Color(0.20, 0.12, 0.06, 1), 0.80 * s)
			c.block([-0.95, 0.95, 1.10, 1.90], [-0.06, 0.06, 1.10, 2.45], Color(0.30, 0.17, 0.09, 1), 0.0, true)
	var m: ArrayMesh = c.st.commit()
	var n := Node3D.new()
	n.position = w.call(p, place.z_at(p))
	n.rotation.y = rng.randf_range(-0.6, 0.6)
	add_child(n)
	var seen := MeshInstance3D.new()
	seen.mesh = m
	seen.material_override = mat
	n.add_child(seen)
	var amber := StandardMaterial3D.new()
	amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color = Color(1.0, 0.66, 0.16)
	amber.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lit := MeshInstance3D.new()
	lit.mesh = m
	lit.material_override = amber
	lit.layers = 2
	n.add_child(lit)
	# its shadow, soft
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in [0, 1, 2, 0, 2, 3]:
		var q: Vector2 = [Vector2(-1.7, -0.6), Vector2(0.7, -0.6), Vector2(0.7, 0.6), Vector2(-1.7, 0.6)][i]
		st.set_color(Color(0.02, 0.025, 0.03, 0.55))
		st.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
		st.add_vertex(Vector3(q.x * r * 1.2, 0.03, q.y * r * 1.5))
	var sh := MeshInstance3D.new()
	sh.mesh = st.commit()
	sh.material_override = blob
	n.add_child(sh)
	sh.global_rotation = Vector3.ZERO
	all.append({"kind": kind, "pos": p, "node": n})


func near(p: Vector2, most := NEAR) -> int:
	var best := -1
	for i in all.size():
		var d: float = p.distance_to(all[i].pos)
		if d < most and (best < 0 or d < p.distance_to(all[best].pos)):
			best = i
	return best


func take(i: int) -> void:
	(all[i].node as Node3D).queue_free()
	all.remove_at(i)
