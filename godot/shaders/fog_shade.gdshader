shader_type canvas_item;
// Where the mountains keep the sun off the sea of fog's top (fog_sea.gdshader; baked once, cockpit.gd): for each
// corner of the scene's surface, the fog's top there looked at toward the sun over the ground (lidar.gd's heights),
// a ray out to 12 km; 1 where the ground stands over it (softened over a few tens of metres), 0.7 where its own top
// does (its mounds over the ridges: Adrian, 11 Dec, "no shadows, the crests of cloud over the peaks don't show"),
// 0 in the sun. Baked again whenever the sun moves (cockpit.gd's set_hour).

#include "res://shaders/fog_top.gdshaderinc"

uniform sampler2D heights : filter_nearest, repeat_disable;        // the scene's surface (RF), rows from the north
uniform ivec2 surface_n = ivec2(2, 2);
uniform float step_m = 40.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);                         // towards the sun (Godot's frame)

float ground(vec2 g) {                  // between its corners (grid units); far below beyond them
	if (any(lessThan(g, vec2(0.0))) || any(greaterThan(g, vec2(surface_n - ivec2(1))))) {
		return -1.0e4;
	}
	g = min(g, vec2(surface_n - ivec2(1)) - 0.001);
	ivec2 c = ivec2(floor(g));
	vec2 f = g - vec2(c);
	return mix(mix(texelFetch(heights, c, 0).r, texelFetch(heights, c + ivec2(1, 0), 0).r, f.x),
			mix(texelFetch(heights, c + ivec2(0, 1), 0).r, texelFetch(heights, c + ivec2(1, 1), 0).r, f.x), f.y);
}

void fragment() {
	vec2 g0 = floor(UV * vec2(surface_n));
	vec2 flat_dir = normalize(vec2(to_sun.x, -to_sun.z) + vec2(1.0e-5));   // (east, north: in the grid, north is -row)
	vec2 way = vec2(flat_dir.x, -flat_dir.y);
	float rise = to_sun.y / max(length(to_sun.xz), 1.0e-4);
	float top = fog_base(vec2(fog_shade_at.x + g0.x * step_m, fog_shade_at.y - g0.y * step_m));   // (its top here)
	float dark = 0.0;
	float t = 20.0;
	vec2 here = vec2(fog_shade_at.x + g0.x * step_m, fog_shade_at.y - g0.y * step_m);
	for (int i = 0; i < 48; i++) {
		float ray = top + t * rise;
		float land = ground(g0 + way * t / step_m);
		float fog = fog_base(here + flat_dir * t);   // (its top there: land under it, in it, keeps no sun off)
		dark = max(dark, smoothstep(-15.0, 25.0, min(land - ray, land - fog)));
		if (t > 150.0) {                // (its own mounds too: their shade on it beyond them, lighter, softer)
			dark = max(dark, 0.7 * smoothstep(-20.0, 60.0, fog - ray));
		}
		t *= 1.11;
		if (t > 12000.0) {
			break;
		}
	}
	COLOR = vec4(vec3(dark), 1.0);
}
