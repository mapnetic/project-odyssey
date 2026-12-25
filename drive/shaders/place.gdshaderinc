// The place as painted-map drew it: a parallel view from the south, 35 degrees down. A point of the ground (x east,
// y north, z up, metres) is on the picture at u = x, v = y sin 35 + z cos 35.
const float SP = 0.573576436;
const float CP = 0.819152044;
uniform vec4 win;            // u0, v0, the width in u, the height in v (m)
uniform vec3 org;            // the scene's origin in the place's metres (x, y, z)
uniform sampler2D hide_t : filter_linear, repeat_disable;       // x 25.5 m: how far south of the ground the thing seen stands
uniform sampler2D ground_y_t : filter_linear, repeat_disable;   // the y of the ground at a pixel
uniform sampler2D light_t : filter_linear, repeat_disable;      // the sun on the ground
uniform vec4 car;            // the car's middle on the ground (x, y, z), its heading
uniform float xray;          // 0..1: something hides the car, the picture opens round it

vec3 place_of(vec3 w) { return vec3(w.x, -w.z, w.y) + org; }
vec2 uv_of(vec3 p) { return vec2((p.x - win.x) / win.z, 1.0 - (p.y * SP + p.z * CP - win.y) / win.w); }
float open_at(vec3 p) {      // the opening round the car, on the picture's plane
	vec2 d = vec2(p.x - car.x, (p.y - car.y) * SP + (p.z - car.z) * CP);
	return xray * (1.0 - smoothstep(3.6, 7.5, length(d * vec2(1.0, 1.25))));
}
// what is left of a point at p behind the trees, houses and fences seen in front of it
float seen(vec3 p) {
	vec2 uv = uv_of(p);
	float h = texture(hide_t, uv).r * 25.5;
	float before = smoothstep(0.1, 0.5, p.y - 0.25 - (texture(ground_y_t, uv).r - h)) * step(0.3, h);
	return mix(1.0, open_at(p) * 0.85, before);
}
