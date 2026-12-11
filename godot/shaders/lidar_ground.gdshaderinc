// The LiDAR's ground, for lidar_ground (the whole surface, every 40 m) and lidar_fine (2 m round the eye): its
// two styles (lidar_ground.gdshader says how they look).

#include "res://shaders/lidar_common.gdshaderinc"

uniform vec2 elevation = vec2(650.0, 2250.0);   // m: the colours' range of heights
uniform sampler2D canopy : filter_linear, repeat_disable;   // the crowns' cover (r) and mean height (g, of 64 m)
uniform vec4 canopy_at = vec4(0.0, 0.0, 20.0, 0.0);         // its grid's first point (x0, y1), its cell (m)
uniform vec2 canopy_n = vec2(2.0, 2.0);
uniform vec2 trees_reach = vec2(1100.0, 2000.0);  // m: the trees drawn as points out to here (their cover beyond)
uniform float dots_px = 5.0;                     // px between the points
uniform float rings = 0.0;                       // the eye near the ground: 1; high over it: 0
uniform float calm = 0.0;                        // the style: 0 vivid, 1 calm
uniform vec3 sky = vec3(0.014, 0.02, 0.035);     // vivid: the dark under it all
uniform vec3 haze = vec3(0.16, 0.18, 0.21);      // calm: the far land's grey (the horizon's)
uniform sampler2D road_cells : filter_nearest, repeat_disable;   // RGBA8: a square's first piece (24 bits), its count
uniform sampler2D road_parts : filter_nearest, repeat_disable;   // RGBA32F: a piece's ends (see export_lidar.py)
uniform vec4 road_at = vec4(0.0, 0.0, 40.0, 0.0);   // the squares' north-west corner (x0, y1), their side (m), on: 1
uniform ivec2 road_n = ivec2(1, 1);
uniform float road_half[8];                      // m: each kind's half-width (primary ... path, rail)
uniform float road_margin = 12.0;                // m: how far past its half-width a piece is listed

varying vec3 world;
varying vec3 world_n;                            // the surface's normal (Godot's axes), from its corners' heights

vec3 ramp(float t) {
	t = clamp(t, 0.0, 1.0);
	vec3 c0 = vec3(0.32, 0.45, 1.00);
	vec3 c1 = vec3(0.15, 0.80, 1.00);
	vec3 c2 = vec3(0.45, 0.95, 0.60);
	vec3 c3 = vec3(1.00, 0.85, 0.40);
	vec3 c4 = vec3(1.00, 0.92, 0.95);
	if (t < 0.25) return mix(c0, c1, t * 4.0);
	if (t < 0.5) return mix(c1, c2, t * 4.0 - 1.0);
	if (t < 0.75) return mix(c2, c3, t * 4.0 - 2.0);
	return mix(c3, c4, t * 4.0 - 3.0);
}

float dots(vec2 g, float s, mat2 to_px, float foot) {   // a grid's point under the fragment: 1 at its middle
	vec2 off = g - round(g / s) * s;
	float r = clamp(0.06 * s / foot, 0.85, 2.6);           // px: larger when the points are far apart (near)
	return 1.0 - smoothstep(r - 0.35, r + 0.45, length(to_px * off));
}

float stripe(float x, float h, float foot) {     // a line h m either side, x m off its middle: how much of a pixel it
	float he = max(h, 0.5 * foot);                // covers (at least a pixel wide, fainter by as much)
	return clamp((he - x) / foot + 0.5, 0.0, 1.0) * h / he;
}

