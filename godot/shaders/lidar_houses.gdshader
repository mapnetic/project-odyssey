shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, fog_disabled;
#include "res://shaders/shown.gdshaderinc"
// The buildings of a chunk as the LiDAR sees them: solid (Adrian, 9 Dec: "from polygons... how the LiDAR reflects
// off them... and you cannot see into them; the doors and the windows seen"): four walls and the roof (gabled,
// hipped, half-hipped, a pyramid, flat: its shape from the record), each face as bright as the beam meets it
// straight on (a LiDAR's return: strongest facing the sensor, faint at a graze). On the walls the windows (glass
// gives the beam almost nothing back: dark, in a frame) and the door, by painted-map's rules for its houses: a
// window every 3.2 m along a wall, one row a floor (2.8 m), the door on the ground floor of the long wall facing
// south, a barn's gate, a church's door in its west (or east) end; the edges a little marked.
// Nothing is in the mesh but its vertices' count: vertex VERTEX_ID is corner (VERTEX_ID % 42) of building
// first + VERTEX_ID / 42, read from the records (lidar_houses.bin.gz: [x, y], [long side, short side] cm, [walls,
// roof's rise] cm, [direction, kind, shape]).
// Vivid (calm 0): amber on the dark, a grain of points, dimmer far off. Calm (calm 1): a soft warm white, shaded as
// the calm ground is, going into the ground's grey far off. The sweep lights them as it passes; near the drone and
// at its height (lidar_common's obstacle) amber, then red.

#include "res://shaders/lidar_common.gdshaderinc"

uniform vec2 reach = vec2(800.0, 2600.0);   // m: from here the buildings dim, to nothing there
uniform float calm = 0.0;                   // the style: 0 vivid, 1 calm
uniform vec3 fade_to = vec3(0.38, 0.42, 0.45);

const int HOUSE = 0;                        // the kinds (painted-map's village.py)
const int LARGE = 1;
const int CHURCH_EAST = 2;
const int CHURCH_WEST = 3;
const int RUIN = 4;
const int HUT = 5;
const int GABLE = 0;                        // the roofs' shapes
const int HIP = 1;
const int HALF_HIP = 2;
const int PYRAMID = 3;
const int FLAT = 4;
const float FLOOR_M = 2.8;                  // m: a floor
const float SLOT_M = 3.2;                   // m: a window's room along a wall

// the corners of a building's 42 vertices: 0-3 the footprint's corners on the ground (south-west, south-east,
// north-east, north-west in its own frame: along its long side, across it), 4-7 the same at the eaves, 8 and 9 the
// ridge's ends; four walls (two triangles each), the roof's two long faces (two each) and its two ends (one each)
const int CORNER[42] = int[42](0, 1, 5, 0, 5, 4,   1, 2, 6, 1, 6, 5,   2, 3, 7, 2, 7, 6,   3, 0, 4, 3, 4, 7,
		4, 5, 9, 4, 9, 8,   6, 7, 8, 6, 8, 9,   5, 6, 9,   7, 4, 8);

varying vec3 world;
varying vec2 face_uv;                       // a wall: m along it, m over the floor; the roof: m along (or across), 0 at the eaves to 1 at the ridge
varying flat vec4 info;                     // the face (0-3 walls, 4 5 the roof's long faces, 6 7 its ends), the kind, the floors, the door's wall
varying flat vec4 dims;                     // a wall: its length, -, -, the walls' height; the roof: half the long side, half the short, the ridge's inset, its shape

float u16(int lo, int hi) {
	return float(lo + hi * 256);
}

