extends RefCounted
## A place of the map as tools/pack.py leaves it: its pictures, the ground's height, the surfaces, what stops a car.
## Its metres: x east, y north, z up.

const SP := 0.573576436
const CP := 0.819152044

var d := {}
var u0 := 0.0
var v0 := 0.0
var y0 := 0.0
var size := 0.0
var n := 0                       # the top grids (0.25 m)
var hn := 0                      # the heights (0.5 m)
var height: PackedFloat32Array
var gy: PackedFloat32Array
var gyw := 0
var gyh := 0
var zmin := INF
var surface: PackedByteArray
var solid: PackedByteArray
var hide: PackedByteArray
var hide_step := 0.1             # m a step of hide.png (more where high woods stand on slopes)
var tex := {}
var loop := PackedVector2Array()
var extra := []                  # what we put there ourselves and stops one: [middle, half, angle]


func open(dir: String) -> bool:
	var js := FileAccess.get_file_as_string(dir + "/place.json")
	if js.is_empty():
		return false
	d = JSON.parse_string(js)
	u0 = d.u0; v0 = d.v0; y0 = d.y0; size = d.size; n = int(d.top_n); hide_step = d.get("hide_step", 0.1); hn = int(d.height_n)
	height = FileAccess.get_file_as_bytes(dir + "/height.f32").to_float32_array()
	for h in height:
		zmin = minf(zmin, h)
	for p in d.loop:
		loop.append(Vector2(p[0], p[1]))
	for k: String in ["map.jpg", "under.jpg", "hide.png", "light.png"]:
		var im := _image(dir + "/" + k)
		if k == "hide.png":
			hide = im.get_data()
		if k.ends_with(".jpg"):
			im.generate_mipmaps()
		tex[k.get_basename()] = ImageTexture.create_from_image(im)
	if d.has("film") and FileAccess.file_exists(dir + "/tint.jpg"):      # (tools/relit.py: the colours apart from the light)
		for k: String in ["tint.jpg", "under_tint.jpg", "face.webp", "under_face.webp"]:
			var im := _image(dir + "/" + k)
			if im.get_width() < 5000: im.generate_mipmaps()      # (a large one: a third of its memory)
			tex[k.get_basename()] = ImageTexture.create_from_image(im)
	surface = _image(dir + "/surface.png").get_data()
	solid = _image(dir + "/solid.png").get_data()
	gyw = int(d.quarter[0]); gyh = int(d.quarter[1])
	var raw := FileAccess.get_file_as_bytes(dir + "/ground_y.f32")
	gy = raw.to_float32_array()
	tex["ground_y"] = ImageTexture.create_from_image(Image.create_from_data(gyw, gyh, false, Image.FORMAT_RF, raw))
	return true


func _image(p: String) -> Image:
	var im := Image.new()
	var b := FileAccess.get_file_as_bytes(p)
	if p.ends_with(".jpg"):
		im.load_jpg_from_buffer(b)
	elif p.ends_with(".webp"):
		im.load_webp_from_buffer(b)
	else:
		im.load_png_from_buffer(b)
		if im.get_format() != Image.FORMAT_L8:
			im.convert(Image.FORMAT_L8)
	return im


func z_at(p: Vector2) -> float:
	var a := (p.x - u0) / size * hn - 0.5
	var b := (y0 + size - p.y) / size * hn - 0.5
	var i := clampi(int(floor(a)), 0, hn - 2)
	var j := clampi(int(floor(b)), 0, hn - 2)
	var f := clampf(a - i, 0, 1)
	var g := clampf(b - j, 0, 1)
	return lerpf(lerpf(height[j * hn + i], height[j * hn + i + 1], f),
		lerpf(height[(j + 1) * hn + i], height[(j + 1) * hn + i + 1], f), g)


func slope_at(p: Vector2) -> Vector2:        # (over a car's length: the bumps of the ground are not its slope)
	return Vector2(z_at(p + Vector2(1.2, 0)) - z_at(p - Vector2(1.2, 0)),
		z_at(p + Vector2(0, 1.2)) - z_at(p - Vector2(0, 1.2))) / 2.4


func surface_at(p: Vector2) -> int:
	var i := clampi(int((p.x - u0) / size * n), 0, n - 1)
	var j := clampi(int((y0 + size - p.y) / size * n), 0, n - 1)
	return surface[j * n + i]


## the metres to what stops a car: houses, fences, trunks, the place's edges
func free_at(p: Vector2) -> float:
	var a := (p.x - u0) / size * n - 0.5
	var b := (y0 + size - p.y) / size * n - 0.5
	var i := clampi(int(floor(a)), 0, n - 2)
	var j := clampi(int(floor(b)), 0, n - 2)
	var f := clampf(a - i, 0, 1)
	var g := clampf(b - j, 0, 1)
	var s := lerpf(lerpf(solid[j * n + i], solid[j * n + i + 1], f),
		lerpf(solid[(j + 1) * n + i], solid[(j + 1) * n + i + 1], f), g) / 20.0 - 6.4
	var v := p.y * SP + z_at(p) * CP - v0
	for e: Array in extra:
		var q := ((p - e[0]) as Vector2).rotated(-e[2]).abs() - (e[1] as Vector2)
		s = minf(s, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0))
	return minf(s, minf(minf(p.x - u0, u0 + size - p.x) - 1.0, minf(v, size * SP - v) - 1.0))


func away_at(p: Vector2) -> Vector2:
	var e := 0.3
	return Vector2(free_at(p + Vector2(e, 0)) - free_at(p - Vector2(e, 0)),
		free_at(p + Vector2(0, e)) - free_at(p - Vector2(0, e))).normalized()


## is the point (z over the ground) behind something in the picture?
func hidden(p: Vector2, over: float) -> bool:
	var u := (p.x - u0) / size
	var v := 1.0 - (p.y * SP + (z_at(p) + over) * CP - v0) / (size * SP)
	if u < 0 or u >= 1 or v < 0 or v >= 1:
		return false
	var w := int(d.px[0])
	var h := hide[int(v * int(d.px[1])) * w + int(u * w)] * hide_step
	return h > 0.3 and gy[mini(int(v * gyh), gyh - 1) * gyw + mini(int(u * gyw), gyw - 1)] - h < p.y - 0.4


func org() -> Vector3:                       # the scene's middle
	return Vector3(u0 + size / 2, y0 + size / 2, zmin)


func known_at(_p: Vector2) -> bool:          # (wide.gd: is the picture there yet?)
	return true
