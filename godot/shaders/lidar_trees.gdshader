shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled;
#include "res://shaders/shown.gdshaderinc"
// The trees of a chunk as the LiDAR sees them: each a cloud of points on its crown (a cone for a conifer, a dome for
// a broadleaf, a ball for a bush) and a few down its trunk. Nothing is in the mesh but its vertices' count: the
// vertex VERTEX_ID is point (VERTEX_ID % per_tree) of tree first + VERTEX_ID / per_tree, read from the records
// (lidar_trees.bin.gz: [x, y] uint16, h, r, kind, species). A chunk's trees are in a random order: far off only the
// first of them are drawn (a share that falls with the distance), with fewer points each, dimmer. Each point round,
// brighter in its middle (as a laser's return looks, not a square pixel); the sweep lights them as it passes; near
// the drone and at its height (lidar_common's obstacle) amber, then red, and larger.
// Vivid (calm 0): bright greens on the dark, dimmer far off. Calm (calm 1): muted sage, going into the ground's grey
// far off.

#include "res://shaders/lidar_common.gdshaderinc"

uniform int per_tree = 22;
uniform vec2 reach = vec2(1100.0, 2000.0);   // m: from here the trees thin out and dim, to nothing there
uniform float point_px = 2.0;               // a point's size near (px), as the view's resolution asks
uniform float calm = 0.0;                   // the style: 0 vivid, 1 calm
uniform vec3 fade_to = vec3(0.38, 0.42, 0.45);   // calm: far off, the trees go into this (about the ground's grey)

varying vec3 colour;

const float GOLDEN = 2.39996323;

void vertex() {
	int k = VERTEX_ID / per_tree;
	int j = VERTEX_ID - k * per_tree;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	ivec4 a = record(first + min(k, count - 1), 2, 0);
	ivec4 b = record(first + min(k, count - 1), 2, 1);
	vec2 p = record_place(a);
	float h = float(b.x) * 0.25;
	float r = float(b.y) * 0.05;
	int kind = b.z;
	vec3 foot = vec3(p.x, surface_at(p), -p.y);
	float d = length(foot + vec3(0.0, 0.5 * h, 0.0) - cam);
	float far_k = smoothstep(0.5 * reach.x, reach.y, d);
	float share = 1.0 - 0.8 * far_k;                        // the first trees of the chunk: a fair share of them
	float points = mix(float(per_tree), 6.0, smoothstep(150.0, reach.y, d));
	float rank = (float(k) + 0.5) / float(max(count, 1));
	if (k >= count || d > reach.y || rank > share || float(j) >= points) {
		VERTEX = vec3(0.0, 0.0, 1.0e6);                     // behind the eye: not drawn
		POINT_SIZE = 1.0;
		colour = vec3(0.0);
	} else {
		float turn = hash01(first + k) * 6.2831853 + float(j) * GOLDEN;
		float jit = 0.82 + 0.18 * hash01((first + k) * 31 + j);
		float up;                                           // the point's height over the foot
		float out_r;                                        // and how far out from the trunk
		if (j < 2) {                                        // the trunk
			up = h * (0.06 + 0.12 * float(j));
			out_r = 0.0;
		} else {
			float q = (float(j - 2) + 0.5) / float(per_tree - 2);
			if (kind == 1) {                                // a conifer: a cone from a quarter of its height up
				float s = sqrt(q);
				up = h - s * 0.75 * h;
				out_r = r * s * jit;
			} else if (kind == 2) {                         // a bush: a ball
				float c = 1.0 - 2.0 * q;
				up = 0.5 * h * (1.0 + c);
				out_r = r * sqrt(max(1.0 - c * c, 0.0)) * jit;
			} else {                                        // a broadleaf: a dome over its crown, a little under it
				float c = 1.0 - 1.6 * q;
				float half_h = min(0.38 * h, 1.2 * r);
				up = h - half_h + half_h * c;
				out_r = r * sqrt(max(1.0 - c * c, 0.0)) * jit;
			}
		}
		vec3 at = foot + vec3(cos(turn) * out_r, up, sin(turn) * out_r);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		float ob = obstacle(at, vec2(-12.0, -2.0));
		POINT_SIZE = clamp(point_px * 320.0 / d, 1.0, point_px * 2.2) * (1.0 + 0.6 * ob);
		float lit = clamp(up / max(h, 0.1), 0.0, 1.0);     // brighter up the crown
		float sweep = sweep_at(length(at - drone_at.xyz));
		if (calm > 0.5) {
			vec3 sage = kind == 1 ? vec3(0.52, 0.66, 0.60) : (kind == 2 ? vec3(0.74, 0.74, 0.58) : vec3(0.64, 0.74, 0.57));
			colour = mix(sage * mix(0.62, 1.0, lit), fade_to, 0.8 * far_k) * (1.0 + 0.35 * sweep);
		} else {
			vec3 green = kind == 1 ? vec3(0.22, 0.95, 0.62) : (kind == 2 ? vec3(0.78, 0.92, 0.38) : vec3(0.52, 1.0, 0.36));
			colour = green * mix(0.38, 1.0, lit) * mix(1.0, 0.3, far_k) * depth_fade(d) * (1.0 + 1.4 * sweep);
		}
		colour = mix(colour, warning(ob), 0.9 * ob);
	}
}

void fragment() {
	vec2 c = POINT_COORD * 2.0 - 1.0;                       // (round: a pixel or two, square all the same)
	float r2 = dot(c, c);
	if (r2 > 1.0) {
		discard;
	}
	ALBEDO = SHOWN(colour * mix(1.2, 0.6, r2));
}
