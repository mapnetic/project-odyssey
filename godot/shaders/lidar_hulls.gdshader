shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled, blend_add, depth_draw_never;
// What the quadcopter would hit among the trees, as white lines (Adrian, 9 Dec: "where the red obstacles appear,
// can we join the points with white vectors, from which the collidable surface results? ... but only where they
// start to turn red"): each tree's crown as the quadcopter meets it (trees.gd: a cone for a conifer, a dome for a
// broadleaf, a ball for a bush; its trunk under it), the shape its points lie on (lidar_trees.gdshader: they are
// inside it or on it): six lines from its top down its sides, three rings round it, a line up its trunk. The trees
// are those near the drone, nearest first (lidar.gd lists them: hull_ids); each line shown where the points turn
// from amber to red (obstacle() past 0.4), full by 0.8: they come in as the drone nears, ahead of it when it is fast.

#include "res://shaders/lidar_common.gdshaderinc"

uniform sampler2D hull_ids : filter_nearest, repeat_disable;  // RGBA8: a tree's record a texel (r, g, b: its index)
uniform int hull_count = 0;
uniform float calm = 0.0;

const int PER = 128;            // vertices a tree (lidar.gd's HULL_VERTICES): 61 lines; the rest not drawn
const int SIDES = 6;            // lines down its sides,
const int SIDE_STEPS = 4;       // each in so many pieces
const int RINGS = 3;            // rings round it,
const int RING_STEPS = 12;      // each in so many pieces

varying float shown;

// a place on a tree's crown, t from its top (0) to its lower edge (1): its height over the foot, how far out
vec2 profile(int kind, float h, float r, float t) {
	if (kind == 1) {                    // a cone, from its top to its rim at a quarter of its height
		return vec2(h - 0.75 * h * t, r * t);
	}
	if (kind == 2) {                    // a ball
		float c = 1.0 - 2.0 * t;
		return vec2(0.5 * h * (1.0 + c), r * sqrt(max(1.0 - c * c, 0.0)));
	}
	float a = min(0.38 * h, 1.2 * r);   // a dome over the crown, cut a little under its middle
	float c = 1.0 - 1.6 * t;
	return vec2(h - a + a * c, r * sqrt(max(1.0 - c * c, 0.0)));
}

float ring_t(int kind, int k) {         // the rings: down the cone to its rim; round the ball; round the dome's rim
	float s = float(k);
	return kind == 1 ? 0.4 + 0.3 * s : (kind == 2 ? 0.25 + 0.25 * s : (s == 0.0 ? 0.25 : (s == 1.0 ? 0.625 : 1.0)));
}

float under(int kind, float h, float r) {   // the crown's lowest (its trunk's top), over the foot
	return kind == 1 ? 0.25 * h : (kind == 2 ? 0.0 : h - 1.6 * min(0.38 * h, 1.2 * r));
}

void vertex() {
	int k = VERTEX_ID / PER;
	int j = VERTEX_ID - k * PER;
	int line = j / 2;
	int end = j - 2 * line;
	shown = 0.0;
	if (k >= hull_count || line > SIDES * SIDE_STEPS + RINGS * RING_STEPS) {
		VERTEX = vec3(0.0, 0.0, 1.0e6);  // behind the eye: not drawn
	} else {
		ivec4 n = ivec4(round(texelFetch(hull_ids, ivec2(k, 0), 0) * 255.0));
		int id = n.r + n.g * 256 + n.b * 65536;
		ivec4 b = record(id, 2, 1);
		vec2 p = record_place(record(id, 2, 0));
		float h = float(b.x) * 0.25;
		float r = float(b.y) * 0.05;
		int kind = b.z;
		vec3 foot = vec3(p.x, surface_at(p), -p.y);
		float turn = hash01(id) * TAU;
		vec2 at_r;                      // its height over the foot, how far out
		float angle = 0.0;
		if (line < SIDES * SIDE_STEPS) {
			int side = line / SIDE_STEPS;
			at_r = profile(kind, h, r, float(line - side * SIDE_STEPS + end) / float(SIDE_STEPS));
			angle = turn + float(side) * TAU / float(SIDES);
		} else if (line < SIDES * SIDE_STEPS + RINGS * RING_STEPS) {
			int q = line - SIDES * SIDE_STEPS;
			int ring = q / RING_STEPS;
			at_r = profile(kind, h, r, ring_t(kind, ring));
			angle = turn + float(q - ring * RING_STEPS + end) * TAU / float(RING_STEPS);
		} else {                        // its trunk
			at_r = vec2(end == 0 ? 0.0 : under(kind, h, r), 0.0);
		}
		vec3 at = foot + vec3(cos(angle) * at_r.y, at_r.x, sin(angle) * at_r.y);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		shown = smoothstep(0.4, 0.8, obstacle(at, vec2(-12.0, -2.0)));
	}
}

void fragment() {
	ALBEDO = vec3(0.92, 0.96, 1.0);
	ALPHA = shown * (calm > 0.5 ? 0.8 : 0.95);
}
