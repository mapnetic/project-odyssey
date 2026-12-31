extends RefCounted
## How soft the ground is under the walking machine's pointed feet (Adrian: "the tips should go slightly into soft ground; on rock they should not",
## then: "don't make a black hole, make no hole"): from tools/firm.py. The leg is only cut where the grass begins (machine.gdshader).

const DEEP := 0.8                        # m: how far a tip goes into a meadow

var firm := PackedByteArray()
var box := [0.0, 0.0, 2.0, 0, 0]         # west, north, m a cell, cells across and down
var place: RefCounted


func _init(p: RefCounted, dir: String) -> void:
	place = p
	var b := FileAccess.get_file_as_bytes(dir + "/firm.bin")
	if b.is_empty(): return
	b = b.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	box = [b.decode_float(0), b.decode_float(4), b.decode_float(8), b.decode_s32(12), b.decode_s32(16)]
	firm = b.slice(20)


## how far a tip goes in at p (m): none on rock, scree or a road
func deep_at(p: Vector2) -> float:
	if place.surface_at(p) != 0: return 0.0
	return DEEP * (1.0 - smoothstep(0.15, 0.45, rock_at(p)))


## how much of the ground at p is rock, 0..1
func rock_at(p: Vector2) -> float:
	var x := int((p.x - box[0]) / box[2])
	var y := int((box[1] - p.y) / box[2])
	return 0.0 if firm.is_empty() or x < 0 or y < 0 or x >= box[3] or y >= box[4] else firm[y * int(box[3]) + x] / 255.0


## how badly a foot holds at p, 0..1: on steep rock, a little on a very steep meadow; on a road it always does
func loose_at(p: Vector2) -> float:
	if place.surface_at(p) != 0: return 0.0
	var up: float = (place.slope_at(p) as Vector2).length()
	if up < 0.3: return 0.0
	var rock := smoothstep(0.15, 0.6, rock_at(p))
	return maxf(rock * smoothstep(0.3, 1.1, up), 0.5 * smoothstep(0.75, 1.3, up))
