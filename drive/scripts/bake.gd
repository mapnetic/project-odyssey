extends Node
## The picture from above, painted anew every few seconds in the light of the hour (Adrian, 27 Dec 2026: "we could make it
## update more rarely"), a strip a frame; the last two blended. While driving it is a picture again, as it was at first.

const STRIPS := 96                        # of a picture of 9 million dots; a larger one in more, each as large

var pics: Array[SubViewport] = []         # two of the place, two of the bare ground
var mats: Array[ShaderMaterial] = []
var fresh := 0                            # the newer
var busy := false
var ready_ := false                       # there is one to show
var strip := 0
var strips := 1
var times := 1.0                          # how many times as large it is
var jump := true                          # no blend: there was nothing before, or not for a while
var clock := 0.0
var done_at := 0.0
var gap := 1.0
var span := 0.01
var slow := 0.0                           # s the next blend takes, if it is said


func open(place: RefCounted, make: Callable) -> void:
	times = maxf(1.0, place.tex.tint.get_width() * place.tex.tint.get_height() / 9.2e6)
	for i in 4:
		var bare := i >= 2
		var v := SubViewport.new()
		var t: Texture2D = place.tex.under_tint if bare else place.tex.tint
		v.size = Vector2i(t.get_size())
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		var m: ShaderMaterial = make.call("place_bake")
		m.set_shader_parameter("tint_t", t)
		m.set_shader_parameter("face_t", place.tex.under_face if bare else place.tex.face)
		m.set_shader_parameter("film", PackedFloat32Array(place.d.film))
		m.set_shader_parameter("bare", 1.0 if bare else 0.0)
		m.set_shader_parameter("relit", 1.0)
		m.set_shader_parameter("size", place.size)
		m.set_shader_parameter("shade_k", 1.0)
		var r := ColorRect.new()
		r.material = m
		v.add_child(r)
		add_child(v)
		pics.append(v)
		mats.append(m)


func pic(i: int, bare := false) -> Texture2D:
	return pics[(2 if bare else 0) + i].get_texture()


## a new one, in this light (the shade in it is finished and stays as it is till this is done)
func start(light: Dictionary, quick: bool) -> void:
	busy = true
	strip = 0
	strips = ceili((2 if jump else 12 if quick else STRIPS) * times)
	gap = clock - done_at
	for i: int in [1 - fresh, 3 - fresh]:
		for k: String in light: mats[i].set_shader_parameter(k, light[k])
		mats[i].set_shader_parameter("shade_k", 1.0)


func live(dt: float) -> void:
	clock += dt
	if not busy:
		return
	if strip < strips:
		for i: int in [1 - fresh, 3 - fresh]:
			var h := pics[i].size.y
			var a := h * strip / strips
			var b := h * (strip + 1) / strips
			var r := pics[i].get_child(0) as ColorRect
			r.position.y = a
			r.size = Vector2(pics[i].size.x, b - a)
			mats[i].set_shader_parameter("part", Vector2(float(a) / h, float(b - a) / h))
			pics[i].render_target_update_mode = SubViewport.UPDATE_ONCE
		strip += 1
		return
	busy = false                                                  # (the last strip is drawn by now)
	fresh = 1 - fresh
	span = 0.001 if jump else maxf(gap * 0.95, 0.03)              # (done before the older one is painted over)
	if slow > 0.0 and not jump: span = slow
	slow = 0.0
	jump = false
	ready_ = true
	done_at = clock


func blend() -> float:
	return clampf((clock - done_at) / span, 0.0, 1.0)