// the roads under a fragment: how much of it is road (band), the road's kind (+8 unpaved; -1 none), its edge lines
// (inside the asphalt), the dark edge round it (outside), the dashes on its middle, and the rails
void roads(vec2 g, float foot, out float band, out int kind, out float edge, out float rim, out float mark,
		out float rails) {
	band = 0.0; kind = -1; edge = 0.0; rim = 0.0; mark = 0.0; rails = 0.0;
	vec2 cg = vec2((g.x - road_at.x) / road_at.z, (road_at.y - g.y) / road_at.z);
	ivec2 c = ivec2(floor(cg));
	if (road_at.w < 0.5 || c.x < 0 || c.y < 0 || c.x >= road_n.x || c.y >= road_n.y) {
		return;
	}
	ivec4 h = ivec4(round(texelFetch(road_cells, c, 0) * 255.0));
	int first_part = h.x + h.y * 256 + h.z * 65536;
	vec2 p = g - vec2(road_at.x + float(c.x) * road_at.z, road_at.y - float(c.y + 1) * road_at.z) + 64.0;
	float s_in = 1.0e9;                           // m: past the edge of the road it is most in (below 0: in it)
	int s_kind = -1;
	for (int i = 0; i < h.w; i++) {
		int k = first_part + i;
		vec4 e = texelFetch(road_parts, ivec2(k % 4096, k / 4096), 0);
		float code = floor(e.x / 256.0);
		float phase = floor(e.y / 256.0);
		vec2 a = vec2(e.x - 256.0 * code, e.y - 256.0 * phase);
		vec2 ab = e.zw - a;
		float len = length(ab);
		float t = clamp(dot(p - a, ab) / max(len * len, 1.0e-6), 0.0, 1.0);
		float d = length(p - a - t * ab);
		int kd = int(code) & 7;
		float hw = road_half[kd];
		float along = 0.25 * phase + t * len;
		float cov = stripe(d, hw, foot);
		// (faded out before the line it draws reaches past where the piece is listed: no cut at a square's side)
		cov *= 1.0 - smoothstep(0.7, 1.0, (max(hw, 0.5 * foot) + 0.5 * foot) / (hw + road_margin));
		if (kd == 6) {                             // a path: dashed, 4 m of every 6
			cov *= mix(step(fract(along / 6.0), 0.66), 0.66, smoothstep(0.6, 2.0, foot));
		} else if (kd == 7) {                      // the rails, 1.435 m apart
			rails = max(rails, stripe(abs(d - 0.72), 0.04, foot));
		} else if (kd <= 2 && code < 8.0) {        // the main roads' dashes: 3 m of every 12
			float dash = mix(step(fract(along / 12.0), 0.25), 0.25, smoothstep(0.6, 1.5, foot));
			mark = max(mark, stripe(d, 0.07, foot) * dash);
		}
		if (cov > band) {
			band = cov;
			kind = int(code);
		}
		if (d - hw < s_in) {
			s_in = d - hw;
			s_kind = int(code);
		}
	}
	bool paved = s_kind >= 0 && s_kind < 5;
	edge = paved ? stripe(abs(s_in + 0.3), 0.08, foot) : 0.0;
	rim = s_kind >= 0 && (s_kind & 7) != 6 ? stripe(abs(s_in - 0.35), 0.35, foot) * step(0.0, s_in) : 0.0;
}

// The crowns of a forest as a LiDAR's relief of them shows them (Adrian, 12 Dec: green patches on the ground, "are
// they realistic for a LiDAR view?"): one crown in each cell of so many metres, at a place, a size and a height of
// its own; its dome (h: 0 at its rim, 1 at its top) and its slope (east, north; per metre) where the most stands.
vec3 crowns(vec2 p, float size) {
	vec2 cell = floor(p / size);
	vec3 best = vec3(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec3 r = fract(sin(vec3(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)), dot(c, vec2(419.2, 371.9))))
					* 43758.5453);
			vec2 at = (c + 0.15 + 0.7 * r.xy) * size;
			float rad = size * mix(0.55, 0.9, r.z);
			vec2 off = p - at;
			float h = (1.0 - dot(off, off) / (rad * rad)) * mix(0.7, 1.0, r.z);
			if (h > best.x) {
				best = vec3(h, -2.0 * off / (rad * rad) * mix(0.7, 1.0, r.z));
			}
		}
	}
	return best;
}

