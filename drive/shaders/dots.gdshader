shader_type spatial;
// what the LiDAR has of a thing the map does not know, laid on the map: its points, before it is painted (scripts/now.gd)
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never, depth_test_disabled;
#include "place.gdshaderinc"
uniform float dots = 0.0;    // 0..1: how many of them have come back
uniform float made = 0.0;    // 0..1: how much of it is painted already, over them
varying vec3 wp;
varying float on;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float mine = COLOR.r;
	on = step(mine, dots) * (1.0 - smoothstep(0.35, 1.0, made));
	on *= 0.75 + 0.25 * sin(TIME * 7.0 + mine * 40.0);
	POINT_SIZE = clamp(0.15 * PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x * 0.5, 2.0, 9.0);
}

void fragment() {
	float r = length(POINT_COORD * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.72, 0.30);
	ALPHA = on * (1.0 - smoothstep(0.6, 1.0, r)) * seen(place_of(wp) + vec3(0.0, -0.3, 0.0));
}
