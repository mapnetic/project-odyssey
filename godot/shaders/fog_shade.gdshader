shader_type canvas_item;
// Where the mountains keep the sun off the sea of fog's top (fog_sea.gdshader; baked once, cockpit.gd): for each
// corner of the scene's surface, the fog's top there looked at toward the sun over the ground (lidar.gd's heights),
// a ray out to 12 km; 1 where the ground stands over it (softened over a few tens of metres), 0 in the sun.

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
	for (int i = 0; i < 48; i++) {
		float over = ground(g0 + way * t / step_m) - (top + t * rise);
		dark = max(dark, smoothstep(-15.0, 25.0, over));
		t *= 1.11;
		if (t > 12000.0) {
			break;
		}
	}
	COLOR = vec4(vec3(dark), 1.0);
}
