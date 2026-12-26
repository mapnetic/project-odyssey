shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "common.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable;
uniform sampler2D roads_t : filter_linear, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;      // the map's own ground
uniform sampler2D light_t : filter_linear, repeat_disable;                          // the shade painted on it, taken off
uniform float size;
uniform float zmin;
uniform vec3 org;
uniform vec4 win;                        // the picture's window: u0, v0, across, up
uniform float near_mesh = 1.0;

float h_at(vec2 uv) { return textureLod(height_t, uv, 0.0).r - zmin; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (near_mesh > 0.5) {
		wp.y = h_at(wp.xz / size + 0.5);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		vec2 uv = wp.xz / size + 0.5;
		float e = 1.5 / size;
		NORMAL = normalize(vec3(h_at(uv - vec2(e, 0.0)) - h_at(uv + vec2(e, 0.0)), 3.0, h_at(uv - vec2(0.0, e)) - h_at(uv + vec2(0.0, e))));
	} else NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 p = vec3(wp.x + org.x, org.y - wp.z, wp.y + org.z);                         // the place's metres
	vec2 m = vec2((p.x - win.x) / win.z, 1.0 - (p.y * 0.573576 + p.z * 0.819152 - win.y) / win.w);
	float d = length(wp - CAMERA_POSITION_WORLD);
	vec2 g = wp.xz;
	vec3 grass = vec3(0.135, 0.165, 0.050) * (0.7 + 0.6 * fbm(g / 40.0)) + vec3(0.05, 0.03, 0.0) * fbm(g / 90.0 + 5.0);
	if (near_mesh > 0.5) {
		vec3 u = texture(under_t, m).rgb;
		float l = texture(light_t, m).r;
		grass = clamp(u / mix(0.42, 1.0, l), 0.0, 1.0);
	}
	vec3 c = grass;
	float black = 0.0, lane = 0.0, line = 0.0, verge = 0.0;
	if (near_mesh > 0.5) {
		vec2 s = texture(roads_t, g / size + 0.5).rg * 255.0 / 40.0 - 3.2;
		float f = max(fwidth(wp.x) + fwidth(wp.z), 0.02);
		s += (fbm(g * 3.0) - 0.5) * 0.10;
		black = smoothstep(-f, f, s.r);
		lane = smoothstep(-0.35, 0.25, s.g + (fbm(g * 1.7) - 0.5) * 0.7) * (1.0 - black);
		line = 1.0 - smoothstep(0.05, 0.05 + f, abs(s.r - 0.32));
		verge = smoothstep(-1.1, -0.1, s.r + (fbm(g * 1.3) - 0.5) * 0.9) * (1.0 - black);
	}
	if (look == 1) {
		c = mix(vec3(0.34, 0.42, 0.17), vec3(0.42, 0.46, 0.20), step(0.5, fbm(g / 9.0)));
		c = mix(c, vec3(0.62, 0.52, 0.36), max(lane, verge * 0.9));
		c = mix(c, vec3(0.20, 0.205, 0.22), black);
		c = mix(c, vec3(0.86, 0.82, 0.72), line);
		c *= 0.94 + 0.12 * noise(g * 60.0) * (1.0 - smoothstep(3.0, 14.0, d));
	} else {
		c = brush(grass * 1.15, g, mix(1.3, 6.0, smoothstep(20.0, 200.0, d)));
		vec3 dust = vec3(0.30, 0.235, 0.155) * (0.7 + 0.6 * fbm(g * 2.5));
		c = mix(c, dust, max(lane, verge * 0.85));
		vec3 tar = vec3(0.135, 0.128, 0.126) * (0.72 + 0.5 * fbm(g * 0.8) + 0.25 * fbm(g * 9.0));
		tar = mix(tar, vec3(0.080), smoothstep(0.62, 0.66, fbm(g * 0.55 + 31.0)) * 0.5);           // (patches)
		float crack = abs(fbm(g * 0.9 + 11.0) - 0.5);
		tar *= mix(0.45, 1.0, smoothstep(0.0, 0.012, crack));
		c = mix(c, tar, black);
		c = mix(c, vec3(0.62, 0.59, 0.50), line * (0.55 + 0.45 * noise(g * 7.0)));
		if (look == 2) c *= vec3(0.70, 0.84, 1.05);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
	if (near_mesh < 0.5) { vec3 n = normalize(cross(dFdy(wp), dFdx(wp))); NORMAL = normalize((VIEW_MATRIX * vec4(n * sign(n.y), 0.0)).xyz); }
}
