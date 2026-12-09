// The LiDAR view's shared parts (cockpit.gd, lidar.gd): the surface's heights, the records of trees and buildings.
// The scene's places: x east, y north, z up; Godot's: x east, y up, z to the south. Near the eye the ground at 2 m
// (fine.gdshaderinc), what stands on it standing on that.

#include "res://shaders/fine.gdshaderinc"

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
