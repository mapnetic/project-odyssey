shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, fog_disabled;
#include "res://shaders/shown.gdshaderinc"
// The sea of fog's top (cockpit.gd: the painted view's; Adrian, 10 Dec: "dense and white, like in the Blender
// render", then "a bit 3D ... waves that move a bit"): a surface round the eye out to the horizon (rings, finer near
// the eye), lifted by its swells (fog_top.gdshaderinc: they drift, they change), each size where the mesh is fine
// enough for it; lit by the sun from their slopes (each size where a pixel is fine enough for it), grey-blue where
// the mountains keep the sun off it; dropping with the earth's curve beyond the scene as the land beyond does.
// Opaque: what lies under it is not worked out (the graphics card's depth pass), and over it the land under its
// lowest is not drawn at all (cockpit.gd: two worlds); the land's own shaders fade the ground into it at its shore.

#include "res://shaders/fog_top.gdshaderinc"
#include "res://shaders/photo_sky.gdshaderinc"

uniform vec4 scene_box = vec4(-1.0e9, -1.0e9, 1.0e9, 1.0e9);       // the scene's flat land: west, south, east, north
uniform float earth_r = 7322988.0;
uniform vec3 horizon = vec3(0.76, 0.83, 0.9);   // the sky's colour at the horizon (cockpit.gd's HORIZON)
uniform bool photo = false;             // the sky photographed (photo_sky.gdshaderinc): melt into it, as seen there

uniform float low = 0.0;                // (the drawn sky's, sky.gdshader: the sun at the horizon, 1)
uniform vec3 drawn_light = vec3(1.0, 0.97, 0.92);   // (and its sun's light)

varying vec2 place;                     // east, north (m)

vec3 drawn_sky(vec3 d) {                // the drawn sky (sky.gdshader) at the horizon: its warm side, the sun's halo
	vec3 s = normalize(fog_sun.xyz);    // (as it, so the fog's far edge meets it at the same colour)
	float side = max(dot(normalize(d.xz + vec2(1.0e-5)), normalize(s.xz + vec2(1.0e-5))), 0.0);
	vec3 c = mix(horizon, vec3(1.0, 0.8, 0.6), 0.55 * low * pow(side, 3.0));
	float toward = max(dot(d, s), 0.0);
	return c + drawn_light * (0.08 * pow(toward, 6.0) + 0.35 * pow(toward, 120.0));
}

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
	float along = max(max(length(dFdx(place)), length(dFdy(place))), mpp);   // (a pixel's longer way on it, metres)
	vec3 swell = fog_swell(place, max(1.5 * along, 50.0));   // (Adrian, 11 Dec: "I'd like the fog to move": its
	swell.yz *= 0.6;                    // 640 m swells lit too, gently, and both broad ones faster: seen moving)   // (milky, no texture: only its broadest swells, 1.9 km,
	                                    // light it, gently; the finer ones still shape it, but unlit they don't show)
	float shape = 1.0 - smoothstep(300.0, 900.0, along);   // (its real shape lit: its field, which follows the land,
	if (shape > 0.0) {                  // rising in mounds over the ridges; its slope over 700 m, so its narrow
		const float SPAN = 350.0;        // valleys don't read as cracks when seen slantwise; faded where a pixel is
		vec2 slope = vec2(fog_base(place + vec2(SPAN, 0.0)) - fog_base(place - vec2(SPAN, 0.0)),   // too coarse)
				fog_base(place + vec2(0.0, SPAN)) - fog_base(place - vec2(0.0, SPAN))) / (2.0 * SPAN);
		swell.yz += 0.6 * shape * slope / (1.0 + 6.0 * length(slope));   // (its steepest flanks, seen edge on,
	}                                   // thin: held not much darker than the rest, or they read as cracks)
	vec3 c = fog_colour(place, swell, 3.0, along);
	vec3 mirror = normalize(world - eye) * vec3(1.0, -1.0, 1.0);   // (towards the sun, the sheen of its top: brighter,
	float sheen = pow(max(dot(mirror, fog_sun.xyz), 0.0), 10.0);    // more the lower the sun, as on a sea of fog)
	c = mix(c, vec3(1.0) * mix(vec3(1.0), day_light.rgb, 0.5), 0.45 * sheen * (1.0 - 0.6 * smoothstep(0.2, 0.6, fog_sun.y)));
	float edge = sqrt(2.0 * earth_r * max(eye.y - world.y, 10.0));   // (its horizon: far off it melts into the sky's
	vec3 ray = normalize(world - eye);
	vec3 sky = photo ? photo_glow(photo_sky(ray), ray) : drawn_sky(ray);   // (the photographed sky: its own colour
	ALBEDO = SHOWN(mix(c, sky, smoothstep(0.35, 0.6, dist / edge)));     // just past the edge; colour there, so no edge shows;
	                                    // late, its texture carried far out: 11 Dec; from 35%, 12 Dec: its own
	                                    // crests far off are its edge, often at 60% of the horizon's distance)
}
