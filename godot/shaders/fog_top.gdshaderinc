// The sea of fog's top (cockpit.gd's FOG), shared by its own surface (fog_sea.gdshader: lifted by its swells and
// its clouds' heads, lit by the sun from their shape) and the land's shaders (land_ground, land_pictures, land_far: where its
// top meets the slopes, its shore, the ground fading into it). Adrian, 10 Dec: "the fog a bit 3D ... like clouds,
// with waves that move a bit", then "a mask with Blender ... something dramatic": broad soft swells, drifting and
// slowly changing shape (a noise over time), and on them the clouds' soft round heads (fog_heads), drifting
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

uint fog_hash_u(int x, int y, int z) {      // 32 bits at a lattice point (integers only: the same in cockpit.gd)
	uint h = (uint(x + 1048576) * 0x8da6b343u) ^ (uint(y + 1048576) * 0xd8163841u) ^ (uint(z + 1048576) * 0xcb1ab31fu);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	h *= 0x297a2d39u;
	h ^= h >> 15u;
	return h;
}

float fog_hash(int x, int y, int z) {       // 0 to 1 at a lattice point
	return float(fog_hash_u(x, y, z) >> 8u) / 16777216.0;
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
// Broad and smooth: the clouds' heads on them are fog_heads'.
vec3 fog_waves(vec2 p, float spacing) {
	return fog_size(p, 1900.0, 7.0, vec2(4.0, 1.5), 1.0 / 60.0, 0.0, false, spacing)
			+ fog_size(p, 640.0, 11.0, vec2(6.0, 2.5), 1.0 / 25.0, 0.9, false, spacing);
}

// The clouds' heads on them (Adrian, 10 Dec: "a mask with Blender ... something dramatic", a cumulus deck seen from
// an airliner; then, of a texture drawn by Blender laid on it, "it is all 2D": its light painted on, from afar a
// fine grain, as flour or snow). So worked out here, in 3D: soft round domes, each over a cell of a jittered grid
// (its middle, its width and its height from a hash), merged by a smooth maximum (rounded heads, soft creases where
// they meet, never sharp), at three sizes, the smaller on the larger; no finer grain. Each grows and melts slowly
// (its height breathing, its own phase) and they drift with the wind, the smaller a little faster, sliding over the
// larger. Their slope comes with their height (the smooth maximum's weights), so their light is the shape's own: lit
// where they face the sun, cool in their creases, their shadows on each other (fog_sun_shadow). cockpit.gd works the
// same out (fog_top_at: the same numbers, the same hash) for the eye.
const float FOG_HEAD_SOFT = 0.12;           // the smooth maximum's softness (of a head's height)
const float FOG_HEAD_GROW = 0.0105;         // radians a second: a head's breathing (about 10 minutes)

// One size of heads at a place (east, north: m): their height (m, over the swells) and its slope east and north;
// size (m: a cell), high (m: a head at its tallest), drift (east, north: m/s), layer (its hash's); faded out where
// spacing (m: the mesh's, or a pixel's) is too coarse to show them.
vec3 fog_head_layer(vec2 p, float size, float high, vec2 drift, int layer, float spacing) {
	float w = 1.0 - smoothstep(size * 0.08, size * 0.3, spacing);
	if (w <= 0.0) {
		return vec3(0.0);
	}
	vec2 q = (p - drift * fog_sea.y) / size;
	ivec2 c0 = ivec2(floor(q));
	float sum = 1.0;                    // (the smooth maximum's floor: 0, between the heads)
	vec2 g = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			ivec2 c = c0 + ivec2(i, j);
			uint k = fog_hash_u(c.x, c.y, layer);   // (its middle, width, pace: a byte each; its phase)
			vec2 m = vec2(c) + 0.25 + 0.5 * vec2(float(k & 255u), float((k >> 8u) & 255u)) / 255.0;
			float r = 0.7 + 0.35 * float((k >> 16u) & 255u) / 255.0;
			float a = 0.6 + 0.4 * sin(fog_sea.y * FOG_HEAD_GROW * (0.7 + 0.6 * float(k >> 24u) / 255.0)
					+ 6.2831853 * float(fog_hash_u(c.x, c.y, layer + 1) & 65535u) / 65535.0);
			vec2 d = q - m;
			float u = 1.0 - dot(d, d) / (r * r);
			if (u > 0.0) {
				float v = sqrt(u + 0.1);            // (a dome: a sphere's cap, its foot steep but not sheer)
				float h = a * (v - 0.3162);
				float e = exp(h / FOG_HEAD_SOFT);
				sum += e;
				g += e * a * (0.5 / v) * (-2.0 / (r * r)) * d;
			}
		}
	}
	return vec3(FOG_HEAD_SOFT * log(sum), g / (sum * size)) * (high * w);
}

