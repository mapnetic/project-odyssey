// The ground at 2 m round the eye (data/<name>/fine/: tools/export_fine.py, the heights of the relief Blender
// draws), for what is the ground near the eye (land_fine: the painted 3D; lidar_fine: the LiDAR's) and what stands
// on it (lidar_common: the trees' and the houses' feet), and for the coarse surfaces round it, which sink their
// corners under its square out of sight (fine_sunk; not cut out: a shader that cuts, discard, loses the graphics
// card's depth test before it, and the ground's costly colours are then worked out for every hill behind another).
// The cockpit (cockpit.gd) sets these global uniforms as the eye moves.
// The fine grid: ten points to the ground's cell, its point (0, 0) the ground's first corner, rows to the south.
// The fine mesh, in two: the outer at every 2nd point (4 m), over fine_mesh.z points each way from its first
// (fine_mesh.xy, on the fine grid: none when z is 0); at its edge the coarse surface round it (FINE_EDGE: the
// ground's every corner, 1, as land_near draws it; or every 2nd, 2, the whole surface), turning into the fine over
// fine_morph (m in from the edge): its outermost ring of coarse squares wholly the coarse surface, which goes on
// under it there (two meshes meeting edge to edge leave pixels uncovered). Inside it, round the eye, the core at
// every point (2 m), over fine_core.z points each way from fine_core.xy: at its edge the outer's surface, turning
// into its own over FINE_CORE_MORPH; the outer's corners under it but for its outermost ring of 4 m squares sunk
// (fine_core_sunk). (So many points at 2 m all the way out cost twice the vertices, and their triangles far off,
// smaller than a pixel, the graphics card's work several times over.) The window: the fine heights there (fine_rg:
// RG8, the uint16 of ground_grid.w m; 0: none there, the ground's own then), from fine_win.xy, fine_win.zw points.

global uniform sampler2D ground_rg : filter_nearest, repeat_disable;   // the ground's corners (as ground.u16)
global uniform vec4 ground_grid;            // x0, y1 (m), its cell (m), its heights' unit (m)
global uniform ivec2 ground_n;              // its corners: columns, rows
global uniform sampler2D fine_rg : filter_nearest, repeat_disable;
global uniform ivec4 fine_win;
global uniform ivec4 fine_mesh;
global uniform ivec4 fine_core;
global uniform vec2 fine_morph;

const int FINE_PER = 10;
// the coarse surface the fine mesh meets at its edge: every corner (1: land_near, the camera's) or every 2nd (2: the
// whole surface, the LiDAR's: lidar_common defines it); both drawn at once, in their own windows
#ifndef FINE_EDGE
#define FINE_EDGE 1
#endif
const vec2 FINE_CORE_MORPH = vec2(8.0, 40.0);   // m in from the core's edge: from the outer's surface to its own

float ground_corner(ivec2 g) {
	vec2 v = texelFetch(ground_rg, clamp(g, ivec2(0), ground_n - 1), 0).rg;
	return (round(v.r * 255.0) + round(v.g * 255.0) * 256.0) * ground_grid.w;
}

// the ground at a point of the fine grid, on its triangles (its corners every s: 1, 2), each square cut along the
// diagonal that climbs less, as the game draws it
float ground_tri(ivec2 p, int s) {
	int k = FINE_PER * s;
	ivec2 q = p / k;
	vec2 f = vec2(p - q * k) / float(k);
	ivec2 g = q * s;
	float nw = ground_corner(g);
	float ne = ground_corner(g + ivec2(s, 0));
	float sw = ground_corner(g + ivec2(0, s));
	float se = ground_corner(g + ivec2(s, s));
	if (abs(nw - se) <= abs(ne - sw)) {
		return f.x >= f.y ? nw + f.x * (ne - nw) + f.y * (se - ne) : nw + f.y * (sw - nw) + f.x * (se - sw);
	}
	return f.x + f.y <= 1.0 ? nw + f.x * (ne - nw) + f.y * (sw - nw)
			: se + (1.0 - f.x) * (sw - se) + (1.0 - f.y) * (ne - se);
}

// the fine height at a point of its grid; where there is none, the ground's (every corner)
float fine_point(ivec2 p) {
	ivec2 t = p - fine_win.xy;
	if (all(greaterThanEqual(t, ivec2(0))) && all(lessThan(t, fine_win.zw))) {
		vec2 v = texelFetch(fine_rg, t, 0).rg;
		float q = round(v.r * 255.0) + round(v.g * 255.0) * 256.0;
		if (q > 0.5) {
			return q * ground_grid.w;
		}
	}
	return ground_tri(p, 1);
}

