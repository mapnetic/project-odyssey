// The sea of fog's top (cockpit.gd's FOG), shared by its own surface (fog_sea.gdshader: lifted by its swells and
// its clouds' heads, lit by the deck's light) and the land's shaders (land_ground, land_pictures, land_far: where its
// top meets the slopes, its shore, the ground fading into it). Adrian, 10 Dec: "the fog a bit 3D ... like clouds,
// with waves that move a bit", then "a mask with Blender ... something dramatic": broad soft swells, drifting and
// slowly changing shape (a noise over time), and on them a cumulus deck drawn by Blender (fog_deck_top), drifting
// with the wind, its heads growing and melting; its shore rising and falling on the slopes as they pass. cockpit.gd
// works the same out for the eye (fog_top_at: the same numbers, the same hash), so it knows when one closes over it.

global uniform vec4 fog_sea;                // its top's mean height (m), the time (s), 1 when it is drawn, 0
global uniform sampler2D fog_field : filter_nearest, repeat_disable;   // its top, varying (RF, m; tools/fog_field.py:
global uniform vec4 fog_field_at;           // 1% of the ground round each place out of it): its first point (east,
                                            // north: m), its points' spacing (m)
global uniform sampler2D fog_shade : filter_linear, repeat_disable;   // fog_shade.gdshader's: 1 where the mountains
global uniform vec4 fog_shade_at;           // keep the sun off it; its first texel (east, north: m), its step (m)
global uniform vec4 fog_sun;                // towards the sun (Godot's axes)

const float FOG_HAZE = 12.0;                // m: over its top a thin haze, thinning by e over so much (its shore soft)
const float FOG_HAZE_DEEP = 2.5;            // and so thick at its top (straight down: 1 - e^-2.5 of the ground hidden)

// Its top's height at a place before its swells (m): its field between its points (texelFetch, a cubic B-spline,
// so to the millimetre what cockpit.gd's fog_base works out; past its edge, its edge's, rising by FOG_PAST a metre out: the
// land beyond it, not worked out, under it).
const float FOG_PAST = 0.05;
const float FOG_PAST_MOST = 1200.0;         // m: and at most so much

float fog_field_px(ivec2 c, ivec2 n) {
	return texelFetch(fog_field, clamp(c, ivec2(0), n - ivec2(1)), 0).r;
}

vec4 fog_bspline(float f) {             // a cubic B-spline's weights for the points before, at, after, and after that
	float g = 1.0 - f;
	return vec4(g * g * g, 3.0 * f * f * f - 6.0 * f * f + 4.0, -3.0 * f * f * f + 3.0 * f * f + 3.0 * f + 1.0,
			f * f * f) / 6.0;
}

vec4 fog_bspline_d(float f) {           // and their slopes
	return vec4(-(1.0 - f) * (1.0 - f), 3.0 * f * f - 4.0 * f, -3.0 * f * f + 2.0 * f + 1.0, f * f) / 2.0;
}

// Its top before its swells at a place, and its slope east and north: a cubic B-spline over its field's points (its
// light smooth: between its points the straight lines its slope broke along before are gone).
vec3 fog_base_slope(vec2 p) {
	ivec2 n = textureSize(fog_field, 0);
	vec2 g0 = vec2(p.x - fog_field_at.x, fog_field_at.y - p.y) / fog_field_at.z;
	vec2 g = clamp(g0, vec2(0.0), vec2(n - ivec2(1)));
	ivec2 c = min(ivec2(floor(g)), n - ivec2(2));
	vec2 f = g - vec2(c);
	vec4 wx = fog_bspline(f.x);
	vec4 wy = fog_bspline(f.y);
	vec4 dx = fog_bspline_d(f.x);
	vec4 dy = fog_bspline_d(f.y);
	vec3 h = vec3(0.0);
	for (int j = 0; j < 4; j++) {
		vec4 row = vec4(fog_field_px(c + ivec2(-1, j - 1), n), fog_field_px(c + ivec2(0, j - 1), n),
				fog_field_px(c + ivec2(1, j - 1), n), fog_field_px(c + ivec2(2, j - 1), n));
		h += vec3(dot(row, wx) * wy[j], dot(row, dx) * wy[j], dot(row, wx) * dy[j]);
	}
	float past = FOG_PAST * fog_field_at.z * length(g0 - g);
	return vec3(h.x + min(past, FOG_PAST_MOST), h.y / fog_field_at.z, -h.z / fog_field_at.z);
}

