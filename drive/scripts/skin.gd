extends RefCounted
## The walking machine as Blender made it (Adrian, 30 Dec 2026: "can we render it with blender, to give it a look that belongs in the landscape?"):
## machine/, made by tools/machine.py: the hull and the five pieces of a leg, their pictures. U: these, or the first ones, built in code.

const WHAT := ["hull", "leg", "ball", "goods", "build"]

var g: Node
var mesh := {}                           # "hull", "leg0".."leg4", "wheel", "arm", "ball", "belt", "goods", "build"
var pics := {}                           # of each of WHAT: [the paint, which way it looks]
var hull_mat: ShaderMaterial
var leg_mat: ShaderMaterial
var loads := {}                          # what it carries (1, 2): its material
var on := false


func _init(game: Node) -> void:
	g = game
	for w: String in WHAT:
		var by := FileAccess.get_file_as_bytes("res://machine/%s.bin" % w)
		var js: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://machine/%s.json" % w))
		if by.is_empty() or js == null: return
		var n := by.size() / 20
		var v := by.slice(0, n * 12).to_vector3_array()
		var uv := by.slice(n * 12).to_vector2_array()
		for a: Dictionary in js:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = v.slice(int(a.from), int(a.from) + int(a.n))
			arr[Mesh.ARRAY_TEX_UV] = uv.slice(int(a.from), int(a.from) + int(a.n))
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh[a.name] = m
		pics[w] = []
		for t: String in ["", "_n"]:
			var im := Image.new()
			im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://machine/%s%s.webp" % [w, t]))
			im.generate_mipmaps()
			pics[w].append(ImageTexture.create_from_image(im))
	hull_mat = dress(g._mat("machine", g.sun_dir), "hull")
	leg_mat = dress(g._mat("machine", g.sun_dir), "leg")
	leg_mat.set_shader_parameter("under", 1.0)
	loads = {1: dress(g._mat("machine", g.sun_dir), "goods"), 2: dress(g._mat("machine", g.sun_dir), "build")}
	on = true


func dress(m: ShaderMaterial, what: String) -> ShaderMaterial:
	m.set_shader_parameter("skin", pics[what][0])
	m.set_shader_parameter("look", pics[what][1])
	return m
