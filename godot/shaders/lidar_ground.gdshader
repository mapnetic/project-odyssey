shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The ground as the LiDAR sees it, in two styles.
// Vivid (calm 0): points on a dark ground, coloured by their height (low blue, then teal, green, yellow, the summits
// pale), brighter where the ground faces the eye; no sun, no shadows. The points lie on a grid on the ground whose
// step doubles with the distance (each step's points are among the finer step's: they fade in as the eye nears),
// about dots_px pixels apart however far: no shimmer; near, larger. Where crowns cover the ground (canopy) the
// points are the forest's green (paler near, where the trees themselves are drawn as points). Faint lines every
// 50 m of height. A pulse (the sensor's sweep) runs out from the eye now and then.
// Calm (calm 1): easier on the eyes for long: the ground a solid surface in muted slate greys, paler up high, the
// forests a darker grey-green, shaded by its slopes as a relief map is (from the north-west and from above, no cast
// shadows), going into a grey haze far off; the points only a faint grain on it, the lines of height faint; no pulse.
// In both, near the ground (rings: 1), the rings a scanning sensor draws round itself, a ring every 1.5 degrees
// under the eye: on a slope they bend with it.
// The roads (tools/export_lidar.py's pieces of them, listed per 40 m square: each fragment measures its distance to
// the pieces of its square, so their edges are sharp however near): in vivid as a LiDAR's intensity shows them,
// the asphalt's points dark (it returns little) between bright edge lines and dashes (the paint returns much), the
// gravel's and the earth's paler, a path a thin pale line, the railway's ballast with its two rails bright; far off,
// where a road is a pixel or two wide, a pale line. In calm as a map draws them: paved roads pale with a darker
// edge, the main ones a little warm, tracks greyer, paths dashed, the railway dark. A road narrower than a pixel is
// drawn a pixel wide and fainter by as much, so it does not flicker.

#include "res://shaders/lidar_common.gdshaderinc"

uniform vec2 elevation = vec2(650.0, 2250.0);   // m: the colours' range of heights
uniform sampler2D canopy : filter_linear, repeat_disable;   // the crowns' cover (r) and mean height (g, of 64 m)
uniform vec4 canopy_at = vec4(0.0, 0.0, 20.0, 0.0);         // its grid's first point (x0, y1), its cell (m)
uniform vec2 canopy_n = vec2(2.0, 2.0);
uniform vec2 trees_reach = vec2(1100.0, 2000.0);  // m: the trees drawn as points out to here (their cover beyond)
uniform float dots_px = 5.0;                     // px between the points
uniform float pulse_at = -1.0;                   // m: how far the sweep has run (below 0: none)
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

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = vec2((world.x - surface.x) / surface.z, (surface.y + world.z) / surface.z);   // (the corner it is)
	ivec2 c = clamp(ivec2(round(g)), ivec2(1), surface_n - ivec2(2));
	float he = texelFetch(heights, c + ivec2(1, 0), 0).r;
	float hw = texelFetch(heights, c - ivec2(1, 0), 0).r;
	float hs = texelFetch(heights, c + ivec2(0, 1), 0).r;    // (rows run south)
	float hn = texelFetch(heights, c - ivec2(0, 1), 0).r;
	world_n = normalize(vec3(-(he - hw), 2.0 * surface.z, hn - hs));
}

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
		float shade = 0.42 + 0.30 * max(dot(n, from_nw), 0.0) + 0.16 * n.y + 0.12 * faces;
		vec3 base = mix(vec3(0.33, 0.38, 0.43), vec3(0.58, 0.59, 0.60), t);
		base = mix(base, vec3(0.27, 0.34, 0.30) * mix(0.9, 1.1, cv.g), cover);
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
		float fade = 1.0 / (1.0 + d / 14000.0);
		float sweep = pulse_at < 0.0 ? 0.0 : exp(-abs(d - pulse_at) / (25.0 + 0.015 * d));
		float lit = mix(0.3, 1.0, faces) * fade;
		vec3 c = sky + col * (0.09 * lit + pts * (0.95 + 1.2 * sweep) * lit + 0.10 * line * fade + 0.16 * big * fade);
		c += col * 0.08 * sweep * fade + vec3(0.55, 0.92, 1.0) * 0.45 * ring;
		c += road_line * 0.65 * fade;             // the roads far off; near, the paint and the rails
		c += vec3(0.92, 0.96, 1.0) * (0.75 * road_edge + 0.9 * road_mark + 0.9 * road_rails) * near_road * fade;
		ALBEDO = c;
	}
}
