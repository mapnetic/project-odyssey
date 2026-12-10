shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_never, blend_mix;
// The thin layer over the sea of fog's top (fog_top.gdshaderinc's fog_wisps; Adrian, 10 Dec, a suggestion passed
// on: "a second thin, half-transparent layer 40 to 60 m higher, with sparser patches of cloud moving very slowly"):
// the same rings round the eye as its top's, FOG_WISP_UP over its field's top and its broadest swell; its patches
// lit as its crests are, half seen through, fading out far off (where they would shimmer) and into the horizon.

#include "res://shaders/fog_top.gdshaderinc"

uniform vec4 scene_box = vec4(-1.0e9, -1.0e9, 1.0e9, 1.0e9);       // the scene's flat land: west, south, east, north
uniform float earth_r = 7322988.0;
uniform vec3 horizon = vec3(0.76, 0.83, 0.9);   // the sky's colour at the horizon (cockpit.gd's HORIZON)

varying vec2 place;                     // east, north (m)

void vertex() {
	vec3 eye3 = INV_VIEW_MATRIX[3].xyz;
	vec2 eye = vec2(eye3.x, -eye3.z);
	place = vec2(VERTEX.x, -VERTEX.z);
	vec2 d = place - eye;
	float dist = length(d);
	VERTEX.y = fog_base(place) + FOG_WISP_UP + fog_size(place, 1900.0, 7.0, vec2(4.0, 1.5), 1.0 / 60.0, 0.0, false, 0.0).x;
	vec2 u = d / max(dist, 1.0);
	float flat_to = 0.0;                // (as land_far.gdshader: from where the scene's flat land ends this way)
	if (eye.x > scene_box.x && eye.x < scene_box.z && eye.y > scene_box.y && eye.y < scene_box.w) {
		float tx = u.x > 1.0e-6 ? (scene_box.z - eye.x) / u.x : (u.x < -1.0e-6 ? (scene_box.x - eye.x) / u.x : 1.0e9);
		float ty = u.y > 1.0e-6 ? (scene_box.w - eye.y) / u.y : (u.y < -1.0e-6 ? (scene_box.y - eye.y) / u.y : 1.0e9);
		flat_to = min(min(tx, ty), dist);
	}
	VERTEX.y -= (dist * dist - flat_to * flat_to) / (2.0 * earth_r);
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(world - eye);
	float edge = sqrt(2.0 * earth_r * max(eye.y - world.y, 10.0));
	float mpp = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / max(abs(eye.y - world.y) / dist, 0.01);
	float a = 0.75 * fog_wisps(place, mpp) * (1.0 - smoothstep(0.15, 0.5, dist / edge));
	if (a < 0.003) {
		discard;
	}
	vec3 n = normalize(vec3(fog_sun.x, 1.0, fog_sun.z));   // (lit from above and toward the sun: their tops)
	ALBEDO = mix(vec3(0.8, 0.85, 0.92), vec3(1.0, 0.99, 0.965), clamp(0.55 + dot(n, fog_sun.xyz) * 0.5, 0.0, 1.0));
	ALPHA = a;
}
