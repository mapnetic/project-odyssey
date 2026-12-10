shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
// The sea of fog's upper layers: veils over its opaque one, thicker where their billows are, thinning to nothing
// where the ground comes up to them, so the mountains rising out of it come out of it softly, not cut by lines.
// fog_sea.gdshaderinc.

#include "res://shaders/fog_sea.gdshaderinc"

uniform float thick = 0.5;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = billow(world.xz);
	ALBEDO = mix(vec3(0.74, 0.78, 0.84), vec3(0.97, 0.97, 0.95), clamp(0.3 + 1.2 * n, 0.0, 1.0));
	ALPHA = clamp(thick * (0.35 + 1.8 * (n - 0.35)), 0.0, 1.0)
			* smoothstep(0.0, 18.0, world.y - ground_under(world.xz));
}
