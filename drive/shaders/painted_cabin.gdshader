shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
// The car from the seat (cabin.gd's own faces: dark, with light edges for the LiDAR), painted: vinyl, rust orange outside
uniform mat4 car_inv;
varying vec3 wp;
varying vec3 q;                          // forward, up, right in the car

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	q = (car_inv * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b));
	float edge = smoothstep(0.33, 0.45, hi) * step(hi - lo, 0.16);
	float outside = step(0.835, q.x) + step(q.x, -1.345);
	float own = step(0.045, hi - lo) * (1.0 - outside);
	float shade = 0.55 + 2.6 * dot(mix(c, vec3(0.14), edge), vec3(0.333));
	vec3 base = mix(vec3(0.27, 0.185, 0.130), vec3(0.36, 0.145, 0.055), outside);
	vec3 o = mix(base * shade, pow(c, vec3(2.2)) * 1.7, own);
	o = mix(o, base * shade * mix(1.42, 0.72, outside), edge);
	o = brush(o, vec2(q.x * 3.0 + q.y * 2.0, q.z * 3.0), 1.4);
	vec3 n = normalize(cross(dFdy(wp), dFdx(wp)));
	if (dot(n, CAMERA_POSITION_WORLD - wp) < 0.0) n = -n;
	float sun = sunny(wp + vec3(0.0, 0.3, 0.0)) * mix(0.24 + 0.40 * smoothstep(0.42, 0.75, q.x), 1.0, outside);
	vec3 col = o * lit_by(n, sun, wp) * mix(0.92, 1.0, outside);
	float glass = step(max(abs(q.y - 1.315) / 0.024, abs(q.z) / 0.097), 1.0) * step(q.x, 0.112) * step(0.10, q.x)
		+ step(max(abs(q.y - 0.97) / 0.046, abs(abs(q.z) - 0.90) / 0.074), 1.0) * step(q.x, 0.495) * step(0.48, q.x);
	float up = (q.y > 1.2 ? q.y - 1.318 : q.y - 0.985) * 14.0;
	col = mix(col, mix(vec3(0.20, 0.17, 0.10) * amb_c, haze_c * 0.45 + vec3(0.30, 0.45, 0.62) * amb_c, smoothstep(-0.10, 0.16, up)), glass);     // (no true mirror yet)
	col += o * vec3(1.0, 0.60, 0.28) * 0.75 * lamp * exp(-length(q - vec3(0.30, 0.80, -0.36)) * 4.0) * step(q.x, 0.83);    // (the dials' own light)
	ALBEDO = shown(col, 0.0);
}
