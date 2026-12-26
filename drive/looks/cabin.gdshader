shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
#include "common.gdshaderinc"
uniform mat4 car_inv;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 q = (car_inv * vec4(wp, 1.0)).xyz;                      // forward, up, right
	vec3 c = COLOR.rgb;                                          // (as the LiDAR has it: dark faces, light edges)
	float edge = smoothstep(0.33, 0.45, max(c.r, max(c.g, c.b))) * step(max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)), 0.16);
	float own = step(0.045, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)));
	own *= 1.0 - step(0.835, q.x) - step(q.x, -1.345);
	float outside = max(step(0.835, q.x), step(q.x, -1.345));
	float shade = 0.55 + 2.6 * dot(mix(c, vec3(0.14), edge), vec3(0.333));
	vec3 base = look == 1 ? vec3(0.36, 0.22, 0.12) : vec3(0.185, 0.125, 0.088);                    // vinyl; a model's walnut
	vec3 paint = look == 1 ? vec3(0.78, 0.30, 0.08) : vec3(0.42, 0.150, 0.045);
	vec3 n = normalize(cross(dFdy(wp), dFdx(wp)));
	vec3 o = mix(mix(base, paint, outside) * shade, lin(c) * 1.7, own);
	o = mix(o, mix(base, paint, outside) * shade * (look == 1 ? 1.5 : 2.1) + 0.015, edge);
	if (look != 1) o = brush(o, q.xz * 3.0 + q.y, 1.0);
	else o *= 0.9 + 0.2 * noise(vec2(q.z * 160.0, q.x * 12.0 + q.y * 12.0));
	float glass = step(max(abs(q.y - 1.315) / 0.024, abs(q.z) / 0.097), 1.0) * step(q.x, 0.112) * step(0.10, q.x)
		+ step(max(abs(q.y - 0.97) / 0.046, abs(abs(q.z) - 0.90) / 0.074), 1.0) * step(q.x, 0.495) * step(0.48, q.x);
	vec3 seen = look == 0 ? mix(vec3(0.30, 0.22, 0.13), vec3(0.50, 0.62, 0.74), smoothstep(-0.2, 0.3, step(0.6, 0.0) + (q.y > 1.2 ? q.y - 1.318 : q.y - 0.985) * 14.0 + 0.1 * noise(q.zy * 60.0)))
		: look == 1 ? vec3(0.55, 0.66, 0.64) : vec3(0.05, 0.075, 0.16);
	o = mix(o, vec3(0.0), glass);
	ALBEDO = o;
	ROUGHNESS = 1.0;
	EMISSION = seen * glass;
	if (look == 2) EMISSION += o * vec3(1.0, 0.62, 0.30) * 2.2 * exp(-length(q - vec3(0.30, 0.80, -0.36)) * 4.0) * step(q.x, 0.83);
	NORMAL = normalize((VIEW_MATRIX * vec4(dot(n, CAMERA_POSITION_WORLD - wp) < 0.0 ? -n : n, 0.0)).xyz);
}
