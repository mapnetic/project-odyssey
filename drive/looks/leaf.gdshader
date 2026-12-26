shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "common.gdshaderinc"
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 org;
uniform vec4 win;
uniform float grass = 0.0;
varying vec3 nw;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nw = NORMAL;
	if (grass > 0.5) {
		vec3 p = vec3(wp.x + org.x, org.y - wp.z, wp.y + org.z);
		vec2 m = vec2((p.x - win.x) / win.z, 1.0 - (p.y * 0.573576 + p.z * 0.819152 - win.y) / win.w);
		COLOR.rgb *= textureLod(under_t, m, 2.0).rgb * 1.5 * (0.55 + 0.65 * (1.0 - fract(UV.y * 0.999)));
	}
}

void fragment() {
	vec2 q = fract(UV);
	float tile = floor(UV.x);
	if (tile < 8.0) {
		float a = 0.0;
		if (tile > 3.5) {                                     // blades
			float x = q.x * 7.0, i = floor(x), h = hash(vec2(i, floor(wp.x * 2.0) + floor(wp.z * 2.0)));
			float y = 1.0 - q.y;
			a = step(abs(fract(x) - 0.5 + (h - 0.5) * y * 0.7), 0.42 * (1.0 - y / (0.45 + 0.55 * h)));
		} else {                                              // a cluster of leaves, as dabs of a brush
			for (int i = 0; i < 9; i++) {
				float t = float(i) * 2.4 + tile * 1.7, r = 0.12 + 0.30 * sqrt(float(i) / 9.0);
				vec2 o = q - 0.5 - vec2(cos(t), sin(t)) * r;
				float an = t * 1.9 + tile;
				o = vec2(o.x * cos(an) + o.y * sin(an), -o.x * sin(an) + o.y * cos(an));
				a = max(a, step(length(o * vec2(1.0, 2.0)), 0.135));
			}
		}
		if (a < 0.5) discard;
	}
	vec3 c = COLOR.rgb;
	if (look == 0) c *= grass > 0.5 ? vec3(0.95, 1.0, 0.72) * 0.62 : vec3(0.92, 1.06, 0.72) * 1.05;
	if (look == 2) c *= vec3(0.62, 0.85, 1.0);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	if (look == 0 && tile < 8.0) BACKLIGHT = c * vec3(0.9, 1.0, 0.35) * (grass > 0.5 ? 0.35 : 0.55);                       // (the sun through the leaves)
}
