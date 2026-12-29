shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The car itself among the LiDAR's points (Adrian, 29 Dec 2026: "in third person... with the same details as in 2.5D"): the same model, its own colours,
// a plain light on it, each face's edge toward the eye a little brighter. The vertices' alpha: 1 as coloured, 0.8 the paint, 0.5 glass, 0.2 a tail light
uniform vec3 paint : source_color;
uniform float brake = 0.0;
varying vec3 wn;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 n = normalize(wn), eye = normalize(CAMERA_POSITION_WORLD - wp);
	if (dot(n, eye) < 0.0) n = -n;
	vec3 sun = normalize(vec3(-0.55, 0.62, 0.45));
	vec3 base = COLOR.rgb;
	float a = COLOR.a;
	if (a > 0.7 && a < 0.9) base *= paint;
	vec3 col = base * (mix(vec3(0.24, 0.25, 0.27), vec3(0.55, 0.62, 0.72), n.y * 0.5 + 0.5) + max(dot(n, sun), 0.0) * vec3(1.10, 1.0, 0.82));
	float shine = pow(max(dot(n, normalize(sun + eye)), 0.0), 50.0);
	if (a > 0.4 && a < 0.6) col = mix(vec3(0.02, 0.025, 0.03), vec3(0.20, 0.27, 0.34), 0.25 + 0.5 * max(n.y, 0.0)) + shine * 0.3;
	else if (a > 0.7 && a < 0.9) col += shine * 0.4;
	else if (a < 0.3) col += vec3(1.0, 0.06, 0.03) * max(brake, 0.12);
	col += vec3(0.10, 0.12, 0.13) * pow(1.0 - max(dot(n, eye), 0.0), 4.0);
	ALBEDO = pow(max(col, vec3(0.0)), vec3(0.62)) * 0.95;                  // (toned as the rest here: lidar.gdshaderinc)
}
