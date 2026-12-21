shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled, blend_add, depth_draw_never;
#include "res://shaders/shown.gdshaderinc"
// What the quadcopter would hit among the trees, as lines (white at first, now pale green) (Adrian, 9 Dec: "where the red obstacles appear,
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
uniform bool by_chunk = false;  // BOT-1's and the quadcopter's: a chunk's trees, all of them (lidar.gd's chunks), not the listed ones
uniform vec4 walker = vec4(0.0);  // BOT-1 walked or the quadcopter flown (w > 0): its eye (Godot's), and w how far its trees' lines are seen
								  // (all of them round it, fading out there: not only those it would hit)

const int PER = 108;            // vertices a tree (lidar.gd's HULL_VERTICES): 50 lines of its crown, 4 of its trunk
const int WEB = 50;             // the crown's lines
const float TRUNK = 0.25;       // m: the trunk's radius (trees.gd's TRUNK)
const int CROWN = TREE_CROWN;   // its crown's points (lidar_common)

varying float shown;
varying float warn;             // how much of an obstacle it is to the one flown (lidar_common's obstacle)
const vec3 LINE = vec3(0.70, 0.90, 0.58);   // the lines: a pale mint green over the crowns' muted one (Adrian, 20 Dec
											// 2026: "I don't like that the lines are white and the fill green... the
											// lines greenish too, but another shade than the fill"); amber, red where
											// the one flown is about to hit them

void vertex() {
	int k = VERTEX_ID / PER;
	int j = VERTEX_ID - k * PER;
	int line = j / 2;
	int end = j - 2 * line;
	shown = 0.0;
	warn = 0.0;
	VERTEX = vec3(0.0, 0.0, 1.0e6);     // behind the eye: not drawn
	if (by_chunk ? k < count : k < hull_count) {
		int id = first + k;           // (by chunk: its trees; else the listed ones)
		if (!by_chunk) {
			ivec4 n = ivec4(round(texelFetch(hull_ids, ivec2(k, 0), 0) * 255.0));
			id = n.r + n.g * 256 + n.b * 65536;
		}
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
			float under = crown_base(id, h, kind);
			float turn = hash01(id * 7 + 3) * TAU + float(line - WEB) * PI * 0.5;
			vec3 round_it = vec3(cos(turn) * TRUNK, 0.0, sin(turn) * TRUNK);
			vec3 at = foot + round_it + vec3(0.0, float(end) * under, 0.0);
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			vec3 level = foot + round_it + vec3(0.0, clamp(drone_at.y - foot.y, 0.0, under), 0.0);
			warn = obstacle(level, vec2(-12.0, -2.0));
			shown = smoothstep(0.4, 0.8, warn);   // (the trunk at the drone's height)
			if (walker.w > 0.0) {
				shown = 1.0 - smoothstep(0.7 * walker.w, walker.w, length(foot.xz - walker.xz));
			}
		} else if (a >= 0) {
			vec3 foot = vec3(p.x, surface_at(p), -p.y);
			vec3 at = tree_point(id, a + end * step, foot, h, r, kind);
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
			float base = crown_base(id, h, kind);
			vec3 mid = foot + vec3(0.0, kind == 1 ? base + 0.4 * (h - base) : 0.5 * (h + base), 0.0);
			float facing = dot(normalize(at - mid), normalize(drone_at.xyz - mid));    // the side towards the drone
			warn = obstacle(at, vec2(-12.0, -2.0));
			shown = smoothstep(0.4, 0.8, warn) * smoothstep(-0.2, 0.5, facing);
			if (walker.w > 0.0) {
				float f = dot(normalize(at - mid), normalize(walker.xyz - mid));
				shown = (1.0 - smoothstep(0.7 * walker.w, walker.w, length(at.xz - walker.xz))) * smoothstep(-0.2, 0.5, f);
			}
		}
	}
}

void fragment() {
	if (walker.w > 0.0) {             // BOT-1's: mint, turning amber and red
		ALBEDO = SHOWN(mix(LINE, warning(warn), 0.9 * smoothstep(0.2, 0.6, warn)));
	} else {                          // the quadcopter's: white, as they were (Adrian, 21 Dec 2026: "make them as they were")
		ALBEDO = SHOWN(vec3(0.92, 0.96, 1.0));
	}
	ALPHA = shown * (calm > 0.5 ? 0.7 : 0.8);
}
