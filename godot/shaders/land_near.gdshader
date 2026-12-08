shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// The ground round the eye at every one of the ground's heights (20 m), not every 2nd as the whole surface: the
// crests sharp. A grid of the ground's corners (near_n of them each way, from its corner origin) moved with the eye
// in steps of 2 of them; its heights read here from the ground's own (heights: uint16, as two bytes). Farther from
// the eye it turns into the 40 m surface (the heights that surface has there, its squares cut as it cuts them),
// wholly before its edge, where the whole surface takes over (land_ground.gdshader leaves this square out): no step,
// no crack. The land's picture from above read by the place (its pieces, land0..3: up to 2 x 2), the painting over
// it (land_paint.gdshaderinc).
//
// Its mesh: one vertex at each corner (x, z: its column and row in the grid; y 0), and for each square two more
// (x, z: its north-west corner; y 1, 2), which go to one corner or another as the square is cut: its two triangles
// are (nw, sw, 1) and (2, ne, se); cut from north-west to south-east, 1 is se and 2 nw; from north-east to
// south-west, 1 is ne and 2 sw. A square is cut along the diagonal that climbs less (the crests stay whole), as
// the whole surface is; where it has turned into that surface, as that surface's square round it is cut.

#include "res://shaders/land_paint.gdshaderinc"

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 grid;                          // x0, y1 (m), the ground's cell (m), its heights' unit (m)
uniform ivec2 grid_n;                       // its corners: columns, rows
uniform ivec2 origin;                       // the near grid's first corner on it (column, row: both even)
uniform ivec2 near_n;                       // the near grid's corners: columns, rows
uniform vec2 morph = vec2(2400.0, 3800.0);  // m from the eye (the farther of east, north): 20 m, then the 40 m surface
uniform sampler2D land0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 land_frame;                    // the land's first pixel's middle: x, y (m); its metres per pixel
uniform vec2 land_cut = vec2(1e9);          // its pixels where its pieces' parts meet: across, down (none: far)
uniform vec4 land_at0; uniform vec4 land_at1; uniform vec4 land_at2; uniform vec4 land_at3;  // first px, size

varying vec3 world;

float height(ivec2 g) {
	vec2 v = texelFetch(heights, clamp(g, ivec2(0), grid_n - 1), 0).rg;
	return (round(v.r * 255.0) + round(v.g * 255.0) * 256.0) * grid.w;
}

bool nw_se(float nw, float ne, float sw, float se) {   // the square cut from north-west to south-east
	return abs(nw - se) <= abs(ne - sw);
}

float morphed(vec2 at, vec3 eye) {     // how far into the 40 m surface at a place (east, north), 0 to 1
	return smoothstep(morph.x, morph.y, max(abs(at.x - eye.x), abs(at.y + eye.z)));
}

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	ivec2 local = ivec2(round(VERTEX.xz));
	int kind = int(round(VERTEX.y));
	if (kind > 0) {                     // a square's corner, by how it is cut
		ivec2 g = origin + local;
		bool cut;
		vec2 mid = vec2(grid.x + (float(g.x) + 0.5) * grid.z, grid.y - (float(g.y) + 0.5) * grid.z);
		if (morphed(mid, eye) < 0.5) {  // its own diagonal
			cut = nw_se(height(g), height(g + ivec2(1, 0)), height(g + ivec2(0, 1)), height(g + ivec2(1, 1)));
		} else {                        // the 40 m square's round it
			ivec2 q = (g / 2) * 2;
			cut = nw_se(height(q), height(q + ivec2(2, 0)), height(q + ivec2(0, 2)), height(q + ivec2(2, 2)));
		}
		if (kind == 1) {
			local += cut ? ivec2(1, 1) : ivec2(1, 0);
		} else {
			local += cut ? ivec2(0, 0) : ivec2(0, 1);
		}
	}
	ivec2 g = origin + local;           // (one way to the place from here on, whichever vertex: the same place)
	vec2 at = vec2(grid.x + float(g.x) * grid.z, grid.y - float(g.y) * grid.z);
	float fine = height(g);
	// the 40 m surface's height here: its corner; the middle of its side; the middle of its square, on the diagonal
	// it is cut along
	bool odd_x = (g.x & 1) == 1;
	bool odd_y = (g.y & 1) == 1;
	float coarse = fine;
	if (odd_x && !odd_y) {
		coarse = 0.5 * (height(g - ivec2(1, 0)) + height(g + ivec2(1, 0)));
	} else if (!odd_x && odd_y) {
		coarse = 0.5 * (height(g - ivec2(0, 1)) + height(g + ivec2(0, 1)));
	} else if (odd_x && odd_y) {
		float nw = height(g + ivec2(-1, -1));
		float ne = height(g + ivec2(1, -1));
		float sw = height(g + ivec2(-1, 1));
		float se = height(g + ivec2(1, 1));
		coarse = nw_se(nw, ne, sw, se) ? 0.5 * (nw + se) : 0.5 * (ne + sw);
	}
	float m = morphed(at, eye);
	if (local.x == 0 || local.y == 0 || local.x == near_n.x - 1 || local.y == near_n.y - 1) {
		m = 1.0;                        // (its edge always the 40 m surface's)
	}
	world = vec3(at.x, m >= 1.0 ? coarse : mix(fine, coarse, m), -at.y);
	VERTEX = world;
}

vec3 land_at(sampler2D tex, vec4 at, vec2 g, vec2 dx, vec2 dy) {
	return textureGrad(tex, (g - at.xy) / at.zw, dx / at.zw, dy / at.zw).rgb;
}

void fragment() {
	vec2 g = vec2(world.x - land_frame.x, land_frame.y + world.z) / land_frame.z + 0.5;   // the land's pixels
	vec2 g_dx = dFdx(g);
	vec2 g_dy = dFdy(g);
	vec2 p = frame_px(world);
	vec2 p_dx = dFdx(p);
	vec2 p_dy = dFdy(p);
	vec2 q = frame_px_n(world);
	vec2 q_dx = dFdx(q);
	vec2 q_dy = dFdy(q);
	vec4 paint = painting(world, CAMERA_POSITION_WORLD, p, p_dx, p_dy, q, q_dx, q_dy);
	vec3 col = paint.rgb;
	if (paint.a < 0.999) {              // (the picture from above, where the painting leaves some of it)
		vec3 l;
		if (g.y < land_cut.y) {
			l = g.x < land_cut.x ? land_at(land0, land_at0, g, g_dx, g_dy) : land_at(land1, land_at1, g, g_dx, g_dy);
		} else {
			l = g.x < land_cut.x ? land_at(land2, land_at2, g, g_dx, g_dy) : land_at(land3, land_at3, g, g_dx, g_dy);
		}
		col += l * fixed(world) * (1.0 - paint.a);
	}
	ALBEDO = col;
}
