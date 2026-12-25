shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "lidar.gdshaderinc"
uniform sampler2D height_t : filter_linear, repeat_disable;     // the place's ground (m), and its roads
uniform sampler2D roads_t : filter_linear, repeat_disable;
uniform float size;
uniform float zmin;
uniform vec3 org;
uniform vec4 home;                                              // (no ground in the house one is in)
uniform vec4 home_h;
uniform float near_mesh = 1.0;                                  // 0: the relief round it, its corners as they are
varying vec3 wp;

float h_at(vec2 uv) { return textureLod(height_t, uv, 0.0).r - zmin; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (near_mesh > 0.5) {
		wp.y = h_at(wp.xz / size + 0.5);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}

void fragment() {
	vec2 q = vec2(wp.x + org.x, org.y - wp.z) - home.xy;
	q = abs(vec2(q.x * home.z + q.y * home.w, -q.x * home.w + q.y * home.z));
	if (home_h.w > 0.5 && q.x < home_h.x - 1.1 && q.y < home_h.y - 1.1) discard;
	vec3 n;
	vec2 uv = wp.xz / size + 0.5;
	if (near_mesh > 0.5) {
		float e = 1.5 / size;
		n = normalize(vec3(h_at(uv - vec2(e, 0.0)) - h_at(uv + vec2(e, 0.0)), 3.0, h_at(uv - vec2(0.0, e)) - h_at(uv + vec2(0.0, e))));
	} else {
		n = normalize(cross(dFdy(wp), dFdx(wp)));
		n *= sign(n.y);
	}
	float d = length(wp - CAMERA_POSITION_WORLD);
	float light = clamp(0.35 + 0.75 * dot(n, normalize(vec3(-0.55, 0.55, -0.55))), 0.0, 1.2);
	vec3 col = mix(vec3(0.030, 0.040, 0.050), vec3(0.085, 0.108, 0.128), light);
	float pt = scan(wp.xz, 0.5) * (0.35 + 0.65 * exp(-d / 60.0));
	if (near_mesh > 0.5) {
		vec2 s = texture(roads_t, uv).rg * 255.0 / 40.0 - 3.2;
		float f = max(fwidth(wp.x) + fwidth(wp.z), 0.02);
		float black = smoothstep(-f, f, s.r), lane = smoothstep(-f, f, s.g) * (1.0 - black);
		col = mix(col, vec3(0.050, 0.054, 0.062), black);                    // the asphalt gives little back
		col = mix(col, vec3(0.150, 0.150, 0.142), lane);
		pt *= 1.0 - 0.75 * black;
		float edge = (1.0 - smoothstep(0.06, 0.06 + f, abs(s.r - 0.25)));
		float kerb = (1.0 - smoothstep(0.05, 0.05 + f, abs(s.g - 0.10))) * (1.0 - black);
		col = mix(col, vec3(0.62, 0.58, 0.48), edge * 0.75);
		col = mix(col, vec3(0.42, 0.40, 0.34), kerb * 0.55);
	}
	col = mix(col, vec3(0.30, 0.42, 0.44), pt * 0.8);
	float lines = abs(fract(wp.y / 5.0 + 0.5) - 0.5) * 5.0 / max(fwidth(wp.y), 1e-3);
	col = mix(col, vec3(0.02, 0.026, 0.034), (1.0 - smoothstep(0.0, 1.3, lines)) * 0.55 * smoothstep(30.0, 90.0, d));
	ALBEDO = far_off(col, d);
}
