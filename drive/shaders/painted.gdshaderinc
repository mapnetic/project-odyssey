// The painted view from the seat (Adrian, 27 Dec 2026, of the first of the three looks: "not bad like this in the day...
// put it in the game"). No lights and no shadows are drawn: the sun stands still, so what it does not reach is worked out
// beforehand (tools/painted.py, shade.bin) and one look at a texture tells it.
uniform sampler2D shade_t : filter_linear, repeat_disable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;     // clouds, strokes, grain
uniform float size;
uniform vec4 home;                                                   // the house one is in
uniform vec4 home_h;
uniform vec3 org;
const vec3 TO_SUN = vec3(-0.852868, 0.258819, 0.453470);             // from 242 degrees, 15 high
const vec3 SUN = vec3(2.55, 1.32, 0.46);
const vec3 AMB = vec3(0.80, 0.77, 0.94);
const vec3 HAZE = vec3(0.70, 0.45, 0.28);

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
	c = mix(HAZE, c, exp(-d * 0.0011));
	return film(c);
}
float sunny(vec3 at) {                                               // 0 in the shade .. 1
	vec2 uv = at.xz / size + 0.5;
	vec2 q = abs(uv - 0.5);
	return max(smoothstep(-0.20, 0.45, at.y - textureLod(shade_t, uv, 0.0).r), step(0.499, max(q.x, q.y)));
}
bool at_home(vec3 at) {
	vec2 q = vec2(at.x + org.x, org.y - at.z) - home.xy;
	q = abs(vec2(q.x * home.z + q.y * home.w, -q.x * home.w + q.y * home.z));
	return home_h.w > 0.5 && q.x < home_h.x && q.y < home_h.y;
}
vec3 lit_by(vec3 n, float sun) {
	return SUN * max(0.0, (dot(n, TO_SUN) + 0.22) / 1.22) * sun + AMB * (0.86 + 0.20 * n.y);
}
