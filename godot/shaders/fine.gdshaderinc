// The ground at 2 m round the eye (data/<name>/fine/: tools/export_fine.py, the heights of the relief Blender
// draws), for what is the ground near the eye (land_fine: the painted 3D; lidar_fine: the LiDAR's) and what stands
// on it (lidar_common: the trees' and the houses' feet), and for the coarse surfaces round it, which leave its
// square out (fine_covers). The cockpit (cockpit.gd) sets these global uniforms as the eye moves.
// The fine grid: ten points to the ground's cell, its point (0, 0) the ground's first corner, rows to the south.
// The fine mesh: fine_mesh.z points each way from its first (fine_mesh.xy, on the fine grid: none when z is 0); at
// its edge the coarse surface round it (fine_mesh.w: the ground's every corner, 1, as land_near draws it; or every
// 2nd, 2, the whole surface), turning into the fine over fine_morph (m in from the edge): its outermost ring of
// coarse squares wholly the coarse surface, which goes on under it there (two meshes meeting edge to edge leave
// pixels uncovered). The window: the fine heights there (fine_rg: RG8, the uint16 of ground_grid.w m; 0: none
// there, the ground's own then), from fine_win.xy, fine_win.zw points.

global uniform sampler2D ground_rg : filter_nearest, repeat_disable;   // the ground's corners (as ground.u16)
global uniform vec4 ground_grid;            // x0, y1 (m), its cell (m), its heights' unit (m)
global uniform ivec2 ground_n;              // its corners: columns, rows
global uniform sampler2D fine_rg : filter_nearest, repeat_disable;
global uniform ivec4 fine_win;
global uniform ivec4 fine_mesh;
global uniform vec2 fine_morph;

const int FINE_PER = 10;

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

// how fine the mesh is at its point: 0 in its outer ring, 1 inside
float fine_weight(ivec2 p) {
	ivec2 l = p - fine_mesh.xy;
	int e = min(min(l.x, l.y), min(fine_mesh.z - 1 - l.x, fine_mesh.z - 1 - l.y));
	return smoothstep(fine_morph.x, fine_morph.y, float(e) * ground_grid.z / float(FINE_PER));
}

// the fine mesh's height at its point
float fine_ground(ivec2 p) {
	float w = fine_weight(p);
	if (w >= 1.0) {
		return fine_point(p);
	}
	float c = ground_tri(p, fine_mesh.w);
	return w <= 0.0 ? c : mix(c, fine_point(p), w);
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
	ivec2 l = fine_nearest(at) - fine_mesh.xy;
	if (fine_mesh.z <= 0 || any(lessThan(l, ivec2(0))) || any(greaterThanEqual(l, ivec2(fine_mesh.z)))) {
		return -1.0e5;
	}
	return fine_ground(fine_mesh.xy + l);
}

// is a place (east, north) the fine mesh's to draw (inside its outer ring of coarse squares)?
bool fine_covers(vec2 at) {
	if (fine_mesh.z <= 0) {
		return false;
	}
	float c = ground_grid.z / float(FINE_PER);
	vec2 l = vec2(at.x - ground_grid.x, ground_grid.y - at.y) / c - vec2(fine_mesh.xy);
	float ring = float(FINE_PER * fine_mesh.w);
	return all(greaterThan(l, vec2(ring))) && all(lessThan(l, vec2(float(fine_mesh.z - 1) - ring)));
}
