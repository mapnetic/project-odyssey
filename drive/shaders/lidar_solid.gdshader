shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "lidar.gdshaderinc"
#include "painted.gdshaderinc"
uniform float painted = 0.0;         // 1: as the painted view draws it, in its own colours
// UV, UV2.x: the metres to the face's edges; UV2.y: what it is (tools/lidar.py)
uniform float spent = 0.0;           // (searched: no longer amber)
varying vec3 wp;
varying flat float kind;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kind = UV2.y;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float d = length(eye);
	if (dot(n, eye) < 0.0) n = -n;
	int k = int(kind + 0.5);
	if (painted > 0.5) {
		vec2 pg = abs(n.y) > 0.75 ? wp.xz : vec2(abs(n.x) > abs(n.z) ? wp.z : wp.x, wp.y);
		vec3 c = brush(COLOR.rgb, pg * 1.7, 1.0);
		if (at_home(wp)) {                                       // (inside: the light from the windows)
			c = k == 2 ? vec3(1.1, 0.86, 0.56) : mix(COLOR.rgb, c, 0.35) * (vec3(0.98, 0.84, 0.68) * (0.80 + 0.22 * n.y + 0.16 * n.x));
		} else c *= lit_by(n, sunny(wp + n * 0.35 + vec3(0.0, 0.1, 0.0)), wp);
		if (k == 7) c += vec3(0.16, 0.075, 0.012) * (1.0 - spent);     // (not searched yet: a little warmer)
		ALBEDO = shown(c, d);
	} else {
	float e = min(min(UV.x, UV.y), UV2.x);
	float f = max(fwidth(e), 1e-4);
	float edge = 1.0 - smoothstep(0.5, 1.6, e / f);
	float light = clamp(0.42 + 0.58 * dot(n, normalize(vec3(-0.55, 0.62, 0.45))), 0.15, 1.0);
	vec3 base = vec3(0.34, 0.31, 0.265);
	if (k == 1) base = vec3(0.27, 0.225, 0.195);
	if (k == 2) base = vec3(0.045, 0.060, 0.075);
	if (k == 3) base = vec3(0.13, 0.105, 0.085);
	if (k == 4) base = vec3(0.25, 0.23, 0.20);
	if (k >= 5) base = vec3(0.19, 0.18, 0.155);
	if (k == 7) base = mix(vec3(0.30, 0.19, 0.06), vec3(0.19, 0.18, 0.155), spent);
	vec3 col = base * light;
	vec2 g = abs(n.y) > 0.75 ? wp.xz : vec2(abs(n.x) > abs(n.z) ? wp.z : wp.x, wp.y);
	float pt = scan(g, 0.25) * exp(-d / 70.0);
	if (k != 2) col = mix(col, vec3(0.75, 0.70, 0.58), pt * 0.45);
	float a = 1.0;
	if (k == 5) {                                                // boards: a gap between them, near
		float b = abs(fract(g.x / 0.16) - 0.5) * 2.0;
		col *= mix(1.0, 0.45, smoothstep(0.75, 0.95, b) * (1.0 - smoothstep(12.0, 30.0, d)));
	} else if (k == 6) {                                         // wire: its lines alone
		vec2 w = abs(fract(vec2(g.x + wp.y, g.x - wp.y) / 0.35) - 0.5) * 0.35;
		float net = 1.0 - smoothstep(0.4, 1.4, min(w.x, w.y) / max(fwidth(g.x + wp.y), 1e-4));
		net *= 1.0 - smoothstep(10.0, 25.0, d);
		a = max(edge, net * 0.6);
		if (a < 0.3) discard;
	}
	vec3 rim = k == 1 || k == 0 ? vec3(0.93, 0.87, 0.74) : k == 2 ? vec3(0.62, 0.70, 0.74) : vec3(0.66, 0.60, 0.48);
	if (k == 7) rim = mix(vec3(1.0, 0.62, 0.14), vec3(0.66, 0.60, 0.48), spent);
	float keep = k <= 1 ? 1.0 : 1.0 - smoothstep(40.0, 110.0, d); // (far off, the walls' and roofs' lines alone)
	col = mix(col, rim, edge * keep * (k <= 1 ? 0.9 : 0.7));
	ALBEDO = far_off(warn(col, wp), d);
	}
}
