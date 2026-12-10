shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// The sea of fog's top (cockpit.gd: the painted view's; Adrian, 10 Dec: "dense and white, like in the Blender
// render", then "a bit 3D ... waves that move a bit"): a surface round the eye out to the horizon (rings, finer near
// the eye), lifted by its swells (fog_top.gdshaderinc: they drift, they change), each size where the mesh is fine
// enough for it; lit by the sun from their slopes (each size where a pixel is fine enough for it), grey-blue where
// the mountains keep the sun off it; dropping with the earth's curve beyond the scene as the land beyond does.
// Opaque: what lies under it is not worked out (the graphics card's depth pass), and over it the land under its
// lowest is not drawn at all (cockpit.gd: two worlds); the land's own shaders fade the ground into it at its shore.

#include "res://shaders/fog_top.gdshaderinc"

uniform vec4 scene_box = vec4(-1.0e9, -1.0e9, 1.0e9, 1.0e9);       // the scene's flat land: west, south, east, north
uniform float earth_r = 7322988.0;

varying vec2 place;                     // east, north (m)

void vertex() {
	vec3 eye3 = INV_VIEW_MATRIX[3].xyz;
	vec2 eye = vec2(eye3.x, -eye3.z);
	place = vec2(VERTEX.x, -VERTEX.z);
	vec2 d = place - eye;
	float dist = length(d);
	VERTEX.y = fog_base(place) + fog_swell(place, 0.06 * dist + 0.3).x;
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
	vec3 eye = INV_VIEW_MATRIX[3].xyz;  // (metres a pixel, from how far and how slant it is seen: the finer swells
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;   // fade where they would shimmer; not from the screen's
	float dist = length(world - eye);   // derivatives, which change from one of its slanted triangles to the next)
	float mpp = 2.0 * dist / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / sqrt(max(abs(eye.y - world.y) / dist, 0.01));
	vec3 swell = fog_waves(place, 1.5 * mpp);
	// (the field's own slope over the relief no longer lit: under the clouds, its ridges showed as long streaks)
	vec2 uv = fog_deck_uv(place);       // (the clouds' heads: the deck's light)
	ALBEDO = fog_colour(place, swell, fog_deck_top(place, mpp, true, dFdx(uv), dFdy(uv)).y);
}
