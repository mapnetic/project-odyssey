shader_type spatial;
// what the operator draws on the map once a camera has seen it
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never;
#include "place.gdshaderinc"
uniform float drawn = 0.0;   // 0..1: how much of it is drawn already (COLOR.r: when each stroke's turn comes)
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0), grain = dabs(vec2(UV.x * 3.0, UV.y * 9.0)) * 0.6 + dabs(vec2(UV.x * 7.0 + 3.0, UV.y * 26.0)) * 0.4;
	float a = (1.0 - smoothstep(0.55, 1.0, across + (grain - 0.5) * 0.7)) * smoothstep(0.16, 0.42, grain);
	ALBEDO = vec3(0.93, 0.89, 0.78);
	ALPHA = a * 0.92 * step(COLOR.r, drawn) * seen(place_of(wp) + vec3(0.0, -0.3, 0.0));
}
