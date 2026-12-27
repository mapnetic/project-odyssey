shader_type sky;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
const vec3 TO_SUN = vec3(-0.852868, 0.258819, 0.453470);

vec3 film(vec3 x) {
	x = max(x, vec3(0.0)) * 2.0;
	const float ka = 0.22, kb = 0.30, kc = 0.10, kd = 0.20, ke = 0.01, kf = 0.30, kw = 6.0;
	vec3 y = (x * (ka * x + kc * kb) + kd * ke) / (x * (ka * x + kb) + kd * kf) - ke / kf;
	return y / ((kw * (ka * kw + kc * kb) + kd * ke) / (kw * (ka * kw + kb) + kd * kf) - ke / kf);
}

void sky() {
	float h = max(EYEDIR.y, 0.0), s = max(dot(EYEDIR, TO_SUN), 0.0);
	vec2 q = EYEDIR.xz / (h + 0.16) * vec2(0.055, 0.10);
	vec3 c = mix(vec3(0.94, 0.66, 0.40), vec3(0.42, 0.56, 0.66), smoothstep(0.0, 0.30, h));
	c = mix(c, vec3(0.16, 0.31, 0.50), smoothstep(0.2, 0.9, h));
	float a = textureLod(noise_t, q + 0.21, 1.0).r, b = textureLod(noise_t, q + 0.21 + TO_SUN.xz * 0.02, 1.0).r;
	float st = textureLod(noise_t, q.yx * 3.0, 0.0).g;                                   // (the brush)
	vec3 cloud = mix(vec3(0.62, 0.50, 0.52), vec3(1.05, 0.82, 0.58), clamp(0.5 + (a - b) * 2.5, 0.0, 1.0));
	c = mix(c, cloud, smoothstep(0.52, 0.86, a + (st - 0.5) * 0.22) * 0.88 * smoothstep(0.0, 0.08, h));
	c += vec3(1.0, 0.55, 0.2) * (pow(s, 8.0) * 0.30 + pow(s, 200.0) * 1.2);
	c *= 0.93 + 0.14 * st;
	COLOR = film(c);
}
