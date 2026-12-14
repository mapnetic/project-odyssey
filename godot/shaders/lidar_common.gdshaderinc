// The LiDAR view's shared parts (cockpit.gd, lidar.gd): the surface's heights, the records of trees and buildings.
// The scene's places: x east, y north, z up; Godot's: x east, y up, z to the south. Near the eye the ground at 2 m
// (fine.gdshaderinc), what stands on it standing on that. And what the ground, the trees and the buildings all
// show alike: the sweep running out from the drone (lidar_pulse: the cockpit sets it), how things dim far off in
// the vivid style (depth_fade), and what the drone is about to hit, near it at its height (obstacle: amber, then red,
// as a terrain warning shows the ground ahead; set by drone_at, as it flies; none while it stands on the ground).

#define FINE_EDGE 2                         // (its ground: the whole surface, every 2nd corner: cockpit.gd STEP)
#include "res://shaders/fine.gdshaderinc"

global uniform float lidar_pulse;           // m: how far the sweep has run out from the drone (below 0: none)
global uniform vec4 drone_at;               // the drone flown (Godot's axes); w: 1 in the air, 0 on the ground
global uniform vec4 drone_way;              // its velocity (Godot's axes, m/s)

const vec2 OBSTACLE = vec2(25.0, 90.0);     // m from the drone: as near as this, red; from that far, amber

// the sweep at d m from the drone: 1 on its front, fading behind and ahead of it
float sweep_at(float d) {
	return lidar_pulse < 0.0 ? 0.0 : exp(-abs(d - lidar_pulse) / (25.0 + 0.015 * d));
}

// the vivid style's depth: how bright things are d m from the eye (brighter near, as before at 1 km, a third far
// off), so the nearer slope stands out from the one behind it
float depth_fade(float d) {
	return mix(0.35, 1.2, exp(-d / 4000.0));
}

// how much of an obstacle a place is to the drone: 0 far from it, or under it by more than below.x m; 1 close to it
// and at its height (below.y m under it) or over it. Hovering, all round it; the faster it goes, only ahead of it,
// and farther ahead (some 5 s of its way)
float obstacle(vec3 at, vec2 below) {
	if (drone_at.w < 0.5) {
		return 0.0;
	}
	vec3 to = at - drone_at.xyz;
	float d = length(to);
	float speed = length(drone_way.xyz);
	float ahead = speed > 0.1 ? dot(to, drone_way.xyz) / (max(d, 0.1) * speed) : 1.0;
	float way = mix(1.0, smoothstep(-0.1, 0.5, ahead), smoothstep(2.0, 10.0, speed));
	return (1.0 - smoothstep(max(OBSTACLE.x, 1.5 * speed), max(OBSTACLE.y, 5.0 * speed), d))
			* smoothstep(below.x, below.y, to.y) * way;
}

vec3 warning(float w) {                     // amber, red as it nears
	return mix(vec3(1.0, 0.70, 0.12), vec3(1.0, 0.16, 0.10), smoothstep(0.5, 0.9, w));
}

uniform sampler2D heights : filter_nearest, repeat_disable;   // the surface's corners (RF), rows from the north
uniform vec3 surface = vec3(0.0, 0.0, 40.0);                 // its first corner (x0 west, y1 north), its step (m)
uniform ivec2 surface_n = ivec2(2, 2);                        // its corners: east to west, north to south
uniform sampler2D records : filter_nearest, repeat_disable;  // RGBA8: a record's texels side by side, 4096 a row
uniform vec3 frame = vec3(0.0, 0.0, 0.5);                    // the records' places: from x0 east, from y1 south, unit
uniform int first = 0;                                        // the chunk's first record
uniform int count = 0;                                        // its records

const float RECORD_ROW = 4096.0;

// the surface's height at a place (east, north): between its four corners, as the drawn surface nearly is; under
// the fine mesh, the fine mesh's
float surface_at(vec2 p) {
	float fine = fine_near(p);
	if (fine > -1.0e4) {
		return fine;
	}
	vec2 g = vec2((p.x - surface.x) / surface.z, (surface.y - p.y) / surface.z);
	g = clamp(g, vec2(0.0), vec2(surface_n - ivec2(1)) - 0.001);
	ivec2 c = ivec2(floor(g));
	vec2 f = g - vec2(c);
	float a = texelFetch(heights, c, 0).r;
	float b = texelFetch(heights, c + ivec2(1, 0), 0).r;
	float d = texelFetch(heights, c + ivec2(0, 1), 0).r;
	float e = texelFetch(heights, c + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(d, e, f.x), f.y);
}

// the surface's normal at a corner (Godot's axes), from the corners round it; between its corners
vec3 corner_normal(ivec2 c) {
	c = clamp(c, ivec2(1), surface_n - ivec2(2));
	float he = texelFetch(heights, c + ivec2(1, 0), 0).r;
	float hw = texelFetch(heights, c - ivec2(1, 0), 0).r;
	float hs = texelFetch(heights, c + ivec2(0, 1), 0).r;    // (rows run south)
	float hn = texelFetch(heights, c - ivec2(0, 1), 0).r;
	return normalize(vec3(-(he - hw), 2.0 * surface.z, hn - hs));
}

vec3 surface_normal(vec2 p) {
	vec2 g = vec2((p.x - surface.x) / surface.z, (surface.y - p.y) / surface.z);
	g = clamp(g, vec2(0.0), vec2(surface_n - ivec2(1)) - 0.001);
	ivec2 c = ivec2(floor(g));
	vec2 f = g - vec2(c);
	return normalize(mix(mix(corner_normal(c), corner_normal(c + ivec2(1, 0)), f.x),
			mix(corner_normal(c + ivec2(0, 1)), corner_normal(c + ivec2(1, 1)), f.x), f.y));
}

// the k-th texel of record i (per texels a record) as its four bytes
ivec4 record(int i, int per, int k) {
	int each = int(RECORD_ROW) / per;
	ivec2 t = ivec2((i % each) * per + k, i / each);
	return ivec4(round(texelFetch(records, t, 0) * 255.0));
}

// a record's place (its first texel: two uint16, little end first) in the scene's frame
vec2 record_place(ivec4 b) {
	return vec2(frame.x + float(b.x + b.y * 256) * frame.z, frame.y - float(b.z + b.w * 256) * frame.z);
}

float hash01(int n) {
	uint x = uint(n) * 747796405u + 2891336453u;
	x = ((x >> ((x >> 28u) + 4u)) ^ x) * 277803737u;
	x = (x >> 22u) ^ x;
	return float(x) / 4294967295.0;
}