// The heads at a place, all three sizes (as cockpit.gd's FOG_HEADS).
vec3 fog_heads(vec2 p, float spacing) {
	return fog_head_layer(p, 1700.0, 420.0, vec2(5.0, 2.0), 7001, spacing)
			+ fog_head_layer(p, 560.0, 140.0, vec2(5.6, 1.6), 7011, spacing)
			+ fog_head_layer(p, 190.0, 10.0, vec2(6.2, 2.5), 7021, spacing);
}

// Its top over its field's at a place (m; the swells and the heads), and its slope (east, north).
vec3 fog_swell(vec2 p, float spacing) {
	return fog_waves(p, spacing) + fog_heads(p, spacing);
}

// How much of the sun the heads keep off a place of its top (0 to 1; top: its height there over its field's): its
// way toward the sun, a few steps along it, as high as the ray from it?
float fog_sun_shadow(vec2 p, float top, float spacing) {
	vec2 way = normalize(vec2(fog_sun.x, -fog_sun.z) + vec2(1.0e-5));
	float rise = fog_sun.y / max(length(fog_sun.xz), 1.0e-4);
	float dark = 0.0;
	float t = 120.0;
	for (int i = 0; i < 3; i++) {       // (the largest heads only: the shadows that show; cheap)
		vec2 q = p + way * t;
		float over = fog_head_layer(q, 1700.0, 420.0, vec2(5.0, 2.0), 7001, max(spacing, t * 0.05)).x
				+ fog_waves(q, 1.0e4).x - (top + t * rise);
		dark = max(dark, smoothstep(-10.0, 60.0, over));
		t *= 3.0;
	}
	return dark;
}

// Its colour at a place, from its slope there (swell: height over its field's, slope east and north) and the heads'
// shadows (shadow): a warm white where it faces the sun, a cool blue-grey in the creases and away from it, softly
// (a cloud scatters the light: no hard edge), darker still in the heads' shadows, the low places a little dimmer;
// grey-blue too where the mountains keep the sun off it.
vec3 fog_colour(vec2 p, vec3 swell, float shadow) {
	vec3 n = normalize(vec3(-swell.y, 1.0, swell.z));
	float lit = clamp((dot(n, fog_sun.xyz) + 0.15) / 1.15, 0.0, 1.0);          // (wrapped: soft)
	lit *= 1.0 - 0.75 * shadow;
	lit *= 0.62 + 0.38 * smoothstep(0.0, 350.0, swell.x);                       // (the creases, the low places)
	vec3 c = mix(vec3(0.55, 0.62, 0.75), vec3(0.722, 0.78, 0.863), smoothstep(0.0, 0.45, lit));
	c = mix(c, vec3(1.0, 0.992, 0.973), smoothstep(0.4, 0.95, lit));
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
	float base = fog_base(p);
	if (world.y > base + 500.0) {
		return vec4(0.0);
	}
	vec3 swell = fog_swell(p, 0.04 * length(world.xz - eye.xz) + 0.3);   // (as its surface's mesh lies there)
	float top = base + swell.x;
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
	return vec4(fog_colour(p, swell, 0.0), a);
}