float fog_base(vec2 p) {
	return fog_base_slope(p).x;
}

float fog_hash(int x, int y, int z) {       // 0 to 1 at a lattice point (integers only: the same in cockpit.gd)
	uint h = (uint(x + 1048576) * 0x8da6b343u) ^ (uint(y + 1048576) * 0xd8163841u) ^ (uint(z + 1048576) * 0xcb1ab31fu);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	h *= 0x297a2d39u;
	h ^= h >> 15u;
	return float(h >> 8u) / 16777216.0;
}

// A corner of a simplex noise's triangle: its share at x (from the corner) and that share's slope; its gradient a
// direction from the hash.
vec3 fog_corner(vec2 x, ivec2 i, int z) {
	float t = 0.5 - dot(x, x);
	if (t <= 0.0) {
		return vec3(0.0);
	}
	float a = fog_hash(i.x, i.y, z) * 6.2831853;
	vec2 g = vec2(cos(a), sin(a));
	float gx = dot(g, x);
	float t2 = t * t;
	return vec3(t2 * t2 * gx, t2 * t2 * g - 8.0 * t2 * t * gx * x);
}

// A smooth noise (0 to 1, 0.5 on the whole) at p (lattice units: east, north, and time when it changes: layer z),
// and its slope east and north; layer: -1 for one that only drifts. A simplex noise (on triangles: no square
// lattice, so no straight creases and no grid of flat bands in its light, as the square value noise before had:
// Adrian, 10 Dec, "those grooves in straight lines forming almost squares"); between its time layers, eased.
vec3 fog_simplex(vec2 p, int z) {
	const float F2 = 0.3660254038;
	const float G2 = 0.2113248654;
	vec2 c = floor(p + (p.x + p.y) * F2);
	vec2 x0 = p - c + (c.x + c.y) * G2;
	vec2 o = x0.x > x0.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	ivec2 i = ivec2(c);
	vec3 r = fog_corner(x0, i, z) + fog_corner(x0 - o + G2, i + ivec2(o), z) + fog_corner(x0 - 1.0 + 2.0 * G2, i + 1, z);
	return vec3(0.5, 0.0, 0.0) + 37.5 * r;
}

vec3 fog_noise(vec3 p, bool changes) {
	if (!changes) {
		return fog_simplex(p.xy, -1);
	}
	float cz = floor(p.z);
	float f = p.z - cz;
	float u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(fog_simplex(p.xy, int(cz)), fog_simplex(p.xy, int(cz) + 1), u);
}

// One size of swell at a place (east, north: m): its height (m, over its mean) and its slope east and north; turned
// by its own angle (the noise's lattice not seen), billowed (rounded crests, creases between them: puffs) or smooth;
// faded out where spacing (m: the mesh's, or a pixel's) is too coarse to show it.
vec3 fog_size(vec2 p, float size, float high, vec2 drift, float change, float turn, bool billow, float spacing) {
	float w = 1.0 - smoothstep(size * 0.05, size * 0.2, spacing);
	if (w <= 0.0) {
		return vec3(0.0);
	}
	float t = fog_sea.y;
	float c = cos(turn);
	float s = sin(turn);
	vec2 q = (p - drift * t) / size;
	vec3 n = fog_noise(vec3(c * q.x - s * q.y, s * q.x + c * q.y, t * change), change > 0.0);
	if (billow) {                       // (its creases soft: a fog's, not a snowdrift's)
		float u = 2.0 * n.x - 1.0;
		float b = sqrt(u * u + 0.25);
		n = vec3(b, 2.0 * u / b * n.yz);
	}
	vec2 g = vec2(c * n.y + s * n.z, -s * n.y + c * n.z) / size;   // (the slope turned back, per metre)
	return vec3(n.x - 0.5, g) * (2.0 * high * w);
}

