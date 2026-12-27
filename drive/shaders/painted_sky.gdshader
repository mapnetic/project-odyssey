shader_type sky;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 low; uniform vec3 mid; uniform vec3 top; uniform vec3 dark; uniform vec3 bright;     // (scripts/day.gd)
uniform vec3 sun_at = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_at = vec3(0.0, -1.0, 0.0);
uniform float stars;
uniform float drift;

vec3 film(vec3 x) {
	x = max(x, vec3(0.0)) * 2.0;
	const float ka = 0.22, kb = 0.30, kc = 0.10, kd = 0.20, ke = 0.01, kf = 0.30, kw = 6.0;
	vec3 y = (x * (ka * x + kc * kb) + kd * ke) / (x * (ka * x + kb) + kd * kf) - ke / kf;
	return y / ((kw * (ka * kw + kc * kb) + kd * ke) / (kw * (ka * kw + kb) + kd * kf) - ke / kf);
}

float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }

void sky() {
	float h = max(EYEDIR.y, 0.0), s = max(dot(EYEDIR, sun_at), 0.0), m = max(dot(EYEDIR, moon_at), 0.0);
	float up = smoothstep(-0.14, 0.02, sun_at.y);                                       // (its glow stays a while after it)
	vec2 q = EYEDIR.xz / (h + 0.16) * vec2(0.055, 0.10) + vec2(0.21 + drift, 0.21);
	vec3 side = mix(vec3(0.72, 0.86, 1.02), vec3(1.0), clamp(0.55 + 0.6 * dot(normalize(EYEDIR.xz + 1e-4), normalize(sun_at.xz)), 0.0, 1.0));
	vec3 c = mix(low * side, mid, smoothstep(0.0, 0.30, h));                            // (away from the sun, colder)
	c = mix(c, top, smoothstep(0.2, 0.9, h));
	if (stars > 0.0) {
		vec3 g = EYEDIR * 70.0, f = floor(g);
		float r = hash(f), near = length(fract(g) - 0.5 - 0.25 * (vec3(hash(f + 7.0), hash(f + 13.0), hash(f + 19.0)) - 0.5));
		c += vec3(0.85, 0.92, 1.0) * stars * smoothstep(0.90, 1.0, r) * (1.0 - smoothstep(0.03, 0.13, near)) * 1.9 * smoothstep(0.02, 0.2, h);
		float face = smoothstep(0.99972, 0.99980, m);
		c = mix(c, vec3(1.05, 1.02, 0.90) * (0.72 + 0.5 * textureLod(noise_t, EYEDIR.xy * 9.0, 0.0).r), face * stars);
		c += vec3(0.20, 0.27, 0.42) * stars * (pow(m, 60.0) * 0.30 + pow(m, 900.0) * 0.5);
	}
	vec2 to = mix(sun_at.xz, moon_at.xz, step(0.5, stars));
	float a = textureLod(noise_t, q, 1.0).r, b = textureLod(noise_t, q + to * 0.02, 1.0).r;
	float st = textureLod(noise_t, q.yx * 3.0, 0.0).g;                                  // (the brush)
	vec3 cloud = mix(dark, bright, clamp(0.5 + (a - b) * 2.5, 0.0, 1.0));
	c = mix(c, cloud, smoothstep(0.52, 0.86, a + (st - 0.5) * 0.22) * 0.88 * smoothstep(0.0, 0.08, h));
	c += vec3(1.0, 0.55, 0.2) * up * (pow(s, 8.0) * 0.30 + pow(s, 200.0) * 1.2 + smoothstep(0.99955, 0.9997, s) * 3.0);
	c *= 0.93 + 0.14 * st;
	COLOR = film(c);
}
