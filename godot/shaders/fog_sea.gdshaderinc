// The sea of fog's top (cockpit.gd: the painted view's; Adrian, 10 Dec: "a sea of fog in the area ... reaching
// about up to the mountains' tops, only a little of the tops seen"): billows of a noise at three sizes (some 3 km,
// 800 m and 200 m), the side of each towards the sun brighter, the other side a cool grey.

uniform sampler2D billows : filter_linear_mipmap, repeat_enable;   // a seamless noise (FastNoiseLite's)
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);                         // towards the sun (Godot's frame)
uniform float seed = 0.0;                                          // each layer its own billows
uniform sampler2D heights : filter_nearest, repeat_disable;        // the scene's surface (RF; lidar.gd's), rows
uniform vec3 surface = vec3(0.0, 0.0, 40.0);                       // from the north: its first corner, its step,
uniform ivec2 surface_n = ivec2(2, 2);                             // its corners (beyond it: low land)

varying vec3 world;

float billow(vec2 p) {
	return texture(billows, p / 3100.0 + seed).r * 0.55 + texture(billows, p / 830.0 - seed * 1.7).r * 0.3
			+ texture(billows, p / 210.0 + seed * 0.6).r * 0.15;
}

// the scene's surface under a place (Godot's x, z): between its corners; far below the fog beyond the scene
float ground_under(vec2 p) {
	vec2 g = vec2((p.x - surface.x) / surface.z, (surface.y + p.y) / surface.z);
	if (any(lessThan(g, vec2(0.0))) || any(greaterThan(g, vec2(surface_n - ivec2(1))))) {
		return -1.0e4;
	}
	g = min(g, vec2(surface_n - ivec2(1)) - 0.001);
	ivec2 c = ivec2(floor(g));
	vec2 f = g - vec2(c);
	return mix(mix(texelFetch(heights, c, 0).r, texelFetch(heights, c + ivec2(1, 0), 0).r, f.x),
			mix(texelFetch(heights, c + ivec2(0, 1), 0).r, texelFetch(heights, c + ivec2(1, 1), 0).r, f.x), f.y);
}

vec3 fog_colour(vec2 p, out float n) {
	n = billow(p);
	vec2 s = normalize(to_sun.xz + vec2(1.0e-4)) * 60.0;
	float lit = clamp(0.62 + 3.2 * (n - billow(p - s)), 0.0, 1.0);
	lit *= mix(0.8, 1.0, clamp(to_sun.y * 2.0, 0.0, 1.0));
	return mix(vec3(0.62, 0.67, 0.75), vec3(0.97, 0.97, 0.95), lit);
}
