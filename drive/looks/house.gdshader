shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "common.gdshaderinc"
uniform sampler2DArray pics : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat vec4 what;                  // picture, kind, house, -
varying vec3 tint;
varying vec3 nw;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	what = CUSTOM0;
	tint = CUSTOM1.rgb;
	nw = NORMAL;
}

void fragment() {
	float pic = what.x;
	int k = int(what.y + 0.5);
	vec2 g = vec2(abs(nw.x) > abs(nw.z) ? wp.z : wp.x, wp.y);
	vec3 c = tint;
	if (pic >= 0.0) c = texture(pics, vec3(UV.x, 1.0 - UV.y, pic)).rgb * tint;
	float board = abs(fract(UV.x / 0.16) - 0.5) * 2.0;
	float each = hash(vec2(floor(UV.x / 0.16), 3.0));
	float d = length(wp - CAMERA_POSITION_WORLD);
	if (pic < -2.5 && pic > -3.5) {
		vec2 w = abs(fract(vec2(UV.x + UV.y, UV.x - UV.y) / 0.09) - 0.5) * 0.09;
		float net = 1.0 - smoothstep(0.4, 1.4, min(w.x, w.y) / max(fwidth(UV.x + UV.y), 1e-4));
		float post = 1.0 - smoothstep(0.025, 0.03, abs(fract(UV.x / 2.2 + 0.5) - 0.5) * 2.2);
		if (max(net * (1.0 - smoothstep(6.0, 25.0, d)), post) < 0.35) discard;
		c = mix(c, vec3(0.16, 0.15, 0.14), post);
	}
	if (pic < -1.5 && pic > -2.5) {
		c = mix(c, c * vec3(0.95, 0.9, 0.85) + 0.02, each) * mix(0.75, 1.2, each);
		c *= mix(1.0, 0.25, smoothstep(0.86, 0.97, board) * (1.0 - smoothstep(18.0, 45.0, d)));
	}
	vec3 glow = vec3(0.0);
	if (look == 0) {
		c = brush(c * 1.12, g, 1.2);
		if (k == 0 || k == 5) c *= mix(vec3(0.62, 0.60, 0.55), vec3(1.0), smoothstep(0.0, 1.0, UV.y * (k == 5 ? 1.2 : 3.0)));      // (damp at the foot)
		if (k == 2) glow = vec3(0.9, 0.42, 0.10) * 0.55 * step(0.70, hash(floor(wp.xz * 0.7) + what.z)) * (1.0 - smoothstep(0.55, 0.9, max(c.r, c.b)));
	} else if (look == 1) {
		float warm = what.z;
		if (k == 0) c = mix(vec3(0.80, 0.72, 0.58), mix(vec3(0.78, 0.60, 0.44), vec3(0.62, 0.70, 0.66), step(0.5, fract(warm * 7.0))), step(0.45, warm));
		if (k == 1) c = mix(vec3(0.60, 0.20, 0.11), vec3(0.42, 0.24, 0.15), step(0.6, fract(warm * 5.0))) * (0.93 + 0.14 * step(0.5, fract(UV.y * 5.0)));
		if (k == 2) { vec2 q = abs(UV - 0.5) * 2.0; c = mix(vec3(0.16, 0.22, 0.25), vec3(0.88, 0.84, 0.74), max(step(0.78, max(q.x, q.y)), step(min(q.x, abs(q.y - 0.3)), 0.07))); }
		if (k == 3) c = vec3(0.30, 0.17, 0.09);
		if (k == 4) c = vec3(0.70, 0.62, 0.50);
		if (k == 5) c = vec3(0.50, 0.34, 0.20) * mix(0.85, 1.12, each) * mix(1.0, 0.4, smoothstep(0.88, 0.97, board) * (1.0 - smoothstep(18.0, 45.0, d)));
		c *= 0.95 + 0.10 * noise(g * 90.0) * (1.0 - smoothstep(3.0, 14.0, d));                       // (the card's grain)
	} else {
		c = brush(c, g, 1.2) * vec3(0.75, 0.85, 1.05);
		if (k == 2) {
			float on = step(0.42, hash(floor(wp.xz * 0.45) + what.z));
			vec2 q = abs(UV - 0.5) * 2.0;
			float pane = (1.0 - smoothstep(0.62, 0.70, max(q.x, q.y))) * smoothstep(0.04, 0.09, abs(UV.x - 0.5) * 2.0);
			float curtain = 0.62 + 0.38 * smoothstep(0.1, 0.6, 1.0 - q.x) + 0.12 * sin(UV.x * 60.0);
			glow = vec3(1.0, 0.40, 0.09) * 1.9 * on * pane * curtain;
			c = mix(c, vec3(0.02, 0.03, 0.05), pane);
		}
	}
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(dot(nw, CAMERA_POSITION_WORLD - wp) < 0.0 ? -nw : nw, 0.0)).xyz);
}
