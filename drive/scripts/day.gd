extends Node
## The time of day in the painted view (Adrian, 27 Dec 2026: "how do we make time pass? the shadows are rather
## pre-rendered"). An early October day at the village's latitude: where the sun and the moon are, the colours of the
## light, the sky and the haze, who has the windows lit; and the shade, worked out anew while playing.
##
## The shade: up to what height each place lies in it (as before), from the height of all that stands there (top.bin).
## Along the light's way the highest thing counts, less what the light has come down by then. Four looks a pass, each
## pass four times as far: five passes reach 256 m. A pass is done in strips, one a frame, so that no frame is
## longer than the others (Adrian: "it runs jerkily"). Two results are kept and blended.

const LAT := 46.52
const DECL := -5.0
const NOON := 13.0                        # (summer time)
const PACE := 0.5 / 60.0                  # hours a second: a day's light in some 24 minutes
const RUSH := 0.6                         # with T held
const EVERY := 5.0                        # s between two shades, as time passes by itself

const NAMES := ["sun_c", "amb_c", "haze_c", "low", "mid", "top", "dark", "bright"]
#           the light's height: sun, from all round, haze, the sky low, mid, top, the clouds' shade and light
const TABLE := [
	[-16.0, Vector3(0, 0, 0), Vector3(0.105, 0.145, 0.300), Vector3(0.030, 0.045, 0.100), Vector3(0.045, 0.062, 0.130), Vector3(0.022, 0.038, 0.094), Vector3(0.010, 0.020, 0.058), Vector3(0.016, 0.024, 0.055), Vector3(0.050, 0.062, 0.115)],
	[-9.0, Vector3(0, 0, 0), Vector3(0.130, 0.165, 0.350), Vector3(0.070, 0.080, 0.165), Vector3(0.150, 0.125, 0.190), Vector3(0.052, 0.075, 0.165), Vector3(0.020, 0.036, 0.100), Vector3(0.036, 0.042, 0.085), Vector3(0.080, 0.075, 0.130)],
	[-3.0, Vector3(0, 0, 0), Vector3(0.340, 0.330, 0.540), Vector3(0.360, 0.220, 0.250), Vector3(0.760, 0.360, 0.240), Vector3(0.270, 0.265, 0.420), Vector3(0.062, 0.105, 0.260), Vector3(0.200, 0.165, 0.270), Vector3(0.560, 0.270, 0.260)],
	[-0.5, Vector3(0, 0, 0), Vector3(0.520, 0.440, 0.640), Vector3(0.540, 0.280, 0.230), Vector3(0.980, 0.440, 0.220), Vector3(0.420, 0.365, 0.470), Vector3(0.100, 0.155, 0.340), Vector3(0.320, 0.235, 0.350), Vector3(0.900, 0.400, 0.280)],
	[4.0, Vector3(2.10, 0.78, 0.18), Vector3(0.660, 0.580, 0.760), Vector3(0.640, 0.360, 0.230), Vector3(1.000, 0.540, 0.260), Vector3(0.480, 0.470, 0.550), Vector3(0.130, 0.225, 0.420), Vector3(0.460, 0.350, 0.440), Vector3(1.080, 0.620, 0.380)],
	[15.0, Vector3(2.55, 1.32, 0.46), Vector3(0.800, 0.770, 0.940), Vector3(0.700, 0.450, 0.280), Vector3(0.940, 0.660, 0.400), Vector3(0.420, 0.560, 0.660), Vector3(0.160, 0.310, 0.500), Vector3(0.620, 0.500, 0.520), Vector3(1.050, 0.820, 0.580)],
	[34.0, Vector3(2.35, 1.95, 1.42), Vector3(0.780, 0.880, 1.080), Vector3(0.560, 0.620, 0.680), Vector3(0.800, 0.830, 0.800), Vector3(0.390, 0.590, 0.760), Vector3(0.140, 0.320, 0.580), Vector3(0.680, 0.700, 0.760), Vector3(1.120, 1.060, 0.960)],
]

var hour := 16.5
var own_sun := Vector3.ZERO              # where the sun stands, when the picture was rendered with another than this hour's (x east, y up, z south)
var still := false                         # time stands (the shadows are Blender's, of this hour)
var rush := false
var mats: Array[ShaderMaterial] = []
var sky: ShaderMaterial
var now := {}                             # the colours as they are
var alt := 0.0                            # the sun's height, degrees
var to_light := Vector3.UP
var moon := false
var size := 400.0
var top_t: Texture2D
var passes: Array[SubViewport] = []       # two to and fro, two results
var fine: Array[ShaderMaterial] = []
var step := -1                            # the pass at work
var strip := 0                            # and its strip
var strips := 1
var fresh := 0                            # the newer result
var since := 0.0
var span := 0.01                          # s the blend takes
var first := true
var tick := 0
var old_t: Texture2D                      # the two shades to blend, and how far
var new_t: Texture2D
var blend := 1.0
var finished := false                    # a new shade is there (who uses it says so)
var hold := false                        # it is being used: no other is begun


static func toward(hour_: float, decl: float) -> Vector3:   # x east, y up, z south
	var h := deg_to_rad((hour_ - NOON) * 15.0)
	var l := deg_to_rad(LAT)
	var d := deg_to_rad(decl)
	return Vector3(-cos(d) * sin(h), sin(l) * sin(d) + cos(l) * cos(d) * cos(h), sin(l) * cos(d) * cos(h) - cos(l) * sin(d)).normalized()


