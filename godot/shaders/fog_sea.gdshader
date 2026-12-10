shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_disabled;   // (its depth written: its far part, dropping
                                                                   // with the curve, not drawn over its near)
// The sea of fog's top (cockpit.gd: the painted view's; Adrian, 10 Dec: "dense and white, like in the Blender
// render"; as painted-map's morning valley fog): a level surface round the eye, opaque at 0.03 a metre, its opacity
// the path through it to what lies under it (the depth drawn), so its edge follows the contour on the slopes and the
// ground shows through where it is thin; white where the sun is on it, grey-blue where the mountains keep the sun off
// it (fog_shade.gdshader, baked once; with the scene's sun 37 degrees up, a fringe on the ridges' far sides), its
// swells of a few metres at three sizes barely shading it (a noise from a hash: nothing repeats); dropping with the
// earth's curve beyond the scene as the land beyond does.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D shade : filter_linear, repeat_disable;           // fog_shade's: 1 where the sun is kept off it
uniform vec3 surface = vec3(0.0, 0.0, 40.0);                       // the shade's first corner (Godot x, north), step
uniform ivec2 surface_n = ivec2(2, 2);                             // its corners
uniform vec4 scene_box = vec4(-1.0e9, -1.0e9, 1.0e9, 1.0e9);       // the scene's flat land: west, south, east, north
uniform float earth_r = 7322988.0;
uniform float per_m = 0.03;                                        // its opacity a metre

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye3 = INV_VIEW_MATRIX[3].xyz;
	vec2 eye = vec2(eye3.x, -eye3.z);
	vec2 place = vec2(world.x, -world.z);
	vec2 d = place - eye;
	float dist = length(d);
	vec2 u = d / max(dist, 1.0);
	float flat_to = 0.0;                // (as land_far.gdshader: from where the scene's flat land ends this way)
	if (eye.x > scene_box.x && eye.x < scene_box.z && eye.y > scene_box.y && eye.y < scene_box.w) {
		float tx = u.x > 1.0e-6 ? (scene_box.z - eye.x) / u.x : (u.x < -1.0e-6 ? (scene_box.x - eye.x) / u.x : 1.0e9);
		float ty = u.y > 1.0e-6 ? (scene_box.w - eye.y) / u.y : (u.y < -1.0e-6 ? (scene_box.y - eye.y) / u.y : 1.0e9);
		flat_to = min(min(tx, ty), dist);
	}
	VERTEX.y -= (dist * dist - flat_to * flat_to) / (2.0 * earth_r);
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {                   // value noise, smooth, from a hash of its cells (no period)
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(c), hash(c + vec2(1.0, 0.0)), f.x), mix(hash(c + vec2(0.0, 1.0)), hash(c + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = world.xz;
	float mpp = length(fwidth(p));      // (metres a pixel: the finer swells fade where they would shimmer)
	float swell = 0.0;
	float sum = 0.0;
	for (int k = 0; k < 3; k++) {
		float size = 1600.0 / pow(3.0, float(k));
		float a = (1.0 - smoothstep(size * 0.08, size * 0.3, mpp)) * pow(0.6, float(k));
		swell += (noise(p / size + float(k) * 17.3) - 0.5) * a;
		sum += pow(0.6, float(k));
	}
	swell /= sum;
	vec2 g = vec2((p.x - surface.x) / surface.z, (surface.y + p.y) / surface.z) + 0.5;
	float dark = texture(shade, g / vec2(surface_n)).r;
	vec3 lit = vec3(0.96, 0.96, 0.95) * (1.0 + 0.06 * swell);
	vec3 hollow = vec3(0.70, 0.76, 0.85);
	ALBEDO = mix(lit, hollow * (1.0 + 0.04 * swell), dark);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
	float path = d >= 1.0 ? 1.0e6 : length(v.xyz / v.w) - length(VERTEX);
	ALPHA = max(1.0 - exp(-per_m * max(path, 0.0)), smoothstep(15000.0, 40000.0, length(VERTEX)));   // (far off the
}                                       // depth is too coarse for its edge: it is opaque there, the peaks still over it)
