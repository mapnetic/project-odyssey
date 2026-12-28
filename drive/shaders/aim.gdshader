shader_type spatial;
// what the drone's screen lays over the ground: the ring where a parcel is to go or would fall; and the drone's shade
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never;
#include "place.gdshaderinc"
uniform vec4 col = vec4(1.0);
uniform float ring = 1.0;    // 0: a blot
uniform float thin = 0.10;
uniform float scan = 0.0;    // 1: for the LiDAR's cameras (nothing of the picture hides it)
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float rough = scan > 0.5 ? 0.0 : (dabs(q * 9.0 + 3.0) - 0.5) * 0.09;        // (chalk)
	float w = fwidth(r);
	float a = mix(1.0 - smoothstep(0.35, 1.0, r + rough * 2.0), smoothstep(-w, w, thin - abs(r - 0.88 + rough)), ring);
	ALBEDO = col.rgb;
	ALPHA = col.a * a * (scan > 0.5 ? 1.0 : seen(place_of(wp) + vec3(0.0, 0.0, 0.05)));
}
