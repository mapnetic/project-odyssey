// The painted view from the seat (Adrian, 27 Dec 2026, of the first of the three looks: "not bad like this in the day...
// put it in the game"). No shadows are drawn: up to what height a place is in the shade stands in a texture, worked out
// anew as the day goes on (scripts/day.gd), and one look at it tells.
uniform sampler2D shade_t : filter_linear, repeat_disable;            // the shade a moment ago
uniform sampler2D shade_u : filter_linear, repeat_disable;            // and now
uniform float shade_k = 1.0;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;     // clouds, strokes, grain
uniform float size;
uniform vec4 home;                                                   // the house one is in
uniform vec4 home_h;
uniform vec3 org;
uniform vec3 to_sun = vec3(-0.852868, 0.258819, 0.453470);           // the sun's way, or the moon's
uniform vec3 sun_c = vec3(2.55, 1.32, 0.46);
uniform vec3 amb_c = vec3(0.80, 0.77, 0.94);
uniform vec3 haze_c = vec3(0.70, 0.45, 0.28);
uniform float mist = 0.0011;
uniform float home_lit = 0.0;                                        // the share of houses with a light on
uniform float lamp = 0.0;                                            // the car's headlights
uniform mat4 car_back;                                               // from the world to the car: forward, up, right

// long soft strokes, a little warmer and colder, lighter and darker
vec3 brush(vec3 c, vec2 g, float s) {
	float a = texture(noise_t, g / (9.0 * s)).g, b = texture(noise_t, g.yx / (14.0 * s) + 0.37).r;
	return c * (0.74 + 0.52 * a) * mix(vec3(1.09, 1.0, 0.86), vec3(0.91, 0.99, 1.12), b);
}
// the map's ground as it is from the seat: greener, deeper (from above it is seen through its light)
vec3 meadow(vec3 c) {
	float l = dot(c, vec3(0.30, 0.59, 0.11)), green = smoothstep(-0.02, 0.05, c.g - c.r);
	c = max(mix(vec3(l), c, 1.7), vec3(0.0));
	return c * mix(vec3(0.72, 0.60, 0.42), vec3(0.60, 0.70, 0.26), green);
}
vec3 film(vec3 x) {
	x = max(x, vec3(0.0)) * 2.0;
	const float ka = 0.22, kb = 0.30, kc = 0.10, kd = 0.20, ke = 0.01, kf = 0.30, kw = 6.0;
	vec3 y = (x * (ka * x + kc * kb) + kd * ke) / (x * (ka * x + kb) + kd * kf) - ke / kf;
	return y / ((kw * (ka * kw + kc * kb) + kd * ke) / (kw * (ka * kw + kb) + kd * kf) - ke / kf);
}
vec3 shown(vec3 c, float d) {
	float l = dot(c, vec3(0.30, 0.59, 0.11));                         // (in the dark one sees hardly any colour)
	c = mix(c, l * vec3(0.72, 0.92, 1.35), 0.62 * lamp * (1.0 - smoothstep(0.015, 0.16, l)));
	c = mix(haze_c, c, exp(-d * mist));
	return film(c);
}
float sunny(vec3 at) {                                               // 0 in the shade .. 1
	vec2 uv = at.xz / size + 0.5;
	vec2 q = abs(uv - 0.5);
	return max(smoothstep(-0.20, 0.45, at.y - mix(textureLod(shade_t, uv, 0.0).r, textureLod(shade_u, uv, 0.0).r, shade_k)), step(0.499, max(q.x, q.y)));
}
bool at_home(vec3 at) {
	vec2 q = vec2(at.x + org.x, org.y - at.z) - home.xy;
	q = abs(vec2(q.x * home.z + q.y * home.w, -q.x * home.w + q.y * home.z));
	return home_h.w > 0.5 && q.x < home_h.x && q.y < home_h.y;
}
vec3 beams(vec3 at, vec3 n) {
	if (lamp < 0.01) return vec3(0.0);
	vec3 q = (car_back * vec4(at, 1.0)).xyz;
	vec3 m = mat3(car_back) * n;
	float e = 0.0;
	for (float s = -1.0; s < 2.0; s += 2.0) {
		vec3 v = q - vec3(2.15, 0.66, 0.56 * s);
		float d = length(v);
		v /= max(d, 0.01);
		e += smoothstep(0.84, 0.99, dot(v, normalize(vec3(1.0, -0.035, 0.05 * s)))) * (0.42 + 0.58 * max(0.0, -dot(v, m))) / (1.0 + d * d * 0.0028);
	}
	return vec3(1.0, 0.80, 0.52) * 2.6 * lamp * e;
}
vec3 lit_by(vec3 n, float sun, vec3 at) {
	return sun_c * max(0.0, (dot(n, to_sun) + 0.22) / 1.22) * sun + amb_c * (0.86 + 0.20 * n.y) + beams(at, n);
}
