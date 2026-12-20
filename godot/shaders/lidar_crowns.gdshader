shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled;
#include "res://shaders/shown.gdshaderinc"
// BOT-1's trees filled (Adrian, 18 Dec 2026: "strictly for the biped bot's view: make the trees' crowns opaque...
// like the houses, fill the gaps between the lines... let's see how it looks"): the same trees as its white lines
// (lidar.gd's hull_ids), each crown's points (lidar_common's tree_point, where its green points are) joined into
// triangles across its web: neighbours round the spiral 3 and 5 on, and 2 on a cone or 8 on a dome or a ball, so
// each pair of neighbours with their sum (a, a + p, a + p + q) is a face. Solid and shaded as the calm houses are
// (lit from the north-west), a little inside the lines so they lie on it; what is behind a crown is hidden by it.
// Fading into the ground's grey towards its reach, none past it.

#include "res://shaders/lidar_common.gdshaderinc"

uniform sampler2D hull_ids : filter_nearest, repeat_disable;
uniform int hull_count = 0;
uniform bool by_chunk = false;        // a chunk's trees, all of them (lidar.gd's chunks: BOT-1's view, far off too)
uniform vec4 walker = vec4(0.0);      // lidar_hulls' walker: BOT-1's eye (Godot's), w its reach
uniform vec3 fade_to = vec3(0.38, 0.42, 0.45);

const int TRIS = 30;                  // faces a tree at most (a cone's: 2 x (20 - 5); a dome's: 2 x (20 - 8))
const int PER = 90;                   // vertices a tree (lidar.gd's CROWN_VERTICES)
const int CROWN = TREE_CROWN;
const float INSET = 0.96;             // the faces drawn so far in from the crown's middle (the lines on them)


void vertex() {
	int k = VERTEX_ID / PER;
	int j = VERTEX_ID - k * PER;
	int tri = j / 3;
	int corner = j - tri * 3;
	VERTEX = vec3(0.0, 0.0, 1.0e6);
	if ((by_chunk ? k < count : k < hull_count) && walker.w > 0.0) {
		int id = first + k;
		if (!by_chunk) {
			ivec4 n = ivec4(round(texelFetch(hull_ids, ivec2(k, 0), 0) * 255.0));
			id = n.r + n.g * 256 + n.b * 65536;
		}
		ivec4 b = record(id, 2, 1);
		vec2 p = record_place(record(id, 2, 0));
		float h = float(b.x) * 0.25;
		float r = float(b.y) * 0.05;
		int kind = b.z;
		int s1 = kind == 1 ? 2 : 3;
		int s2 = kind == 1 ? 3 : 5;
		int whole = s1 + s2;
		int half_n = CROWN - whole;
		if (tri < 2 * half_n) {
			int a = tri < half_n ? tri : tri - half_n;
			int mid_i = tri < half_n ? a + s1 : a + s2;
			vec3 foot = vec3(p.x, surface_at(p), -p.y);
			float base = crown_base(id, h, kind);
			vec3 mid = foot + vec3(0.0, kind == 1 ? base + 0.4 * (h - base) : 0.5 * (h + base), 0.0);
			vec3 c0 = tree_point(id, a, foot, h, r, kind);
			vec3 c1 = tree_point(id, mid_i, foot, h, r, kind);
			vec3 c2 = tree_point(id, a + whole, foot, h, r, kind);
			vec3 at = corner == 0 ? c0 : (corner == 1 ? c1 : c2);
			at = mid + (at - mid) * INSET;
			if (length(foot.xz - walker.xz) < walker.w) {
				VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			}
		}
	}
}

void fragment() {   // (shaded by its face, worked out here: no values passed on from the corners, which came
					// out wrong on faces reaching behind the eye)
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 nrm = normalize((INV_VIEW_MATRIX * vec4(cross(dFdx(VERTEX), dFdy(VERTEX)), 0.0)).xyz);
	vec3 from_nw = normalize(vec3(-0.55, 0.75, -0.55));
	float lit = 0.72 + 0.4 * abs(dot(nrm, from_nw));
	float far_k = smoothstep(0.6 * walker.w, walker.w, length(world.xz - walker.xz));
	vec3 col = vec3(0.40, 0.47, 0.39) * lit;     // a muted green-grey, shaded
	float warn = obstacle(world, vec2(-12.0, -2.0));   // (what the quadcopter is about to hit: amber, red)
	col = mix(col, warning(warn) * 0.7 * lit, 0.55 * smoothstep(0.3, 0.8, warn));
	ALBEDO = SHOWN(mix(col, fade_to, 0.9 * far_k));
}
