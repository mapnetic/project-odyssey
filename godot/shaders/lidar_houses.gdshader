shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled;
// The buildings of a chunk as the LiDAR sees them: their edges, in lines (17 a building: the footprint on the
// ground, the walls' top, the corners, the ridge and the gables). Nothing is in the mesh but its vertices' count:
// vertex VERTEX_ID is corner (VERTEX_ID % 34) of building first + VERTEX_ID / 34, read from the records
// (lidar_houses.bin.gz: [x, y], [long side, short side] cm, [walls, roof's rise] cm, [direction, kind, shape]).
// Vivid (calm 0): amber on the dark. Calm (calm 1): a soft warm white, going into the ground's grey far off.

#include "res://shaders/lidar_common.gdshaderinc"

uniform vec2 reach = vec2(800.0, 2600.0);   // m: from here the buildings dim, to nothing there
uniform float calm = 0.0;                   // the style: 0 vivid, 1 calm
uniform vec3 fade_to = vec3(0.38, 0.42, 0.45);

varying vec3 colour;

// the segments' ends: (along the long side + 1) + 3 (across + 1) + 9 level (0 the ground, 1 the walls' top, 2 the ridge)
const int CORNER[34] = int[34](0, 2, 2, 8, 8, 6, 6, 0,          // the footprint, on the ground
		9, 11, 11, 17, 17, 15, 15, 9,                               // the walls' top
		0, 9, 2, 11, 8, 17, 6, 15,                                  // the corners
		21, 23,                                                     // the ridge
		9, 21, 15, 21, 11, 23, 17, 23);                             // the gables

float u16(int lo, int hi) {
	return float(lo + hi * 256);
}

void vertex() {
	int k = VERTEX_ID / 34;
	int j = VERTEX_ID - k * 34;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	int i = first + min(k, count - 1);
	vec2 p = record_place(record(i, 4, 0));
	ivec4 s = record(i, 4, 1);
	ivec4 w = record(i, 4, 2);
	ivec4 o = record(i, 4, 3);
	float half_l = 0.005 * u16(s.x, s.y);
	float half_b = 0.005 * u16(s.z, s.w);
	float wall = 0.01 * u16(w.x, w.y);
	float rise = 0.01 * u16(w.z, w.w);
	float ang = u16(o.x, o.y) / 65536.0 * 6.2831853;
	float z_mid = surface_at(p);
	float d = length(vec3(p.x, z_mid, -p.y) - cam);
	if (k >= count || d > reach.y || (j >= 24 && rise < 0.3)) {
		VERTEX = vec3(0.0, 0.0, 1.0e6);                     // behind the eye: not drawn
		colour = vec3(0.0);
	} else {
		int c = CORNER[j];
		int level = c / 9;
		float along = float(c % 3 - 1);
		float across = float((c / 3) % 3 - 1);
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 q = p + dir * along * half_l + vec2(-dir.y, dir.x) * across * half_b;
		float z = level == 0 ? surface_at(q) : z_mid + wall + (level == 2 ? rise : 0.0);
		VERTEX = (VIEW_MATRIX * vec4(q.x, z, -q.y, 1.0)).xyz;
		float far_k = smoothstep(reach.x, reach.y, d);
		if (calm > 0.5) {
			vec3 white = level == 0 ? vec3(0.72, 0.70, 0.66) : vec3(0.90, 0.87, 0.80);
			colour = mix(white, fade_to, 0.85 * far_k);
		} else {
			vec3 amber = level == 0 ? vec3(0.95, 0.55, 0.25) : vec3(1.0, 0.78, 0.42);
			colour = amber * mix(1.0, 0.18, far_k);
		}
	}
}

void fragment() {
	ALBEDO = colour;
}
