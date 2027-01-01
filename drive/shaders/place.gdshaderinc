// The place as painted-map drew it: a parallel view from the south, 35 degrees down. A point of the ground (x east,
// y north, z up, metres) is on the picture at u = x, v = y sin 35 + z cos 35.
const float SP = 0.573576436;
const float CP = 0.819152044;
uniform vec4 win;            // u0, v0, the width in u, the height in v (m)
uniform vec3 org;            // the scene's origin in the place's metres (x, y, z)
uniform float hide_m = 25.5;
uniform sampler2D hide_t : filter_linear, repeat_disable;       // x hide_m: how far south of the ground the thing seen stands
uniform sampler2D ground_y_t : filter_linear, repeat_disable;   // the y of the ground at a pixel
uniform sampler2D light_t : filter_linear, repeat_disable;      // the sun on the ground
uniform vec4 car;            // the car's middle on the ground (x, y, z), its heading
uniform vec4 who;            // the one the picture opens round: the car, or who left it (x, y, z)
uniform vec4 home;           // the house one is in: its middle, its axis (cos, sin)
uniform vec4 home_h;         // its half length and width with its eaves, more before its door; how far it is open
// the light of the hour (scripts/day.gd), if the place has its colours apart from their light (tools/relit.py)
uniform float relit = 0.0;
uniform sampler2D shade_t : filter_linear, repeat_disable;       // up to what height a place lies in the shade, a moment ago
uniform sampler2D shade_u : filter_linear, repeat_disable;       // and now
uniform float shade_k = 1.0;
uniform float size = 400.0;
uniform vec3 to_sun;         // x east, y north, z up: the sun's way, or the moon's
uniform vec3 day_sun = vec3(1.0);        // against the hour the picture was drawn for
uniform vec3 day_sky = vec3(1.0);
uniform float lamp = 0.0;
uniform vec3 lamps = vec3(2.15, 0.56, 0.66);       // the headlights in the car's axes: forward, to each side, up
uniform float home_lit = 0.0;
uniform float xray;          // 0..1: something hides the car, the picture opens round it

uniform float oil = 0.0;     // 1: the picture is the one painted in oils, and what is drawn on it too
float dab(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float dabs(vec2 q) {         // a soft noise, 0..1
	vec2 i = floor(q), f = fract(q);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(dab(i), dab(i + vec2(1.0, 0.0)), f.x), mix(dab(i + vec2(0.0, 1.0)), dab(i + vec2(1.0, 1.0)), f.x), f.y);
}

// the water of a stream that rises and falls (scripts/water.gd)
uniform sampler2D water_t : filter_linear, repeat_disable;   // its height over water_floor at four flows; -100: none near
uniform sampler2D run_t : filter_linear, repeat_disable;     // how it runs, m/s
uniform vec4 water_box = vec4(0.0);      // of the map: the west and north edge, its width and height; 0: no water
uniform float water_floor = 0.0;
uniform vec4 flow = vec4(0.0, 0.0, 1e4, 28.0);      // from which flow to which (0..3), s since it began to change, m/s at which the change goes down
vec2 water_uv(vec2 q) { return vec2(q.x - water_box.x, water_box.y - q.y) / water_box.zw; }
float flow_at(vec2 uv) {                 // which flow it is there (scripts/water.gd: at)
	float d = flow.y - flow.x;
	return flow.x + clamp(max(flow.z - textureLod(run_t, uv, 0.0).z / flow.w, 0.0) * 0.125, 0.0, abs(d)) * sign(d);
}
float water_at(vec2 q) {                 // its height over the sea
	vec2 uv = water_uv(q);
	if (water_box.z <= 0.0 || min(min(uv.x, uv.y), min(1.0 - uv.x, 1.0 - uv.y)) < 0.0) return -1e5;
	vec4 w = textureLod(water_t, uv, 0.0);
	float f = flow_at(uv), a = f < 1.0 ? w.x : f < 2.0 ? w.y : w.z, b = f < 1.0 ? w.y : f < 2.0 ? w.z : w.w;
	return water_floor + mix(max(a, b - 2.0), b, f - clamp(floor(f), 0.0, 2.0));
}