func open(top: Texture2D, n: int, size_: float) -> void:
	top_t = top
	_light()
	size = size_
	for i in 4:
		var v := SubViewport.new()
		v.size = Vector2i(n, n)
		v.disable_3d = true
		v.use_hdr_2d = true                                       # (heights, not colours)
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		var r := ColorRect.new()
		r.size = Vector2(n, n)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/painted_shade.gdshader")
		r.material = m
		v.add_child(r)
		add_child(v)
		passes.append(v)
		fine.append(m)


func shade(i: int) -> Texture2D:
	return passes[2 + i].get_texture()


## one pass more, of the light as it stood at the first
func _pass() -> void:
	var to: int = [0, 1, 0, 1, 2 + (1 - fresh)][step]
	var m := fine[to]
	if step == 0 and strip == 0:
		strips = 1 if first else 2 if rush else 8
		var flat := Vector2(to_light.x, to_light.z)
		for f in fine:
			f.set_shader_parameter("way", flat.normalized() / size)
			f.set_shader_parameter("down", to_light.y / maxf(flat.length(), 0.01))
	m.set_shader_parameter("from", top_t if step == 0 else passes[(step + 1) % 2].get_texture())
	m.set_shader_parameter("start", 0.45 if step == 0 else 0.0)
	m.set_shader_parameter("each", 0.25 * pow(4.0, step))
	var n := passes[to].size.y
	var r := passes[to].get_child(0) as ColorRect
	r.position.y = n * strip / strips
	r.size.y = n / strips
	m.set_shader_parameter("part", Vector2(float(strip) / strips, 1.0 / strips))
	passes[to].render_target_update_mode = SubViewport.UPDATE_ONCE
	strip += 1
	if strip >= strips:
		strip = 0
		step += 1


func _light() -> void:
	var s := own_sun if own_sun != Vector3.ZERO else toward(hour, DECL)
	var l := toward(hour + 12.0, -DECL)
	alt = rad_to_deg(asin(s.y))
	var i := 0
	while i < TABLE.size() - 2 and alt > TABLE[i + 1][0]: i += 1
	var k := clampf((alt - TABLE[i][0]) / (TABLE[i + 1][0] - TABLE[i][0]), 0.0, 1.0)
	for j in NAMES.size():
		now[NAMES[j]] = (TABLE[i][j + 1] as Vector3).lerp(TABLE[i + 1][j + 1], k)
	var early := (1.0 if hour < NOON else 0.0) * (1.0 - smoothstep(10.0, 32.0, alt)) * smoothstep(-9.0, 0.0, alt)
	now.sun_c *= Vector3.ONE.lerp(Vector3(0.88, 1.08, 1.75), early)       # (the morning: cooler, misty)
	now.haze_c *= Vector3.ONE.lerp(Vector3(0.88, 1.12, 1.65), early)
	now.low *= Vector3.ONE.lerp(Vector3(0.93, 1.02, 1.40), early)
	now.mist = lerpf(0.0011, 0.0042, early)
	var is_moon := alt < -4.5
	to_light = l if is_moon else s
	if is_moon:
		now.sun_c = Vector3(0.26, 0.37, 0.62) * smoothstep(-5.0, -11.0, alt) * smoothstep(0.01, 0.12, l.y)
	if is_moon != moon:                                       # (between the two there is no light: nothing jumps)
		moon = is_moon
		first = true
	now.to_sun = to_light
	now.sun_at = s
	now.moon_at = l
	now.stars = smoothstep(-5.0, -13.0, alt)
	now.drift = hour * 0.016
	now.lamp = smoothstep(2.5, -2.5, alt)
	# how many houses have a light on: more and more at dusk, few after eleven, some again before the morning
	var h := fposmod(hour - 12.0, 24.0)
	now.home_lit = smoothstep(3.0, -7.0, alt) * lerpf(0.72, 0.10, smoothstep(9.5, 13.0, h)) + 0.42 * smoothstep(16.8, 18.6, h) * smoothstep(3.0, -2.0, alt)


func clock() -> String:
	var q := int(fposmod(hour, 24.0) * 60.0)
	return "%02d:%02d" % [q / 60, q % 60]


func live(dt: float, seen: bool) -> void:
	if not still: hour = fposmod(hour + dt * (RUSH if rush else PACE), 24.0)
	since += dt
	_light()
	if not seen:
		return
	if step >= 0:
		if step < 5:
			_pass()
		else:                                                     # (the last one is drawn by now)
			fresh = 1 - fresh
			finished = true
			step = -1
			span = 0.001 if first else maxf(since * 0.78, 0.05)   # (as long as it took, but done before the older one is drawn over)
			if first:
				first = false
			since = 0.0
	if step < 0 and not hold and (first or (not still and (rush or since > EVERY))):
		step = 0
		strip = 0
	tick += 1
	old_t = shade(1 - fresh)
	new_t = shade(fresh)
	blend = clampf(since / span, 0.0, 1.0)
	var u := {"shade_t": old_t, "shade_u": new_t, "shade_k": blend}
	for k: String in ["sun_c", "amb_c", "haze_c", "mist", "to_sun", "lamp", "home_lit"]: u[k] = now[k]
	if not rush and tick % 12 != 0 and tick > 60 and not first:   # (the rest changes slowly)
		u = {"shade_t": old_t, "shade_u": new_t, "shade_k": blend}
	for m in mats:
		for k: String in u: m.set_shader_parameter(k, u[k])
	if tick % (3 if rush or tick < 60 else 40) == 0:           # (a changed sky costs more than the same one)
		for k: String in ["low", "mid", "top", "dark", "bright", "sun_at", "moon_at", "stars", "drift"]: sky.set_shader_parameter(k, now[k])
