shader_type spatial;
// what the car leaves on the ground (its tracks) and lifts from it (dust)
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never;
#include "place.gdshaderinc"
uniform float puff = 0.0;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 p = place_of(wp);
	float a = COLOR.a;
	if (puff > 0.5) a *= smoothstep(1.0, 0.0, length(UV * 2.0 - 1.0));
	else a *= smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	float lit = texture(light_t, uv_of(p)).r;
	ALBEDO = COLOR.rgb * mix(0.45, 1.0, lit);
	ALPHA = a * seen(p);
}