void vertex() {
	int k = VERTEX_ID / 42;
	int j = VERTEX_ID - k * 42;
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
	int kind = o.z;
	int shape = o.w;
	float z_mid = surface_at(p);
	float d = length(vec3(p.x, z_mid, -p.y) - cam);
	if (k >= count || d > reach.y) {
		VERTEX = vec3(0.0, 0.0, 1.0e6);                     // behind the eye: not drawn
		world = vec3(0.0);
		face_uv = vec2(0.0);
		info = vec4(0.0);
		dims = vec4(0.0);
	} else {
		float grow = 0.01 + 0.04 * hash01(i);              // (each a few cm larger than its record, by its own
		half_l += grow;                                     // measure: the parts of one building, which share
		half_b += grow;                                     // walls and lie over each other, never in one plane)
		wall += grow;
		if (rise < 0.3 || shape == FLAT) {
			rise = 0.0;
			shape = FLAT;
		}
		float inset = 0.0;                                  // the ridge this much shorter at each end
		if (shape == HIP) {
			inset = min(half_b, half_l);
		} else if (shape == HALF_HIP) {
			inset = 0.5 * min(half_b, half_l);
		} else if (shape == PYRAMID) {
			inset = half_l;
		}
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 side = vec2(-dir.y, dir.x);
		int c = CORNER[j];
		vec2 at;                                            // its place in the building's frame (along, across)
		if (c < 8) {
			int f = c % 4;
			at = vec2(f == 0 || f == 3 ? -half_l : half_l, f < 2 ? -half_b : half_b);
		} else {
			at = vec2((c == 8 ? -1.0 : 1.0) * (half_l - inset), 0.0);
		}
		vec2 q = p + dir * at.x + side * at.y;
		float eaves = z_mid + wall;
		float z = c < 4 ? surface_at(q) : (c < 8 ? eaves : eaves + rise);
		world = vec3(q.x, z, -q.y);
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
		int face = j < 24 ? j / 6 : (j < 30 ? 4 : (j < 36 ? 5 : (j < 39 ? 6 : 7)));
		// the door: on the long wall facing south (a church: in its west end, or its east one)
		int door = dir.x > 0.0 ? 0 : 2;
		if (kind == CHURCH_EAST) {
			door = dir.x > 0.0 ? 3 : 1;
		} else if (kind == CHURCH_WEST) {
			door = dir.x > 0.0 ? 1 : 3;
		}
		float floors = float(clamp(int((wall + 0.4) / FLOOR_M), 1, 20));
		info = vec4(float(face), float(kind), floors, float(door));
		if (face < 4) {
			vec2 a = vec2(face == 0 || face == 3 ? -half_l : half_l, face < 2 ? -half_b : half_b);   // its start
			float len = (face == 0 || face == 2) ? 2.0 * half_l : 2.0 * half_b;
			face_uv = vec2(distance(at, a), z - z_mid);
			dims = vec4(len, 0.0, 0.0, wall);
		} else {
			float t = c < 8 ? 0.0 : 1.0;
			face_uv = vec2(face < 6 ? at.x : at.y, t);
			dims = vec4(half_l, half_b, inset, float(shape));
		}
	}
}

float line_at(float dist, float fw) {       // 1 on a line where dist is 0, about 1.5 px wide
	return 1.0 - smoothstep(0.6 * fw, 1.6 * fw, abs(dist));
}

