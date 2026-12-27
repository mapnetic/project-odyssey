shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
uniform sampler2DArray pics : source_color, filter_linear_mipmap, repeat_enable;
varying flat vec4 what;                  // the picture, what it is, its house
varying flat vec3 nw;
varying vec3 tint;
varying vec3 wp;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	what = CUSTOM0;
	tint = COLOR.rgb;
	nw = NORMAL;
}

void fragment() {
	int k = int(what.y + 0.5);
	float pic = what.x;
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float d = length(eye);
	vec3 n = dot(nw, eye) < 0.0 ? -nw : nw;
	vec3 c = tint;
	vec3 tex = pic >= 0.0 ? texture(pics, vec3(UV.x, 1.0 - UV.y, pic)).rgb : vec3(1.0);
	c *= tex;
	if (k == 5) {
		float b = UV.x / 0.16, each = mix(hash(vec2(floor(b), 3.0)), 0.5, smoothstep(0.3, 1.0, fwidth(UV.x) / 0.16));
		if (pic > -2.5) {                                        // boards
			float gap = abs(fract(b) - 0.5) * 2.0;
			c = mix(c * 1.5, c * vec3(1.1, 1.0, 0.9) + 0.03, each) * mix(0.8, 1.35, each);
			c *= mix(1.0, 0.25, smoothstep(0.86, 0.97, gap) * (1.0 - smoothstep(0.10, 0.32, fwidth(UV.x) / 0.16)));
		} else if (pic > -3.5) {                                 // wire on its posts
			vec2 w = abs(fract(vec2(UV.x + UV.y, UV.x - UV.y) / 0.09) - 0.5) * 0.09;
			float net = 1.0 - smoothstep(0.4, 1.4, min(w.x, w.y) / max(fwidth(UV.x + UV.y), 1e-4));
			float post = 1.0 - smoothstep(0.025, 0.03, abs(fract(UV.x / 2.2 + 0.5) - 0.5) * 2.2);
			if (max(net * (1.0 - smoothstep(6.0, 25.0, d)), post) < 0.35) discard;
			c = mix(c, vec3(0.16, 0.15, 0.14), post);
		}
	}
	vec2 g = vec2(abs(nw.x) > abs(nw.z) ? wp.z : wp.x, wp.y);
	c = brush(c * 1.12, g, 1.2);
	if (k == 0 || k == 5) c *= mix(vec3(0.62, 0.60, 0.55), vec3(1.0), smoothstep(0.0, 1.0, UV.y * (k == 5 ? 1.2 : 3.0)));  // (damp at the foot)
	float out_ = k == 5 ? 0.4 : 0.85;                            // (what stands before it; its own eaves aside)
	float sun = sunny(wp + vec3(nw.x, 0.0, nw.z) * out_ + vec3(0.0, k == 1 ? 0.5 : 0.1, 0.0));
	vec3 col = c * lit_by(n, sun, wp);
	if (k == 2 && home_lit > 0.0) {                              // somebody is at home: each house has its own hour
		float who = hash(vec2(floor(what.z * 9973.0), 5.0)), room = hash(floor(wp.xz * 0.7) + who * 50.0);
		float on = smoothstep(0.0, 0.03, home_lit - who) * step(0.30, room);
		vec2 q = abs(UV - 0.5) * 2.0;
		float pane = pic >= 0.0 ? 1.0 - smoothstep(0.38, 0.80, max(tex.r, 0.0) - tex.b * 0.55) : 1.0;
		float edge = 1.0 - smoothstep(0.72, 0.84, max(q.x, q.y));
		col = mix(col, vec3(1.0, 0.47, 0.13) * mix(0.75, 1.35, room) * (0.75 + 0.4 * UV.y), on * pane * edge * smoothstep(0.0, 0.25, home_lit));
	}
	ALBEDO = shown(col, d);
}
