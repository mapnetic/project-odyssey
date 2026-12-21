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

// A tree's shape, the same for its points (lidar_trees.gdshader), its white lines (lidar_hulls.gdshader) and what the
// quadcopter meets (trees.gd outside(), crown_base(): the same numbers). Each tree a little its own (Adrian, 18 Dec
// 2026: "the trees look much the same... and the trunks are rather high"): its crown's lowest from its own hash (a
// conifer's cone from 12 to 40% of its height up, a broadleaf's crown, a whole ellipsoid, from 28 to 50%; a bush a
// ball from the ground); a conifer's crown in tiers of branches, a broadleaf's and a bush's in lobes, inside the shape.
// Its points: TREE_CROWN on the crown from its top down (far off only the first of them: its top), then TREE_TRUNK up
// its trunk to the crown (a bush: on its crown too).
const int TREE_CROWN = 20;
const int TREE_TRUNK = 4;

float crown_base(int id, float h, int kind) {   // m over the foot
	float u = hash01(id * 13 + 5);
	return kind == 1 ? h * (0.12 + 0.28 * u) : (kind == 2 ? 0.0 : h * (0.28 + 0.22 * u));
}

// The wind in the trees (Adrian, 20 Dec 2026: "the points and lines that make the vegetation move a little, a gentle
// movement... more dynamic"): each tree swaying from its foot, more the higher up it, as gusts pass over the land
// from the west-south-west (stronger and weaker in long waves), each its own a little (its own time); its crown's
// points flutter besides, a few centimetres. Only seen: the trees the drone may hit are where they stand
// (trees.gd), some 2 per cent of the height off at the top in a gust.
global uniform float lidar_wind;                      // 1: the wind on (BOT-1's view), 0: still (the quadcopter's)
const float WIND_SWAY = 0.012;                        // of the tree's height, at its top
vec3 wind(int id, int j, vec3 foot, float up, float h) {
	if (lidar_wind <= 0.0) {
		return vec3(0.0);
	}
	float k = clamp(up / max(h, 1.0), 0.0, 1.0);
	k *= k;
	vec3 dir = normalize(vec3(0.85, 0.0, -0.53));
	float gust = 0.55 + 0.45 * sin(dot(foot.xz, dir.xz) * 0.035 - TIME * 0.9);
	float own = hash01(id * 7 + 3) * 6.2831853;
	float sway = (0.6 + sin(TIME * (1.1 + 0.4 * hash01(id)) + own)) * gust;
	vec3 flutter = vec3(sin(TIME * 4.3 + float(j) * 1.7 + own), 0.0, cos(TIME * 3.7 + float(j) * 2.3 + own));
	return (dir * (WIND_SWAY * h * k * sway) + flutter * (0.05 * k * gust)) * lidar_wind;
}


vec3 tree_point(int id, int j, vec3 foot, float h, float r, int kind) {
	float turn = hash01(id) * 6.2831853 + float(j) * 2.39996323;
	float jit = 0.82 + 0.18 * hash01(id * 31 + j);
	float base = crown_base(id, h, kind);
	float up;
	float out_r;
	if (j >= TREE_CROWN && kind != 2) {             // the trunk, up to the crown
		up = base * (0.08 + 0.28 * float(j - TREE_CROWN));
		out_r = 0.0;
	} else {
		float q = (float(j % TREE_CROWN) + 0.5) / float(TREE_CROWN);
		if (j >= TREE_CROWN) {                      // (a bush: its last points between the others)
			q = (float(j - TREE_CROWN) + 0.25) / float(TREE_TRUNK);
		}
		if (kind == 1) {                            // a cone, in tiers: each a little wider at its foot
			float s = sqrt(q);
			float tiers = 4.0 + floor(4.0 * hash01(id * 17 + 1));
			up = h - s * (h - base);
			out_r = r * s * jit * (0.62 + 0.38 * fract(s * tiers + 0.15));
		} else {                                    // an ellipsoid from base to h (a bush: from the ground)
			float c = 1.0 - 1.9 * q;
			float half_h = 0.5 * (h - base);
			up = base + half_h * (1.0 + c);
			float lobes = 0.74 + 0.26 * (0.5 + 0.5 * sin(3.0 * turn + 6.2831853 * hash01(id * 19 + 7)));
			out_r = r * sqrt(max(1.0 - c * c, 0.0)) * jit * lobes;
		}
	}
	return foot + vec3(cos(turn) * out_r, up, sin(turn) * out_r) + wind(id, j, foot, up, h);
}