// an opening at (its middle along the wall, its half width, its bottom and top over the floor): 0 outside, 1 in it,
// and its frame (8 cm)
vec2 opening(vec2 uv, float mid, float half_w, float lo, float hi, vec2 fw) {
	float ax = half_w - abs(uv.x - mid);
	float ay = min(uv.y - lo, hi - uv.y);
	float inside = step(0.0, ax) * step(0.0, ay);
	float edge = min(ax, ay);
	float rim = inside * (1.0 - smoothstep(0.08, 0.08 + max(fw.x, fw.y), edge));
	return vec2(inside, rim);
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = length(world - cam);
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	float faces = abs(dot(n, normalize(cam - world)));     // the beam met straight on: the strongest return
	int face = int(info.x + 0.5);
	int kind = int(info.y + 0.5);
	vec2 uv = face_uv;
	vec2 fw = max(fwidth(uv), vec2(1.0e-4));
	float hip_long = dims.x - dims.z * uv.y - abs(uv.x);    // (m in from a roof face's slanted sides; their
	float hip_end = dims.y * (1.0 - uv.y) - abs(uv.x);      // derivatives taken here, outside the branches)
	float fw_long = max(fwidth(hip_long), 1.0e-4);
	float fw_end = max(fwidth(hip_end), 1.0e-4);
	float glass = 0.0;
	float door = 0.0;
	float rim = 0.0;
	float edge = 0.0;
	if (face < 4) {                                         // a wall: its openings, its corners and eaves
		float len = dims.x;
		float wall = dims.w;
		edge = max(max(line_at(uv.x, fw.x), line_at(uv.x - len, fw.x)), line_at(uv.y - wall, fw.y));
		int slots = int(floor((len - 0.8) / SLOT_M));
		int fl = int(floor(uv.y / FLOOR_M));
		bool church = kind == CHURCH_EAST || kind == CHURCH_WEST;
		bool long_wall = face == 0 || face == 2;
		if (kind != RUIN && slots >= 1 && fl >= 0 && fl < int(info.z + 0.5) && fw.x < 0.6) {
			float pitch = len / float(slots);
			float slot = floor(uv.x / pitch);
			float mid = (slot + 0.5) * pitch;
			vec2 at = vec2(uv.x, uv.y - float(fl) * FLOOR_M);
			bool is_door = fl == 0 && face == int(info.w + 0.5) && int(slot) == slots / 2;
			vec2 o = vec2(0.0);
			if (is_door) {
				if (kind == LARGE) {
					o = opening(at, mid, min(1.5, 0.45 * pitch), 0.0, min(3.0, wall - 0.3), fw);   // a gate
				} else if (church) {
					o = opening(at, mid, 0.75, 0.0, 2.8, fw);
				} else {
					o = opening(at, mid, 0.5, 0.0, 2.1, fw);
				}
				door = o.x;
			} else if (church) {
				if (long_wall) {
					o = opening(at, mid, 0.5, 1.6, min(4.2, wall - 0.6), fw);                    // tall windows
				}
				glass = o.x;
			} else if (kind == LARGE) {
				o = opening(at, mid, 0.4, 2.0, 2.6, fw);                                            // high, small
				glass = o.x;
			} else if (kind == HUT) {
				o = opening(at, mid, 0.35, 1.0, 1.7, fw);
				glass = o.x;
			} else {
				o = opening(at, mid, 0.55, 0.9, 2.2, fw);
				glass = o.x;
			}
			rim = o.y;
		}
	} else if (face < 6) {                                  // the roof's long faces: its eaves, ridge and hips
		float t = uv.y;
		edge = max(line_at(t, fw.y), line_at(hip_long, fw_long));
		if (int(dims.w + 0.5) != FLAT) {
			edge = max(edge, line_at(t - 1.0, fw.y));
		}
	} else {                                                // its ends (a gable, a hip)
		float t = uv.y;
		edge = line_at(t, fw.y);
		if (int(dims.w + 0.5) != FLAT) {
			edge = max(edge, line_at(hip_end, fw_end));
		}
	}
	edge *= 1.0 - smoothstep(0.5, 2.0, max(fw.x, d / 900.0));   // (far off, small: the edges would be all of it)
	float far_k = smoothstep(reach.x, reach.y, d);
	bool roof = face >= 4;
	vec3 col;
	if (calm > 0.5) {
		vec3 from_nw = normalize(vec3(-0.55, 0.75, -0.55));    // the calm ground's light: from the north-west, high
		float shade = 0.50 + 0.26 * max(dot(n, from_nw), 0.0) + 0.08 * max(n.y, 0.0) + 0.18 * faces;
		vec3 base = roof ? vec3(0.62, 0.60, 0.58) : vec3(0.80, 0.78, 0.72);
		base = mix(base, vec3(0.13, 0.16, 0.20), glass);       // glass: almost nothing back
		base = mix(base, vec3(0.36, 0.32, 0.28), door);
		base = mix(base, vec3(0.86, 0.84, 0.79), rim);
		col = base * shade * (1.0 - 0.32 * edge);
		col = mix(col, fade_to, 0.85 * far_k) * (1.0 + 0.35 * sweep_at(length(world - drone_at.xyz)));
	} else {
		float back = mix(0.12, 1.0, pow(faces, 0.8));          // the return
		back = mix(back, 0.04, glass);
		back = mix(back, 0.40 * back, door);
		back = max(back, rim * 0.9);
		vec2 g = uv * vec2(1.0, face < 4 ? 1.0 : 6.0);         // a grain of points on it (every 0.4 m, wider far off)
		float sp = exp2(ceil(log2(max(5.0 * max(fw.x, fw.y), 0.4))));
		vec2 off = abs(g - (floor(g / sp) + 0.5) * sp) / max(fwidth(g), vec2(1.0e-4));
		float pts = 1.0 - smoothstep(0.6, 1.4, length(off));
		vec3 amber = roof ? vec3(1.0, 0.66, 0.32) : vec3(1.0, 0.76, 0.42);
		float lit = mix(1.0, 0.18, far_k) * depth_fade(d) * (1.0 + 1.2 * sweep_at(length(world - drone_at.xyz)));
		col = vec3(0.012, 0.018, 0.03) + amber * back * (0.45 + 0.55 * pts) * lit;
		col += vec3(1.0, 0.85, 0.55) * 0.6 * edge * lit;
	}
	float ob = obstacle(world, vec2(-12.0, -2.0));
	col = mix(col, warning(ob) * mix(0.55, 1.0, faces), 0.85 * ob);
	ALBEDO = SHOWN(col);
}