void fragment() {
	vec2 g = vec2(world.x, -world.z);            // east, north
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = length(world - cam);
	vec2 gx = dFdx(g);
	vec2 gy = dFdy(g);
	mat2 jac = mat2(gx, gy);                     // the ground's metres for a pixel across and a pixel down
	mat2 to_px = abs(determinant(jac)) > 1.0e-10 ? inverse(jac) : mat2(0.0);
	float foot = max(length(gx), length(gy));
	float lv = log2(max(foot * dots_px, 0.25));
	float l0 = floor(lv);
	float pts = mix(dots(g, exp2(l0), to_px, foot), dots(g, exp2(l0 + 1.0), to_px, foot), lv - l0);

	vec2 cuv = vec2(((g.x - canopy_at.x) / canopy_at.z + 0.5) / canopy_n.x, ((canopy_at.y - g.y) / canopy_at.z + 0.5) / canopy_n.y);
	vec2 cv = texture(canopy, cuv).rg;
	float cover = smoothstep(0.15, 0.6, cv.r);
	float t = clamp((world.y - elevation.x) / (elevation.y - elevation.x), 0.0, 1.0);

	float e = world.y;                           // the lines of height, every 50 m (every 250 m a little stronger)
	float fe = max(fwidth(e), 1.0e-3);
	float line = (1.0 - smoothstep(0.0, 1.2, abs(fract(e / 50.0 + 0.5) - 0.5) * 50.0 / fe)) * (1.0 - smoothstep(6.0, 14.0, fe));
	float big = (1.0 - smoothstep(0.0, 1.2, abs(fract(e / 250.0 + 0.5) - 0.5) * 250.0 / fe)) * (1.0 - smoothstep(30.0, 70.0, fe));

	float road_band = 0.0, road_edge = 0.0, road_rim = 0.0, road_mark = 0.0, road_rails = 0.0;
	int road_kind = -1;
	if (d < 30000.0 && foot < 25.0) {
		roads(g, foot, road_band, road_kind, road_edge, road_rim, road_mark, road_rails);
		cover *= 1.0 - road_band;                 // (under the crowns the LiDAR sees the road all the same)
	}

	float hr = cam.y - world.y;                  // the sensor's rings round the eye, near the ground
	float k = atan(hr, length(world.xz - cam.xz)) / radians(1.5);
	float fk = max(fwidth(k), 1.0e-4);
	float ring = rings <= 0.0 ? 0.0 : (1.0 - smoothstep(0.0, 1.0, abs(fract(k + 0.5) - 0.5) / fk))
			* (1.0 - smoothstep(0.2, 0.45, fk)) * (1.0 - smoothstep(150.0, 450.0, d)) * rings;

	if (calm > 0.5) {
		vec3 n = normalize(world_n);
		vec3 from_nw = normalize(vec3(-0.55, 0.75, -0.55));   // the light of a relief map: from the north-west, high
		float faces = abs(dot(n, normalize(cam - world)));
		// The forests not painted green on the ground (under them the LiDAR sees the ground, grey, all the same):
		// their crowns' relief over it, each crown a dome lit as the relief is, their edge sharp, crown by crown;
		// a pixel wider than a crown, their mean (a little darker, rougher). Its size by the crowns' height.
		float size = mix(5.0, 9.0, cv.g);
		vec3 cr = crowns(g, size);
		float seen = 1.0 - smoothstep(0.25 * size, 0.7 * size, foot);   // (each crown a few pixels at least)
		float wood = smoothstep(0.42, 0.5, cv.r + 0.35 * (mix(0.45, cr.x, seen) - 0.45)) * (1.0 - road_band);
		float on = wood * mix(0.85, step(0.0, cr.x), seen);   // (between the crowns, the ground's points)
		float rise = 2.2 * mix(0.6, 1.0, cv.g);    // (taller trees, steeper domes)
		vec3 cn = normalize(vec3(-cr.y * rise * size, 1.0, cr.z * rise * size));   // (east, up, south)
		vec3 rn = normalize(mix(n, cn, on * seen));
		float shade = 0.42 + 0.30 * max(dot(rn, from_nw), 0.0) + 0.16 * rn.y + 0.12 * faces;
		shade *= 1.0 - 0.13 * wood - 0.12 * wood * (1.0 - step(0.0, cr.x)) * seen;   // (a forest a little darker;
		                                // its gaps, deep between its crowns, darker still)
		vec3 base = mix(vec3(0.33, 0.38, 0.43), vec3(0.58, 0.59, 0.60), t);
		vec3 c = base * shade;
		if (road_kind >= 0) {                     // the roads as a map draws them, shaded a little by the slopes
			int kd = road_kind & 7;
			vec3 r = road_kind >= 8 ? vec3(0.47, 0.46, 0.43) : kd <= 1 ? vec3(0.58, 0.55, 0.48) : vec3(0.56, 0.56, 0.55);
			r = kd == 6 ? vec3(0.52, 0.50, 0.45) : kd == 7 ? vec3(0.13, 0.14, 0.16) : r;
			c = mix(c * (1.0 - 0.28 * road_rim), r * mix(1.0, shade / 0.7, 0.35), road_band);
			c = mix(c, vec3(0.90, 0.90, 0.86), 0.8 * road_mark);
		}
		c *= 1.0 + 0.16 * pts * (1.0 - smoothstep(1500.0, 6000.0, d));   // the points: a faint grain
		c *= 1.0 - 0.10 * line - 0.08 * big;                              // the lines of height: a little darker
		c = mix(c, haze, 0.88 * (1.0 - exp(-d / 16000.0)));               // the far land into the haze
		c += vec3(0.80, 0.88, 0.95) * 0.22 * ring;
		c += vec3(0.80, 0.88, 0.95) * 0.30 * sweep_at(length(world - drone_at.xyz));   // (a scan asked for: faint)
		float ob = obstacle(world, vec2(-3.0, 2.0));                     // the ground at the drone's height, near
		c = mix(c, warning(ob) * shade * (1.0 + 0.4 * pts), 0.45 * ob);
		ALBEDO = c;
	} else {
		vec3 n = normalize(cross(dFdx(world), dFdy(world)));
		float faces = abs(dot(n, normalize(cam - world)));   // the ground facing the eye returns more
		vec3 col = ramp(t);
		float forest = cover * mix(0.45, 1.0, smoothstep(0.3 * trees_reach.x, trees_reach.y, d));
		col = mix(col, vec3(0.30, 0.90, 0.42) * mix(0.75, 1.1, cv.g), forest);
		float near_road = 0.0;                    // a road wide on the screen: its surface; a pixel or two: a pale line
		vec3 road_line = vec3(0.0);
		if (road_kind >= 0) {
			int kd = road_kind & 7;
			near_road = smoothstep(2.0, 6.0, 2.0 * road_half[kd] / foot);
			vec3 surf = road_kind >= 8 ? vec3(0.78, 0.72, 0.60) : kd == 7 ? vec3(0.55, 0.55, 0.60) : vec3(0.34, 0.38, 0.46);
			surf = kd == 6 ? vec3(0.85, 0.80, 0.68) : surf;
			col = mix(col, surf, road_band * near_road * (road_kind >= 8 || kd >= 6 ? 0.75 : 1.0));
			road_line = road_kind >= 8 || kd >= 5 ? vec3(0.85, 0.80, 0.68) * (kd == 6 ? 0.6 : 0.75)
					: kd <= 1 ? vec3(0.95, 0.90, 0.80) : vec3(0.82, 0.88, 0.98);
			road_line *= road_band * (1.0 - near_road);
		}
		float fade = depth_fade(d);
		float sweep = sweep_at(length(world - drone_at.xyz));
		float lit = mix(0.3, 1.0, faces) * fade;
		vec3 c = sky + col * (0.09 * lit + pts * (0.95 + 1.2 * sweep) * lit + 0.10 * line * fade + 0.16 * big * fade);
		c += col * 0.08 * sweep * fade + vec3(0.55, 0.92, 1.0) * 0.45 * ring;
		c += road_line * 0.65 * fade;             // the roads far off; near, the paint and the rails
		c += vec3(0.92, 0.96, 1.0) * (0.75 * road_edge + 0.9 * road_mark + 0.9 * road_rails) * near_road * fade;
		float ob = obstacle(world, vec2(-3.0, 2.0));                     // the ground at the drone's height, near:
		c = mix(c, sky + warning(ob) * (0.16 + 1.1 * pts), 0.85 * ob);   // its points amber, red
		ALBEDO = c;
	}
}
