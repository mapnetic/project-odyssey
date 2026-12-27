shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable;
uniform sampler2D roads_t : filter_linear, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;      // the map's own ground
uniform sampler2D light_t : filter_linear, repeat_disable;                           // the shade painted on it, taken off
uniform float zmin;
uniform vec4 win;                        // the picture's window: u0, v0, across, up
uniform float near_mesh = 1.0;
varying vec3 wp;
varying vec3 nw;

float h_at(vec2 uv) { return textureLod(height_t, uv, 0.0).r - zmin; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = vec3(0.0, 1.0, 0.0);
	if (near_mesh > 0.5) {
		vec2 uv = wp.xz / size + 0.5;
		wp.y += h_at(uv);                // (under it: the skirt)
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		float e = 1.5 / size;
		nw = normalize(vec3(h_at(uv - vec2(e, 0.0)) - h_at(uv + vec2(e, 0.0)), 3.0, h_at(uv - vec2(0.0, e)) - h_at(uv + vec2(0.0, e))));
	}
}

// the car's own shade: how much of the way to the light goes through its two boxes
float under_car(vec3 at) {
	vec3 q = (car_back * vec4(at, 1.0)).xyz, v = mat3(car_back) * to_sun;
	v = mix(v, vec3(1e-4), lessThan(abs(v), vec3(1e-4)));
	float in_ = 0.0;
	for (int i = 0; i < 2; i++) {
		vec3 lo = i == 0 ? vec3(-2.12, 0.28, -0.80) : vec3(-1.15, 0.80, -0.64), hi = i == 0 ? vec3(2.12, 0.86, 0.80) : vec3(0.55, 1.40, 0.64);
		vec3 a = (lo - q) / v, b = (hi - q) / v, n0 = min(a, b), n1 = max(a, b);
		in_ = max(in_, min(n1.x, min(n1.y, n1.z)) - max(0.0, max(n0.x, max(n0.y, n0.z))));
	}
	return 1.0 - smoothstep(0.0, 0.35, in_);
}

void fragment() {
	if (home_h.w > 0.5 && at_home(wp)) discard;
	vec2 g = wp.xz;
	float d = length(wp - CAMERA_POSITION_WORLD);
	vec3 big = texture(noise_t, g / 160.0).rgb, mid = texture(noise_t, g / 23.0).rgb, fine = texture(noise_t, g / 5.0).rgb;
	vec3 n = normalize(nw), c;
	float sun = 1.0;
	if (near_mesh > 0.5) {
		vec3 p = vec3(wp.x + org.x, org.y - wp.z, wp.y + org.z);
		vec2 m = vec2((p.x - win.x) / win.z, 1.0 - (p.y * 0.573576 + p.z * 0.819152 - win.y) / win.w);
		c = clamp(texture(under_t, m).rgb / mix(0.42, 1.0, texture(light_t, m).r), 0.0, 1.0) * 1.15;
		c = brush(meadow(c), g, mix(1.3, 5.0, smoothstep(20.0, 160.0, d)));
		vec2 s = texture(roads_t, g / size + 0.5).rg * 255.0 / 40.0 - 3.2;
		float f = max(fwidth(wp.x) + fwidth(wp.z), 0.02);
		s += (fine.r - 0.5) * 0.14;
		float black = smoothstep(-f, f, s.r);
		float lane = smoothstep(-0.35, 0.25, s.g + (mid.b - 0.5) * 0.7) * (1.0 - black);
		float verge = smoothstep(-1.1, -0.1, s.r + (mid.b - 0.5) * 0.9) * (1.0 - black);
		float line = 1.0 - smoothstep(0.05, 0.05 + f, abs(s.r - 0.32));
		c = mix(c, vec3(0.30, 0.235, 0.155) * (0.65 + 0.7 * fine.r) * (0.8 + 0.4 * mid.g), max(lane, verge * 0.85));
		vec3 tar = vec3(0.158, 0.146, 0.138) * (0.70 + 0.42 * mid.r + 0.22 * fine.b) * mix(1.0, 0.72, smoothstep(0.70, 0.73, big.b));
		tar *= mix(1.0, 0.82, exp(-pow((s.r - 1.6) * 2.2, 2.0)) * 0.8);                 // (where the wheels go)
		c = mix(c, tar, black);
		c = mix(c, vec3(0.62, 0.59, 0.50), line * (0.35 + 0.65 * fine.r));
		sun = sunny(wp + vec3(0.0, 0.05, 0.0));
		if (d < 25.0) sun *= under_car(wp);
	} else {
		c = brush(vec3(0.120, 0.150, 0.045) * (0.7 + 0.6 * big.r) + vec3(0.05, 0.03, 0.0) * big.b, g, 5.0);
		n = normalize(cross(dFdy(wp), dFdx(wp)));
		n *= sign(n.y);
	}
	ALBEDO = shown(c * lit_by(n, sun, wp), d);
}
