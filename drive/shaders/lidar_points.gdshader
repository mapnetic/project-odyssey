shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "lidar.gdshaderinc"
varying vec3 col;

float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(wp - CAMERA_POSITION_WORLD);
	float h = hash(wp * 7.0);
	POINT_SIZE = clamp(VIEWPORT_SIZE.y * 0.075 / max(d, 0.5), 1.3, 9.0) * mix(0.7, 1.15, h);
	col = mix(vec3(0.16, 0.34, 0.20), vec3(0.50, 0.68, 0.32), h);
	col = mix(col, vec3(0.20, 0.52, 0.46), step(0.86, hash(wp * 3.1)));
	col = mix(vec3(0.0), col, 0.45 + 0.75 * exp(-d / 120.0));
	col = far_off(warn(col, wp), d * 0.6);
}

void fragment() {
	vec2 q = POINT_COORD * 2.0 - 1.0;
	float r = dot(q, q);
	if (r > 1.0) discard;
	ALBEDO = col * (1.15 - 0.55 * r);
}
