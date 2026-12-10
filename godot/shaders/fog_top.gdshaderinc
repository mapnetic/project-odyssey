// The sea of fog's top (cockpit.gd's FOG), shared by its own surface (fog_sea.gdshader: lifted by its swells, lit
// by the sun from their slopes) and the land's shaders (land_ground, land_pictures, land_far: where its top meets
// the slopes, its shore, the ground fading into it). Adrian, 10 Dec: "the fog a bit 3D ... like clouds, with waves
// that move a bit". As a sea of fog under an inversion: its top soft rounded swells, tens of metres high and a few
// hundred across, at five sizes, each drifting its own way (a wind), the three largest slowly changing shape too
// (a noise over time); its shore rising and falling on the slopes as they pass. cockpit.gd works the same swells out
// for the eye (_swell: the same numbers, the same hash), so it knows when one closes over it.

global uniform vec4 fog_sea;                // its top's mean height (m), the time (s), 1 when it is drawn, the
                                            // cloud's ceiling over it (m; 0: none)
global uniform sampler2D fog_shade : filter_linear, repeat_disable;   // fog_shade.gdshader's: 1 where the mountains
global uniform vec4 fog_shade_at;           // keep the sun off it; its first texel (east, north: m), its step (m)
global uniform vec4 fog_sun;                // towards the sun (Godot's axes)

const float FOG_HAZE = 12.0;                // m: over its top a thin haze, thinning by e over so much (its shore soft)
const float FOG_HAZE_DEEP = 2.5;            // and so thick at its top (straight down: 1 - e^-2.5 of the ground hidden)
// Over its top the cloud goes on thinning up to its ceiling (Adrian, 10 Dec: "let it reach 4000 m, but thin out
// gradually; under 2300 nothing seen at all"): its thickness the 4th power of how far under the ceiling, out of
// the whole way down to the top (most of it low); at the top it hides by e over 1/FOG_CLOUD (about 500 m seen),
// at the ceiling nothing; straight down through all of it, 1 - e^-2 of what lies under hidden.
const float FOG_CLOUD = 0.006;              // 1/m: as thick as so at its top (cockpit.gd's FOG_CLOUD)
const vec3 FOG_CLOUD_WHITE = vec3(0.93, 0.945, 0.965);

float fog_hash(int x, int y, int z) {       // 0 to 1 at a lattice point (integers only: the same in cockpit.gd)
	uint h = (uint(x + 1048576) * 0x8da6b343u) ^ (uint(y + 1048576) * 0xd8163841u) ^ (uint(z + 1048576) * 0xcb1ab31fu);
	h ^= h >> 15u;
	h *= 0x2c1b3c6du;
	h ^= h >> 12u;
	h *= 0x297a2d39u;
	h ^= h >> 15u;
	return float(h >> 8u) / 16777216.0;
}

vec3 fog_square(float a, float b, float c, float d, vec2 u, vec2 du) {   // a lattice square's value, its slope
	float k1 = b - a;
	float k2 = c - a;
	float k3 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k3 * u.x * u.y, du * vec2(k1 + k3 * u.y, k2 + k3 * u.x));
}

// A smooth noise (0 to 1) at p (lattice units: east, north, and time when it changes: layer z), and its slope east
// and north; layer: -1 for one that only drifts.
vec3 fog_noise(vec3 p, bool changes) {
	vec3 c = floor(p);
	vec3 f = p - c;
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f.xy * f.xy * (f.xy * (f.xy - 2.0) + 1.0);
	ivec3 i = ivec3(c);
	int z = changes ? i.z : -1;
	vec3 v = fog_square(fog_hash(i.x, i.y, z), fog_hash(i.x + 1, i.y, z), fog_hash(i.x, i.y + 1, z),
			fog_hash(i.x + 1, i.y + 1, z), u.xy, du);
	if (changes) {
		vec3 w = fog_square(fog_hash(i.x, i.y, z + 1), fog_hash(i.x + 1, i.y, z + 1), fog_hash(i.x, i.y + 1, z + 1),
				fog_hash(i.x + 1, i.y + 1, z + 1), u.xy, du);
		v = mix(v, w, u.z);
	}
	return v;
}

// One size of swell at a place (east, north: m): its height (m, over its mean) and its slope east and north; turned
// by its own angle (the noise's lattice not seen), billowed (rounded crests, creases between them: puffs) or smooth;
// faded out where spacing (m: the mesh's, or a pixel's) is too coarse to show it.
vec3 fog_size(vec2 p, float size, float high, vec2 drift, float change, float turn, bool billow, float spacing) {
	float w = 1.0 - smoothstep(size * 0.12, size * 0.35, spacing);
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
		float b = sqrt(u * u + 0.03);
		n = vec3(b, 2.0 * u / b * n.yz);
	}
	vec2 g = vec2(c * n.y + s * n.z, -s * n.y + c * n.z) / size;   // (the slope turned back, per metre)
	return vec3(n.x - 0.5, g) * (2.0 * high * w);
}

