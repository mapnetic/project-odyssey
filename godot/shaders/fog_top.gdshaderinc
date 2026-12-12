// The sea of fog's top (cockpit.gd's FOG), shared by its own surface (fog_sea.gdshader: lifted by its swells, lit
// by the sun from their slopes) and the land's shaders (land_ground, land_pictures, land_far: where its top meets
// the slopes, its shore, the ground fading into it). Adrian, 10 Dec: "the fog a bit 3D ... like clouds, with waves
// that move a bit". As a sea of fog under an inversion: its top soft rounded swells, tens of metres high and a few
// hundred across, at five sizes, each drifting its own way (a wind), the three largest slowly changing shape too
// (a noise over time); its shore rising and falling on the slopes as they pass. cockpit.gd works the same swells out
// for the eye (_swell: the same numbers, the same hash), so it knows when one closes over it.

global uniform vec4 fog_sea;                // its top's mean height (m), the time (s), 1 when it is drawn, 0
global uniform sampler2D fog_field : filter_nearest, repeat_disable;   // its top, varying (RF, m; tools/fog_field.py:
global uniform vec4 fog_field_at;           // 1% of the ground round each place out of it): its first point (east,
                                            // north: m), its points' spacing (m)
global uniform sampler2D fog_shade : filter_linear, repeat_disable;   // fog_shade.gdshader's: 1 where the mountains
global uniform vec4 fog_shade_at;           // keep the sun off it; its first texel (east, north: m), its step (m)
global uniform vec4 fog_sun;                // towards the sun, the moon at night (Godot's axes; w: how far into
                                            // dawn's or dusk's dimness, 0 to 1, then into the night, 1 to 2)
global uniform sampler2D fog_sky : filter_linear_mipmap, repeat_disable;   // its top lit by the sky alone (1: open
global uniform vec4 fog_sky_at;             // to it; less in its hollows: tools/fog_sky_bake.py, Blender's), over all
                                            // of its field: its west, north edges (m), its side (m), 1 when there is one
global uniform sampler2D fog_depth : filter_linear_mipmap, repeat_disable;   // how thick it is (tools/fog_field.py:
global uniform vec4 fog_depth_at;           // the square root of its depth over FOG_DEPTH_MOST); as fog_sky_at
const float FOG_DEPTH_MOST = 1600.0;
global uniform sampler2D fog_volume : filter_linear_mipmap, repeat_disable;   // it as a volume over the land,
global uniform vec4 fog_volume_at;          // from above under the sky (Cycles': tools/fog_volume_bake.py; sRGB; 1
                                            // where it is open, thick fog); as fog_sky_at
global uniform vec4 day_light;              // the sun's light by the time of day (cockpit.gd's set_hour): its colour
                                            // (rgb: warmer when it is low), how bright the land is (a)

// The land's painted colours under the time of day's light: its light is painted in it (the scene's own sun), so
// only half warmed by a low sun, and a little darker.
vec3 day_land(vec3 c) {
	return c * mix(vec3(1.0), day_light.rgb, 0.45) * day_light.a;
}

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
vec3 fog_size(vec2 p, float size, float high, vec2 drift, float change, float turn, bool billow, float stretch,
		float spacing) {
	float w = 1.0 - smoothstep(size * 0.05, size * 0.2, spacing);
	if (w <= 0.0) {
		return vec3(0.0);
	}
	float t = fog_sea.y;
	vec2 along = vec2(cos(turn), -sin(turn));   // (its noise's two ways: turned; or, stretched, along the wind (its
	vec2 across = vec2(sin(turn), cos(turn));   // drift) and across it: bands, as the wind draws a sea of fog out;
	if (stretch > 1.0) {                        // Adrian, 11 Dec: "the tops flattened")
		vec2 d = normalize(drift);
		along = d / stretch;
		across = vec2(-d.y, d.x);
	}
	vec2 q = (p - drift * t) / size;
	vec3 n = fog_noise(vec3(dot(along, q), dot(across, q), t * change), change > 0.0);
	if (billow) {                       // (its creases soft: a fog's, not a snowdrift's)
		float u = 2.0 * n.x - 1.0;
		float b = sqrt(u * u + 0.25);
		n = vec3(b, 2.0 * u / b * n.yz);
	}
	vec2 g = (along * n.y + across * n.z) / size;   // (the slope turned back, per metre)
	return vec3(n.x - 0.5, g) * (2.0 * high * w);
}

// The swells at a place: the height of its top over its mean (m), and its slope (east, north). As cockpit.gd's
// FOG_SWELLS: size (m), height (either way, m), drift (east, north: m/s), change (1/s), turn (radians), billowed,
// stretched along the wind (its drift) so many times.
vec3 fog_swell(vec2 p, float spacing) {
	return fog_size(p, 1900.0, 7.0, vec2(14.0, 5.0), 1.0 / 25.0, 0.0, false, 2.5, spacing)   // (the two broadest, lit,
			+ fog_size(p, 640.0, 11.0, vec2(18.0, 7.5), 1.0 / 10.0, 0.9, false, 2.0, spacing)   // faster: its motion seen)
			+ fog_size(p, 230.0, 7.0, vec2(-4.0, 7.0), 1.0 / 12.0, 2.1, true, 1.0, spacing)
			+ fog_size(p, 85.0, 1.4, vec2(8.0, -2.5), 0.0, 3.3, false, 1.0, spacing)
			+ fog_size(p, 32.0, 0.4, vec2(2.5, 9.0), 0.0, 4.6, false, 1.0, spacing);
}