// the shadows of clouds (scripts/clouds.gd), at a point of the picture (u, v)
uniform sampler2D sky_t : hint_default_black, filter_linear, repeat_enable;
uniform vec4 sky_at = vec4(0.0);         // how far they have come, a tile's share a metre; how strong
float cloud_at(vec2 q) { return sky_at.w > 0.0 ? textureLod(sky_t, vec2(q.x, q.y / SP) * sky_at.z - sky_at.xy, 0.0).r * sky_at.w : 0.0; }
// under a cloud: what the sun lit grows darker and cooler, what lay in the shade hardly
vec3 clouded(vec3 c, float k) {
	float lit = smoothstep(0.012, 0.13, dot(c, vec3(0.3, 0.6, 0.1)));
	return c * mix(vec3(1.0), mix(vec3(0.90, 0.92, 0.96), vec3(0.58, 0.62, 0.70), lit), k);
}

vec3 place_of(vec3 w) { return vec3(w.x, -w.z, w.y) + org; }
vec2 uv_of(vec3 p) { return vec2((p.x - win.x) / win.z, 1.0 - (p.y * SP + p.z * CP - win.y) / win.w); }
float shade_at(vec2 q) {
	vec2 uv = vec2(q.x - org.x, org.y - q.y) / size + 0.5;
	return mix(textureLod(shade_t, uv, 0.0).r, textureLod(shade_u, uv, 0.0).r, shade_k);
}
// the sun at a point, 0 in the shade .. 1; on the ground (up 0) as the picture has it, when it cannot be told anew
float sun_at(vec3 p) {
	if (relit < 0.5) return texture(light_t, uv_of(p)).r;
	vec2 uv = vec2(p.x - org.x, org.y - p.y) / size + 0.5;
	vec2 q = abs(uv - 0.5);
	return max(smoothstep(-0.20, 0.45, p.z - org.z - shade_at(p.xy)), step(0.499, max(q.x, q.y)));
}
// the car's headlights at a point that looks along n
vec3 beams(vec3 p, vec3 n) {
	if (lamp < 0.01) return vec3(0.0);
	float c = cos(car.w), s = sin(car.w), e = 0.0;
	vec3 r = p - car.xyz;
	vec3 a = vec3(r.x * c + r.y * s, -r.x * s + r.y * c, r.z), m = vec3(n.x * c + n.y * s, -n.x * s + n.y * c, n.z);
	for (float k = -1.0; k < 2.0; k += 2.0) {
		vec3 v = a - vec3(lamps.x, lamps.y * k, lamps.z);
		float d = length(v);
		v /= max(d, 0.01);
		e += smoothstep(0.84, 0.99, dot(v, normalize(vec3(1.0, 0.05 * k, -0.035)))) * (0.42 + 0.58 * max(0.0, -dot(v, m))) / (1.0 + d * d * 0.0028);
	}
	return vec3(1.0, 0.80, 0.52) * 2.4 * lamp * e;
}
// in the dark one sees hardly any colour
vec3 dim(vec3 c) {
	float l = dot(c, vec3(0.30, 0.59, 0.11));
	return mix(c, l * vec3(0.72, 0.92, 1.35), 0.62 * lamp * (1.0 - smoothstep(0.015, 0.16, l)));
}
uniform float open_k = 1.0;    // (wider for a larger one)
float open_at(vec3 p) {      // the opening round the car, on the picture's plane
	vec2 d = vec2(p.x - who.x, (p.y - who.y) * SP + (p.z - who.z) * CP);
	return xray * (1.0 - smoothstep(3.6 * open_k, 7.5 * open_k, length(d * vec2(1.0, 1.25))));
}
// is what stands at q (seen from above) a part of the open house?
float gone(vec2 q) {
	vec2 r = q - home.xy;
	r = vec2(r.x * home.z + r.y * home.w, -r.x * home.w + r.y * home.z);
	return home_h.w * (1.0 - smoothstep(-0.2, 0.2, abs(r.x) - home_h.x)) * (1.0 - smoothstep(-0.2, 0.2, r.y - home_h.y)) * smoothstep(-0.2, 0.2, r.y + home_h.y + home_h.z);
}
uniform float keep = 0.0;      // 1: nothing hides it (the walking machine's hull: the woods under it stay whole)
// what is left of a point at p behind the trees, houses and fences seen in front of it
float seen(vec3 p) {
	vec2 uv = uv_of(p);
	float h = texture(hide_t, uv).r * hide_m;
	float before = smoothstep(0.1, 0.5, p.y - 0.25 - (texture(ground_y_t, uv).r - h)) * step(0.3, h);
	before *= 1.0 - gone(vec2(p.x, texture(ground_y_t, uv).r - h));
	return mix(1.0, max(open_at(p) * 0.85, keep), before);
}