// The swells at a place: the height of its top over its mean (m), and its slope (east, north). As cockpit.gd's
// FOG_SWELLS: size (m), height (either way, m), drift (east, north: m/s), change (1/s), turn (radians), billowed.
// Broad and smooth: the clouds' heads on them are the deck's (fog_deck).
vec3 fog_waves(vec2 p, float spacing) {
	return fog_size(p, 1900.0, 7.0, vec2(4.0, 1.5), 1.0 / 60.0, 0.0, false, spacing)
			+ fog_size(p, 640.0, 11.0, vec2(6.0, 2.5), 1.0 / 25.0, 0.9, false, spacing);
}

// The cloud deck on them (Adrian, 10 Dec: "a mask with Blender ... something dramatic", a cumulus deck as seen from
// an airliner): heads of cloud drawn by Blender (tools/fog_tile.py: tiles of 1024 m, each its light and its top;
// tools/fog_deck.py: three of them in one texture, a colour each). Not one tile repeated ("does the same texture
// repeat forever?"): laid on the hexagons of a lattice, each hexagon from one of the tiles, shifted at random,
// blended into its neighbours over its edge, the higher heads winning there (Mikkelsen's hex tiling, its offsets
// only: the tiles' light comes from the scene's sun, so they are never turned). The clouds drift with the wind and
// the lattice drifts slower under them, so as its hexagons pass, heads grow and melt. cockpit.gd works out the
// same (fog_deck_top) for the eye.
global uniform sampler2D fog_deck : filter_linear_mipmap, repeat_enable;     // its tiles' light (red, green, blue)
global uniform sampler2D fog_deck_h : filter_linear_mipmap, repeat_enable;   // their tops (0 to 1)
global uniform vec4 fog_deck_at;            // a tile's side (m), the heads' height (m), the lattice's spacing (m),
                                            // 1 when there is one
const vec2 FOG_DECK_DRIFT = vec2(5.0, 2.0);       // m/s: the clouds, east and north
const vec2 FOG_LATTICE_DRIFT = vec2(3.6, 0.9);    // m/s: the lattice under them
const float FOG_DECK_SHARP = 6.0;           // where two hexagons blend, the higher head the more (e^(6 h))

// The lattice at a place: the triangle it lies in, its corners (the hexagons' middles), its share of each.
void fog_lattice(vec2 p, out vec3 b, out ivec2 v1, out ivec2 v2, out ivec2 v3) {
	vec2 st = (p - FOG_LATTICE_DRIFT * fog_sea.y) / fog_deck_at.z;
	vec2 sk = vec2(st.x - 0.57735027 * st.y, 1.15470054 * st.y);
	ivec2 base = ivec2(floor(sk));
	vec2 f = sk - floor(sk);
	float z = 1.0 - f.x - f.y;
	int s = z < 0.0 ? 1 : 0;
	float s2 = 2.0 * float(s) - 1.0;
	b = vec3(-z * s2, float(s) - f.y * s2, float(s) - f.x * s2);
	v1 = base + ivec2(s, s);
	v2 = base + ivec2(s, 1 - s);
	v3 = base + ivec2(1 - s, s);
}

// One hexagon's tile at a place, as fine as lod: its top there (0 to 1), its light (when lit), its share's weight.
vec3 fog_hex(vec2 uv, ivec2 v, float b, float lod, bool lit) {
	vec2 o = vec2(fog_hash(v.x, v.y, 7001), fog_hash(v.x, v.y, 7002));
	float k = floor(fog_hash(v.x, v.y, 7003) * 3.0);
	vec3 m = vec3(k == 0.0 ? 1.0 : 0.0, k == 1.0 ? 1.0 : 0.0, k == 2.0 ? 1.0 : 0.0);
	float h = dot(textureLod(fog_deck_h, uv + o, lod).rgb, m);
	float l = lit ? dot(textureLod(fog_deck, uv + o, lod).rgb, m) : 0.0;
	return vec3(h, l, b * b * exp(FOG_DECK_SHARP * h));
}

vec2 fog_deck_uv(vec2 p) {              // (a place on the tiles, as the clouds have drifted)
	vec2 q = p - FOG_DECK_DRIFT * fog_sea.y;
	return vec2(q.x, -q.y) / fog_deck_at.x;
}