// The swells at a place: the height of its top over its mean (m), and its slope (east, north). As cockpit.gd's
// FOG_SWELLS: size (m), height (either way, m), drift (east, north: m/s), change (1/s), turn (radians), billowed.
vec3 fog_swell(vec2 p, float spacing) {
	return fog_size(p, 1900.0, 7.0, vec2(4.0, 1.5), 1.0 / 60.0, 0.0, false, spacing)
			+ fog_size(p, 640.0, 11.0, vec2(6.0, 2.5), 1.0 / 25.0, 0.9, false, spacing)
			+ fog_size(p, 230.0, 5.0, vec2(-4.0, 7.0), 1.0 / 12.0, 2.1, true, spacing)
			+ fog_size(p, 85.0, 1.4, vec2(8.0, -2.5), 0.0, 3.3, false, spacing)
			+ fog_size(p, 32.0, 0.4, vec2(2.5, 9.0), 0.0, 4.6, false, spacing);
}

// Its colour at a place, from its swells there: white where they face the sun and on their crests, a soft grey-blue
// in their hollows and on their sides away from it (the sky's light), and where the mountains keep the sun off it.
vec3 fog_colour(vec2 p, vec3 swell) {
	vec3 n = normalize(vec3(-swell.y, 1.0, swell.z));
	float k = 0.64 + (dot(n, fog_sun.xyz) - fog_sun.y) * 2.3 + 0.2 * clamp(swell.x / 14.0, -1.0, 1.0);
	vec3 c = mix(vec3(0.74, 0.79, 0.88), vec3(0.985, 0.98, 0.965), clamp(k, 0.0, 1.0));
	vec2 uv = (vec2(p.x - fog_shade_at.x, fog_shade_at.y - p.y) / fog_shade_at.z + 0.5) / vec2(textureSize(fog_shade, 0));
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
		c = mix(c, vec3(0.66, 0.72, 0.84), 0.9 * texture(fog_shade, uv).r);
	}
	return c;
}

// How much of the cloud over the top lies between the eye and a place (its optical depth: e^-it of what lies
// beyond seen through it). Its thickness a 4th power in height, so along a straight line the exact mean of it.
float fog_cloud(vec3 world, vec3 eye) {
	float span = fog_sea.w - fog_sea.x;
	if (span <= 0.0) {
		return 0.0;
	}
	float uw = (fog_sea.w - world.y) / span;   // (how far under its ceiling: 0 there, 1 at its top)
	float ue = (fog_sea.w - eye.y) / span;
	float cw = clamp(uw, 0.0, 1.0);
	float ce = clamp(ue, 0.0, 1.0);
	float du = uw - ue;
	float mean = abs(du) > 1.0e-4 ? (pow(cw, 5.0) - pow(ce, 5.0)) / (5.0 * du) : pow(cw, 4.0);
	return FOG_CLOUD * length(world - eye) * max(mean, 0.0);
}

vec4 fog_thin(vec3 world, vec3 eye) {       // (its top, and its thin haze just over it)
	if (world.y > fog_sea.x + 120.0) {
		return vec4(0.0);
	}
	vec2 p = vec2(world.x, -world.z);
	vec3 swell = fog_swell(p, 0.06 * length(world.xz - eye.xz) + 0.3);   // (as its surface's mesh lies there)
	float top = fog_sea.x + swell.x;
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
	return vec4(fog_colour(p, swell), a);
}

// The fog between the eye and a place of the land (Godot's axes; flat: before the earth's curve): how much of the
// land it hides (a: 0 to 1) and its colour (rgb). Under its top, all (its surface hides it there in any case); over
// it, its thin haze along the way, so its shore is soft, rising and falling as the swells pass;
// and the cloud over it, up to its ceiling.
vec4 fog_over(vec3 world, vec3 eye) {
	if (fog_sea.z < 0.5) {
		return vec4(0.0);
	}
	float cloud = 1.0 - exp(-fog_cloud(world, eye));
	vec4 thin = fog_thin(world, eye);
	float a = 1.0 - (1.0 - thin.a) * (1.0 - cloud);
	if (a < 0.002) {
		return vec4(0.0);
	}
	return vec4((thin.rgb * thin.a * (1.0 - cloud) + FOG_CLOUD_WHITE * cloud) / a, a);
}
