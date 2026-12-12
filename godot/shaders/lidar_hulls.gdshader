shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled, blend_add, depth_draw_never;
#include "res://shaders/shown.gdshaderinc"
// What the quadcopter would hit among the trees, as white lines (Adrian, 9 Dec: "where the red obstacles appear,
// can we join the points with white vectors ... but only where they start to turn red"): each tree's own points
// joined, each to its nearest round the spiral they are laid on (3 and 5 on, and 2 on a cone or 8 on a dome or a
// ball: lidar_trees.gdshader's places, the lines ending on the points), a web as uneven as its points, on the side
// of it towards the drone only (what a sensor sees of it). Not the shapes the quadcopter meets drawn (trees.gd: a
// cone, a dome, a ball round the trunk; its points inside them or on them): drawn whole, so simple a shape made the
// trees look unreal (Adrian: "such simple shapes come out that the game doesn't look real any more"). The trees are
// those near the drone, nearest first (lidar.gd lists them: hull_ids); each line shown where the points turn from
// amber to red (obstacle() past 0.4), full by 0.8: they come in as the drone nears, ahead of it when it is fast.
// Its trunk (a conifer's, a broadleaf's; a bush has none) as four lines up from the ground to the crown, round it
// as wide as the trunk the quadcopter meets (trees.gd's TRUNK), turned as the tree is, all four drawn (Adrian, 10
// Dec: "I'd like the trunk joined by white lines too ... four lines, so it is spatial, not just one line joining the
// points": its two points lie on its axis); shown whole where the trunk at the drone's height turns red.

#include "res://shaders/lidar_common.gdshaderinc"

uniform sampler2D hull_ids : filter_nearest, repeat_disable;  // RGBA8: a tree's record a texel (r, g, b: its index)
uniform int hull_count = 0;
uniform float calm = 0.0;

const int PER = 108;            // vertices a tree (lidar.gd's HULL_VERTICES): 50 lines of its crown, 4 of its trunk
const int WEB = 50;             // the crown's lines
const float TRUNK = 0.25;       // m: the trunk's radius (trees.gd's TRUNK)
const int CROWN = 20;           // its crown's points (lidar_trees.gdshader's per_tree 22, less its two on the trunk)
const float GOLDEN = 2.39996323;

varying float shown;

// a tree's j-th point, as lidar_trees.gdshader lays it (the same: the line ends on the point)
vec3 tree_point(int id, int j, vec3 foot, float h, float r, int kind) {
	float turn = hash01(id) * TAU + float(j) * GOLDEN;
	float jit = 0.82 + 0.18 * hash01(id * 31 + j);
	float up;
	float out_r;
	if (j < 2) {
		up = h * (0.06 + 0.12 * float(j));
		out_r = 0.0;
	} else {
		float q = (float(j - 2) + 0.5) / float(CROWN);
		if (kind == 1) {
			float s = sqrt(q);
			up = h - s * 0.75 * h;
			out_r = r * s * jit;
		} else if (kind == 2) {
			float c = 1.0 - 2.0 * q;
			up = 0.5 * h * (1.0 + c);
			out_r = r * sqrt(max(1.0 - c * c, 0.0)) * jit;
		} else {
			float c = 1.0 - 1.6 * q;
			float half_h = min(0.38 * h, 1.2 * r);
			up = h - half_h + half_h * c;
			out_r = r * sqrt(max(1.0 - c * c, 0.0)) * jit;
		}
	}
	return foot + vec3(cos(turn) * out_r, up, sin(turn) * out_r);
}

void vertex() {
	int k = VERTEX_ID / PER;
	int j = VERTEX_ID - k * PER;
	int line = j / 2;
	int end = j - 2 * line;
	shown = 0.0;
	VERTEX = vec3(0.0, 0.0, 1.0e6);     // behind the eye: not drawn
	if (k < hull_count) {
		ivec4 n = ivec4(round(texelFetch(hull_ids, ivec2(k, 0), 0) * 255.0));
		int id = n.r + n.g * 256 + n.b * 65536;
		ivec4 b = record(id, 2, 1);
		vec2 p = record_place(record(id, 2, 0));
		float h = float(b.x) * 0.25;
		float r = float(b.y) * 0.05;
		int kind = b.z;
		// each crown point to its nearest round the spiral: 3 and 5 on (and 2 on a cone, 8 on a dome or a ball)
		int third = kind == 1 ? 2 : 8;
		int a = -1;
		int step = 0;
		if (line < CROWN - 3) { a = line; step = 3; }
		else if (line < 2 * CROWN - 8) { a = line - (CROWN - 3); step = 5; }
		else if (line < 3 * CROWN - 8 - third) { a = line - (2 * CROWN - 8); step = third; }
		if (line >= WEB && kind != 2) {    // the trunk: four lines up from the ground to the crown's lowest
			vec3 foot = vec3(p.x, surface_at(p), -p.y);
			float under = kind == 1 ? 0.25 * h : h - 1.6 * min(0.38 * h, 1.2 * r);
			float turn = hash01(id * 7 + 3) * TAU + float(line - WEB) * PI * 0.5;
			vec3 round_it = vec3(cos(turn) * TRUNK, 0.0, sin(turn) * TRUNK);
			vec3 at = foot + round_it + vec3(0.0, float(end) * under, 0.0);
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			vec3 level = foot + round_it + vec3(0.0, clamp(drone_at.y - foot.y, 0.0, under), 0.0);
			shown = smoothstep(0.4, 0.8, obstacle(level, vec2(-12.0, -2.0)));   // (the trunk at the drone's height)
		} else if (a >= 0) {
			vec3 foot = vec3(p.x, surface_at(p), -p.y);
			vec3 at = tree_point(id, 2 + a + end * step, foot, h, r, kind);
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			vec3 mid = foot + vec3(0.0, kind == 1 ? 0.55 * h : (kind == 2 ? 0.5 * h : h - min(0.38 * h, 1.2 * r)), 0.0);
			float facing = dot(normalize(at - mid), normalize(drone_at.xyz - mid));    // the side towards the drone
			shown = smoothstep(0.4, 0.8, obstacle(at, vec2(-12.0, -2.0))) * smoothstep(-0.2, 0.5, facing);
		}
	}
}

void fragment() {
	ALBEDO = SHOWN(vec3(0.92, 0.96, 1.0));
	ALPHA = shown * (calm > 0.5 ? 0.7 : 0.8);
}
