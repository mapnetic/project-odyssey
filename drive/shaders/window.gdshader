shader_type spatial;
// The lit windows on the picture from above: the houses' own (tools/painted.py), seen where the picture shows them
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_add, depth_draw_never;
#include "place.gdshaderinc"
uniform sampler2DArray pics : source_color, filter_linear_mipmap, repeat_enable;
varying flat vec4 what;
varying vec3 wp;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	what = CUSTOM0;
}

void fragment() {
	// (the same hours and rooms as painted_house.gdshader's)
	float who_ = hash(vec2(floor(what.z * 9973.0), 5.0)), room = hash(floor(wp.xz * 0.7) + who_ * 50.0);
	float on = smoothstep(0.0, 0.03, home_lit - who_) * step(0.30, room) * smoothstep(0.0, 0.25, home_lit);
	if (on <= 0.0) discard;
	vec3 tex = what.x >= 0.0 ? texture(pics, vec3(UV.x, 1.0 - UV.y, what.x)).rgb : vec3(0.0);
	float pane = 1.0 - smoothstep(0.38, 0.80, tex.r - tex.b * 0.55);
	vec2 q = abs(UV - 0.5) * 2.0;
	ALBEDO = vec3(1.0, 0.46, 0.13) * mix(0.7, 1.15, room) * on * pane * (1.0 - smoothstep(0.72, 0.84, max(q.x, q.y))) * seen(place_of(wp));
}