// the fine heights at a point as the outer mesh draws them: every 2nd point's, between them on its 4 m squares (cut
// from north-west to south-east, as the mesh is)
float fine4(ivec2 p) {
	ivec2 q = (p / 2) * 2;
	ivec2 o = p - q;
	float nw = fine_point(q);
	if (o.x == 0 && o.y == 0) {
		return nw;
	}
	return 0.5 * (nw + fine_point(q + ivec2(2 * o.x, 2 * o.y)));   // (a side's middle, or the square's: on the cut)
}

// how far in from a square's edge (its first point, its points each way) a point is (m)
float fine_in(ivec2 p, ivec3 square) {
	ivec2 l = p - square.xy;
	return float(min(min(l.x, l.y), min(square.z - 1 - l.x, square.z - 1 - l.y))) * ground_grid.z / float(FINE_PER);
}

// how fine the outer mesh is at a point: 0 in its outer ring, 1 inside
float fine_weight(ivec2 p) {
	return smoothstep(fine_morph.x, fine_morph.y, fine_in(p, fine_mesh.xyz));
}

// the outer mesh's height at a point (its corners': every 2nd point)
float fine_ground(ivec2 p) {
	float w = fine_weight(p);
	if (w >= 1.0) {
		return fine4(p);
	}
	float c = ground_tri(p, FINE_EDGE);
	return w <= 0.0 ? c : mix(c, fine4(p), w);
}

// the core's height at its point
float fine_core_ground(ivec2 p) {
	float w = smoothstep(FINE_CORE_MORPH.x, FINE_CORE_MORPH.y, fine_in(p, fine_core.xyz));
	if (w >= 1.0) {
		return fine_point(p);
	}
	float f4 = fine4(p);
	return w <= 0.0 ? f4 : mix(f4, fine_point(p), w);
}

bool fine_inside(ivec2 p, ivec3 square) {
	ivec2 l = p - square.xy;
	return square.z > 0 && all(greaterThanEqual(l, ivec2(0))) && all(lessThan(l, ivec2(square.z)));
}

// is a corner of the outer mesh (a point of the fine grid) under the core, inside its outermost ring of 4 m squares?
bool fine_core_sunk(ivec2 p) {
	ivec2 l = p - fine_core.xy;
	return fine_core.z > 0 && all(greaterThan(l, ivec2(2))) && all(lessThan(l, ivec2(fine_core.z - 3)));
}

// a point of the fine grid's place (east, north)
vec2 fine_place(ivec2 p) {
	return ground_grid.xy + vec2(float(p.x), -float(p.y)) * (ground_grid.z / float(FINE_PER));
}

// the point of the fine grid nearest a place (east, north)
ivec2 fine_nearest(vec2 at) {
	return ivec2(round(vec2(at.x - ground_grid.x, ground_grid.y - at.y) * (float(FINE_PER) / ground_grid.z)));
}

// the fine mesh's height at a place (its nearest point; below -1e4: not under it)
float fine_near(vec2 at) {
	ivec2 p = fine_nearest(at);
	if (fine_inside(p, fine_core.xyz)) {
		return fine_core_ground(p);
	}
	return fine_inside(p, fine_mesh.xyz) ? fine_ground(p) : -1.0e5;
}

// is a coarse surface's corner (east, north) under the fine mesh, inside its outer ring of coarse squares? Sunk
// FINE_SINK m there (and the outer mesh's under the core: fine_core_sunk): its squares inside the ring, and those
// sloping down to them, lie under the finer mesh, unseen
const float FINE_SINK = 600.0;

bool fine_sunk(vec2 at) {
	if (fine_mesh.z <= 0) {
		return false;
	}
	float c = ground_grid.z / float(FINE_PER);
	vec2 l = vec2(at.x - ground_grid.x, ground_grid.y - at.y) / c - vec2(fine_mesh.xy);
	float ring = float(FINE_PER * FINE_EDGE) + 0.5;      // (the corners on the ring's inner side stay)
	return all(greaterThan(l, vec2(ring))) && all(lessThan(l, vec2(float(fine_mesh.z - 1) - ring)));
}
