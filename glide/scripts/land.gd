extends RefCounted
## The ground (tools/land.py): its heights, what stands on it, the meadows to land on. Metres: x east, y north, z up.

const SP := 0.5735764              # the map's view, 35 degrees down from the south: across u = x,
const CP := 0.8191520              # up v = y sin 35 + z cos 35
const WIND := Vector2(4.5, -2.0)   # m/s: where it blows to (from the west-north-west)

var x0 := 0.0
var y1 := 0.0
var cell := 8.0
var nx := 0
var ny := 0
var h: PackedFloat32Array
var top: PackedByteArray
var strips: Array = []


func _init() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/land.json"))
	x0 = m.x0; y1 = m.y1; cell = m.cell; nx = int(m.nx); ny = int(m.ny)
	h = FileAccess.get_file_as_bytes("res://data/land.f32").to_float32_array()
	top = FileAccess.get_file_as_bytes("res://data/land_top.u8")
	strips = m.strips


func _raw(x: float, y: float) -> float:
	var a := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var b := clampf((y1 - y) / cell, 0.0, ny - 1.001)
	var i := int(a)
	var j := int(b)
	a -= i; b -= j
	var k := j * nx + i
	return lerpf(lerpf(h[k], h[k + 1], a), lerpf(h[k + nx], h[k + nx + 1], a), b)


## A place on a strip: along it and across it from its middle (m).
func on(s: Dictionary, x: float, y: float) -> Vector2:
	var a := deg_to_rad(s.heading)
	var d := Vector2(x - s.x, y - s.y)
	return Vector2(d.x * sin(a) + d.y * cos(a), d.x * cos(a) - d.y * sin(a))


func strip_height(s: Dictionary, q: Vector2) -> float:
	return s.z + q.x * tan(deg_to_rad(s.along)) + q.y * tan(deg_to_rad(s.across))


## The ground's height; a strip's a plane, melting into the ground round it.
func height(x: float, y: float) -> float:
	var z := _raw(x, y)
	for s: Dictionary in strips:
		if absf(x - s.x) > 260.0 or absf(y - s.y) > 260.0:
			continue
		var q := on(s, x, y)
		var out := maxf(absf(q.x) - s.length / 2.0, absf(q.y) - s.width / 2.0)
		if out < 40.0:
			z = lerpf(strip_height(s, q), z, smoothstep(0.0, 40.0, out))
	return z


func strip_at(x: float, y: float) -> int:
	for i in strips.size():
		var q := on(strips[i], x, y)
		if absf(q.x) < strips[i].length / 2.0 + 35.0 and absf(q.y) < strips[i].width / 2.0 + 16.0:
			return i
	return -1


## What stands here (m), none on the strips nor on the way in to them.
func stands(x: float, y: float) -> float:
	for s: Dictionary in strips:
		if absf(x - s.x) < 420.0 and absf(y - s.y) < 420.0:
			var q := on(s, x, y)
			if absf(q.x) < s.length / 2.0 + 180.0 and absf(q.y) < 24.0:
				return 0.0
	var i := clampi(int((x - x0) / cell + 0.5), 0, nx - 1)
	var j := clampi(int((y1 - y) / cell + 0.5), 0, ny - 1)
	return float(top[j * nx + i])


func slope(x: float, y: float, d := 24.0) -> Vector2:   # the ground's rise a metre, eastwards and northwards
	return Vector2(height(x + d, y) - height(x - d, y), height(x, y + d) - height(x, y - d)) / (2.0 * d)


## The air's rise along the slopes that face the wind (m/s), fading out over some 350 m.
func ridge(x: float, y: float, over: float) -> float:
	var g := slope(x - WIND.x * 8.0, y - WIND.y * 8.0, 90.0)
	return clampf(WIND.dot(g) * 1.5, -1.0, 3.2) * clampf(1.0 - over / 380.0, 0.0, 1.0)


static func uv(p: Vector3) -> Vector2:       # a place on the picture's plane
	return Vector2(p.x, p.y * SP + p.z * CP)


static func world(p: Vector3) -> Vector3:    # to Godot's axes
	return Vector3(p.x, p.z, -p.y)
