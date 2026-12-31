extends RefCounted
## The shadows of clouds that go slowly over the place (so that the picture is not a photograph). One small picture of noise that repeats, looked at once a dot
## by the squares and the machine (place.gdshaderinc: cloud_at, clouded). They are laid on the picture, not on the ground: up and down a slope they do not shift.

const TILE := 1600.0                     # m: how large the picture of them is
const WIND := Vector2(7.0, 2.6)          # m/s, east and north
const COVER := 0.60                      # the noise over it is cloud (0..1)
const SOFT := 0.18                       # their edge
const N := 256

var on := true
var strong := 1.0
var gone := Vector2.ZERO                 # m: how far the wind has brought them
var im: Image
var pic: ImageTexture


func _init() -> void:
	var f := FastNoiseLite.new()
	f.seed = 5
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = 0.017
	f.fractal_octaves = 4
	f.fractal_gain = 0.42
	im = f.get_seamless_image(N, N)
	im.convert(Image.FORMAT_R8)
	var b := im.get_data()
	for i in b.size(): b[i] = int(255.0 * smoothstep(COVER - SOFT, COVER + SOFT, b[i] / 255.0))
	im = Image.create_from_data(N, N, false, Image.FORMAT_R8, b)
	pic = ImageTexture.create_from_image(im)


func live(dt: float) -> void:
	gone += WIND * dt
	gone = Vector2(fposmod(gone.x, TILE), fposmod(gone.y, TILE))


## for the shaders: where they are, a tile's share a metre, how strong
func told() -> Vector4: return Vector4(gone.x / TILE, gone.y / TILE, 1.0 / TILE, strong if on else 0.0)


## how much of the sun a cloud takes at a point of the picture (u, v), 0..1
func at(uv: Vector2) -> float:
	if not on: return 0.0
	var q := (Vector2(uv.x, uv.y / 0.573576436) - gone) / TILE * N
	return im.get_pixel(posmod(int(floor(q.x)), N), posmod(int(floor(q.y)), N)).r * strong
