shader_type sky;
uniform int look = 0;
uniform vec3 sun;
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return noise(p) * 0.45 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.17 + noise(p * 9.0) * 0.10; }

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float s = max(dot(EYEDIR, normalize(sun)), 0.0);
	vec2 q = EYEDIR.xz / (h + 0.16);
	vec3 c;
	if (look == 0) {
		c = mix(vec3(0.94, 0.66, 0.40), vec3(0.42, 0.56, 0.66), smoothstep(0.0, 0.30, h));
		c = mix(c, vec3(0.16, 0.31, 0.50), smoothstep(0.2, 0.9, h));
		float a = fbm(q * vec2(0.8, 1.7) + 3.0), b = fbm(q * vec2(0.8, 1.7) + 3.0 + sun.xz * 0.25);
		float k = smoothstep(0.47, 0.72, a);
		vec3 cl = mix(vec3(0.62, 0.50, 0.52), vec3(1.05, 0.82, 0.58), clamp(0.5 + (a - b) * 5.0, 0.0, 1.0));
		c = mix(c, cl, k * 0.85 * smoothstep(0.0, 0.08, h));
		c += vec3(1.0, 0.55, 0.2) * (pow(s, 8.0) * 0.30 + pow(s, 200.0) * 1.2);
		c *= 0.92 + 0.16 * fbm(q * vec2(9.0, 2.0));                                   // (the brush)
	} else if (look == 1) {
		c = mix(vec3(0.86, 0.76, 0.60), vec3(0.46, 0.62, 0.64), smoothstep(0.02, 0.6, h));
		vec2 t = vec2(atan(EYEDIR.x, EYEDIR.z) * 3.0, h * 9.0);                         // clouds of cut paper
		for (int i = 0; i < 9; i++) {
			vec2 o = vec2(float(i) * 2.1 - 9.0 + hash(vec2(float(i), 1.0)), 1.3 + 2.2 * hash(vec2(float(i), 5.0)));
			float in_ = 0.0, sh = 0.0;
			for (int j = 0; j < 4; j++) {
				vec2 e = o + vec2((float(j) - 1.5) * 0.36, (j == 1 || j == 2) ? 0.16 : 0.0);
				float r = (j == 1 || j == 2) ? 0.34 : 0.23;
				in_ = max(in_, step(length(t - e), r));
				sh = max(sh, step(length(t - e + vec2(-0.05, 0.07)), r));
			}
			in_ *= step(o.y - 0.12, t.y); sh *= step(o.y - 0.19, t.y);
			c = mix(c, c * 0.86, sh); c = mix(c, vec3(0.97, 0.92, 0.82), in_);
		}
	} else {
		c = mix(vec3(0.42, 0.27, 0.27), vec3(0.085, 0.140, 0.27), smoothstep(0.0, 0.25, h));
		c = mix(c, vec3(0.020, 0.040, 0.105), smoothstep(0.15, 0.8, h));
		c += vec3(0.75, 0.30, 0.12) * pow(s, 5.0) * 0.45 * exp(-h * 9.0);
		float k = smoothstep(0.50, 0.75, fbm(q * vec2(0.8, 1.7) + 3.0));
		c = mix(c, c * 0.6 + vec3(0.06, 0.035, 0.05) * exp(-h * 4.0), k * 0.8);
		vec2 g = vec2(atan(EYEDIR.x, EYEDIR.z), EYEDIR.y) * 110.0;
		vec2 f = fract(g) - 0.5 - (vec2(hash(floor(g)), hash(floor(g) + 9.0)) - 0.5) * 0.7;
		c += vec3(0.8, 0.85, 1.0) * step(0.93, hash(floor(g) + 3.0)) * (1.0 - smoothstep(0.03, 0.11, length(f))) * smoothstep(0.10, 0.4, h) * (1.0 - k);
	}
	COLOR = c;
}