// Its colour at a place, from its swells there (Adrian, 11 Dec: "whatever we do, the textures repeat... let's try
// making the fog milky, with no texture"): a soft milk white, a touch warmer where its broad swells face the sun and
// on their crests, a touch cooler in their hollows; a cool grey-blue where the mountains keep the sun off it. Only
// its broadest swells reach it (fog_sea.gdshader passes no finer ones), so it reads smooth, not grained.
vec3 fog_colour(vec2 p, vec3 swell, float gain, float along) {   // (gain: how strongly its slopes light it; along:
                                    // a pixel's longer way on it, m)
	vec3 n = normalize(vec3(-swell.y, 1.0, swell.z));
	float high = smoothstep(0.1, 0.5, fog_sun.y);   // (a low sun grazes it: its flat top less lit, more of the sky's
	                                    // cool light; its slopes facing the sun brighter against the rest: its volume)
	float k = mix(0.45, 0.65, high) + (dot(n, fog_sun.xyz) - fog_sun.y) * gain * mix(2.2, 1.0, high)
			+ 0.2 * clamp(swell.x / 14.0, -1.0, 1.0);
	k = clamp(k, 0.0, 1.0);
	vec3 c = mix(vec3(0.82, 0.855, 0.91), vec3(0.985, 0.98, 0.97) * mix(vec3(1.0), day_light.rgb, 0.6), k);   // (warmer when the sun is low)
	vec2 suv = vec2(p.x - fog_sky_at.x, fog_sky_at.y - p.y) / fog_sky_at.z;   // (its hollows, where it sees less of
	float open = fog_sky_at.w > 0.5 ? texture(fog_sky, suv).r : 1.0;        // the sky: cooler, darker; Blender's)
	c = mix(c, vec3(0.6, 0.66, 0.78), 1.6 * (1.0 - open));
	vec2 duv = vec2(p.x - fog_depth_at.x, fog_depth_at.y - p.y) / fog_depth_at.z;   // (Adrian, 11 Dec: "not as thick
	vec2 vuv = vec2(p.x - fog_volume_at.x, fog_volume_at.y - p.y) / fog_volume_at.z;   // (thin over the ridges: the
	if (fog_volume_at.w > 0.5) {        // land seen through it, greyed; thick in the valleys: white; Cycles')
		vec3 v = texture(fog_volume, vuv, 1.5).rgb;   // (a coarser level of it: the land under it a soft shadow, not
		                                // its fields and forests in patches; Adrian, 11 Dec: "as camouflage")
		v = mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(0.04045, v));   // (its sRGB undone)
		float g = dot(v, vec3(0.3, 0.55, 0.15));   // (only how much light, the land's colours left out: a cool grey)
		v = mix(vec3(g), vec3(g) * vec3(0.94, 0.97, 1.03), 1.0 - g);
		c *= mix(vec3(1.0), v, 0.45 * (1.0 - smoothstep(300.0, 2500.0, along)));   // (far off, seen slantwise,
		                                // its valleys squeezed into stripes: faded)
	} else if (fog_depth_at.w > 0.5) {  // everywhere": over the ridges, thin, greyer and a little darker, the land
		float d = texture(fog_depth, duv).r;   // under it near; in the deep valleys, thick, whiter)
		float deep = d * d * FOG_DEPTH_MOST;
		c = mix(c, c * vec3(0.8, 0.83, 0.87), 0.55 * (1.0 - smoothstep(120.0, 500.0, deep)));
		c *= 1.0 + 0.04 * smoothstep(500.0, 1200.0, deep);
	}
	vec2 uv = (vec2(p.x - fog_shade_at.x, fog_shade_at.y - p.y) / fog_shade_at.z + 0.5) / vec2(textureSize(fog_shade, 0));
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
		c = mix(c, vec3(0.7, 0.75, 0.85), 0.85 * texture(fog_shade, uv).r);
	}
	c = mix(c, c * vec3(0.5, 0.54, 0.66), min(fog_sun.w, 1.0));   // (dawn, dusk: the sun under the horizon, dim
	return c * mix(vec3(1.0), vec3(0.6, 0.58, 0.52), clamp(fog_sun.w - 1.0, 0.0, 1.0));   // and cool; at night,
	                                    // more: only the moon's light)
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
	if (world.y > base + 120.0) {
		return vec4(0.0);
	}
	vec3 swell = fog_swell(p, 0.06 * length(world.xz - eye.xz) + 0.3);   // (as its surface's mesh lies there)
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
	return vec4(fog_colour(p, swell, 2.0, 0.0), a);
}