// The deck at a place: its heads' height (m, over the swells) and its light (0 to 1). Unlit: as fine as spacing (m)
// shows (the mesh's); lit: as the screen's pixels show it (gx, gy: fog_deck_uv's derivatives across them, which
// the fragment works out: none in the vertex).
vec2 fog_deck_top(vec2 p, float spacing, bool lit, vec2 gx, vec2 gy) {
	if (fog_deck_at.w < 0.5) {
		return vec2(0.0, 0.7);
	}
	vec3 b;
	ivec2 v1;
	ivec2 v2;
	ivec2 v3;
	fog_lattice(p, b, v1, v2, v3);
	vec2 uv = fog_deck_uv(p);
	float px = float(textureSize(fog_deck_h, 0).x);
	float lod = lit ? log2(max(max(length(gx), length(gy)) * px, 1.0e-6))   // (the coarser way: no bands far off)
			: log2(max(spacing, 1.0e-6) * px / fog_deck_at.x) + 2.0;   // (the mesh: a texel 4 of its steps)
	lod = max(lod, 0.0);
	vec3 a = fog_hex(uv, v1, b.x, lod, lit);
	vec3 c = fog_hex(uv, v2, b.y, lod, lit);
	vec3 d = fog_hex(uv, v3, b.z, lod, lit);
	float w = a.z + c.z + d.z;
	return vec2((a.x * a.z + c.x * c.z + d.x * d.z) / w * fog_deck_at.y, (a.y * a.z + c.y * c.z + d.y * d.z) / w);
}

// Its top over its field's at a place (m; the swells and the deck's heads), and the swells' slope (east, north).
vec3 fog_swell(vec2 p, float spacing) {
	return fog_waves(p, spacing) + vec3(fog_deck_top(p, spacing, false, vec2(0.0), vec2(0.0)).x, 0.0, 0.0);
}

// Its colour at a place, from its swells' slope there and the deck's light: white where the clouds' heads face the
// sun, grey-blue in their shadows and between them (the sky's light), and where the mountains keep the sun off it.
vec3 fog_colour(vec2 p, vec3 swell, float lit) {
	vec3 n = normalize(vec3(-swell.y, 1.0, swell.z));
	float k = clamp((lit - 0.3) / 0.62 + (dot(n, fog_sun.xyz) - fog_sun.y) * 1.6, 0.0, 1.0);
	vec3 c = mix(vec3(0.47, 0.53, 0.65), vec3(0.985, 0.98, 0.965), k * (2.0 - k) * 0.6 + k * 0.4);
	vec2 uv = (vec2(p.x - fog_shade_at.x, fog_shade_at.y - p.y) / fog_shade_at.z + 0.5) / vec2(textureSize(fog_shade, 0));
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
		c = mix(c, vec3(0.66, 0.72, 0.84), 0.9 * texture(fog_shade, uv).r);
	}
	return c;
}

// The fog between the eye and a place of the land (Godot's axes; flat: before the earth's curve): how much of the
// land it hides (a: 0 to 1) and its colour (rgb). Under its top, all (its surface hides it there in any case); over
// it, its thin haze along the way, so its shore is soft, rising and falling as the swells pass.
vec4 fog_over(vec3 world, vec3 eye) {
	if (fog_sea.z < 0.5) {
		return vec4(0.0);
	}
	vec2 p = vec2(world.x, -world.z);
	vec2 uv = fog_deck_uv(p);           // (its light as the land's pixels show it; its height as theirs: worked
	vec2 gx = dFdx(uv);                 // out before any return, all the pixels together)
	vec2 gy = dFdy(uv);
	float base = fog_base(p);
	if (world.y > base + fog_deck_at.y + 120.0) {
		return vec4(0.0);
	}
	float spacing = 0.06 * length(world.xz - eye.xz) + 0.3;   // (as its surface's mesh lies there)
	vec3 swell = fog_waves(p, spacing);
	vec2 deck = fog_deck_top(p, spacing, true, gx, gy);
	float top = base + swell.x + deck.x;
	float over = world.y - top;
	float a = 1.0;
	if (over > 0.0) {
		float rise = max((eye.y - world.y) / max(length(eye - world), 1.0), 0.02);   // (the sine of the way down)
		float tau = FOG_HAZE_DEEP * (exp(-over / FOG_HAZE) - exp(-max(eye.y - top, 0.0) / FOG_HAZE)) / rise;
		a = 1.0 - exp(-max(tau, 0.0));
	}
	if (a < 0.002) {
		return vec4(0.0);
	}
	return vec4(fog_colour(p, swell, deck.y), a);
}
