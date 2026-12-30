shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never;
#include "place.gdshaderinc"
// where a foot of the walking machine went into the ground (scripts/holes.gd): the hole, the earth pushed up round it
varying vec3 wp;
varying flat vec4 own;         // how deep (0..1), how far faded, its seed

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 p = place_of(wp);
	vec2 q = (UV - 0.5) * 2.0;
	float n = dabs(q * 4.0 + own.z * 90.0) * 0.6 + dabs(q * 9.0 + own.z * 50.0) * 0.4;
	float r = length(q) + (n - 0.5) * 0.34, k = own.x;
	float ring = 1.0 - smoothstep(0.62, 0.86, r + (1.0 - k) * 0.5);
	float hole = 1.0 - smoothstep(0.20, 0.32, r + (1.0 - k) * 0.25);
	float lit = mix(0.42, 1.0, texture(light_t, uv_of(p)).r);
	// (the ring's far side looks to the sun or away from it)
	float side = 1.0 + 0.35 * dot(normalize(q + vec2(1e-3)) * vec2(1.0, -1.0), -normalize(to_sun.xy)) * (1.0 - hole);
	vec3 earth = mix(vec3(0.095, 0.075, 0.045), vec3(0.200, 0.165, 0.105), n) * lit * side;
	ALBEDO = mix(earth, vec3(0.018, 0.013, 0.008), hole * 0.9);
	ALPHA = max(ring * smoothstep(0.16, 0.42, n + 0.12 * k), hole) * 0.92 * own.y * seen(p);
}
