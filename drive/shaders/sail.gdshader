shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "place.gdshaderinc"
// the skin between the walking machine's legs when it glides (scripts/glide.gd): a light cloth with its seams, an orange hem; the sun through it
varying vec3 wp;
varying vec3 nn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nn = NORMAL;
}

void fragment() {
	vec3 p = place_of(wp);
	vec3 n = normalize(vec3(nn.x, -nn.z, nn.y));
	if (n.z < 0.0) n = -n;
	vec3 base = vec3(0.47, 0.42, 0.31);
	float rib = abs(fract(UV.x * 3.0 + 0.5) - 0.5) / max(fwidth(UV.x * 3.0), 1e-4);
	float band = abs(fract(UV.y * 5.0 + 0.5) - 0.5) / max(fwidth(UV.y * 5.0), 1e-4);
	base *= mix(0.70, 1.0, smoothstep(0.3, 1.4, rib)) * mix(0.82, 1.0, smoothstep(0.3, 1.2, band));
	base *= 0.93 + 0.14 * dab(floor(vec2(UV.x * 3.0, UV.y * 5.0)) + 3.0);
	base = mix(base, vec3(0.42, 0.13, 0.035), smoothstep(0.045, 0.02, min(UV.x, 1.0 - UV.x)) * 0.8);
	float lit = 1.0 - 0.85 * cloud_at(vec2(p.x, p.y * SP + p.z * CP));
	float s = max(dot(n, to_sun), 0.0);
	vec3 sky = mix(vec3(0.24, 0.25, 0.17), vec3(0.38, 0.45, 0.56), smoothstep(-0.2, 0.9, n.z));
	vec3 col = base * (sky + lit * (s * vec3(1.55, 1.32, 0.98) + 0.10));
	vec3 hv = normalize(vec3(0.0, -CP, SP) + to_sun);
	col += pow(max(dot(n, hv), 0.0), 14.0) * lit * vec3(0.10, 0.09, 0.07);
	ALBEDO = col;
}
