extends RefCounted
## The walking machine as Blender made it (Adrian, 30 Dec 2026: "can we render it with blender, to give it a look that belongs in the landscape?"):
## machine/, made by tools/machine.py: the hull and the five pieces of a leg, their pictures. U: these, or the first ones, built in code.

var g: Node
var mesh := {}                           # "hull", "leg0".."leg4"
var hull_mat: ShaderMaterial
var leg_mat: ShaderMaterial
var on := false


func _init(game: Node) -> void:
	g = game
	var by := FileAccess.get_file_as_bytes("res://machine/machine.bin")
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://machine/machine.json"))
	if by.is_empty() or js == null: return
	var f := by.to_float32_array()
	for a: Dictionary in js:
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var n := int(a.n)
		v.resize(n)
		uv.resize(n)
		for i in n:
			var k := (int(a.from) + i) * 5
			v[i] = Vector3(f[k], f[k + 2], -f[k + 1])
			uv[i] = Vector2(f[k + 3], f[k + 4])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_TEX_UV] = uv
		mesh[a.name] = ArrayMesh.new()
		mesh[a.name].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	hull_mat = _mat("hull")
	leg_mat = _mat("leg")
	leg_mat.set_shader_parameter("under", 1.0)
	on = true


func _mat(name: String) -> ShaderMaterial:
	var m: ShaderMaterial = g._mat("machine", g.sun_dir)
	for t: Array in [["skin", ""], ["look", "_n"]]:
		var im := Image.new()
		im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://machine/%s%s.webp" % [name, t[1]]))
		im.generate_mipmaps()
		m.set_shader_parameter(t[0], ImageTexture.create_from_image(im))
	return m
