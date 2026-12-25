shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_always;
#include "place.gdshaderinc"
uniform vec3 to_sun;
uniform float brake;
uniform float indoor = 0.0;
uniform vec3 paint : source_color;
varying vec3 wp;
varying vec3 wn;
varying float up;
varying flat float foot_z;
// the vertices' colours; their alpha says what they are: 1 as coloured, 0.8 the paint, 0.5 glass, 0.2 a tail light

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	up = VERTEX.y;
	foot_z = MODEL_MATRIX[3].y + org.z;
}

void fragment() {
	vec3 p = place_of(wp);
	vec3 n = normalize(wn);
	n = vec3(n.x, -n.z, n.y);
	vec3 base = COLOR.rgb;
	float a = COLOR.a;
	if (a > 0.7 && a < 0.9) base *= paint;
	vec3 foot = vec3(p.xy, foot_z);
	float lit = texture(light_t, uv_of(foot)).r;
	lit = mix(smoothstep(0.1, 0.8, lit), 0.62, indoor);
	vec3 eye = vec3(0.0, -CP, SP);
	float s = max(dot(n, to_sun), 0.0);
	vec3 sky = mix(vec3(0.20, 0.20, 0.15), vec3(0.42, 0.50, 0.60), n.z * 0.5 + 0.5);
	vec3 col = base * (sky * mix(0.75, 1.0, lit) + s * lit * vec3(1.45, 1.30, 1.05));
	if (indoor > 0.5) col = base * (0.62 + 0.38 * dot(n, normalize(vec3(-0.35, -0.55, 0.75)))) * vec3(1.0, 0.96, 0.88);
	vec3 hv = normalize(eye + to_sun);
	if (a > 0.4 && a < 0.6) {                    // glass: the sky in it
		col = mix(vec3(0.02, 0.025, 0.03), vec3(0.30, 0.38, 0.46), 0.25 + 0.55 * max(n.z, 0.0)) * mix(0.55, 1.0, lit);
		col += pow(max(dot(n, hv), 0.0), 30.0) * lit * 0.25;
	} else if (a > 0.7 && a < 0.9) {
		col += pow(max(dot(n, hv), 0.0), 60.0) * lit * 0.5;
	} else if (a < 0.3) {
		col += vec3(1.0, 0.06, 0.03) * brake;
	}
	col *= mix(mix(0.55, 1.0, smoothstep(0.15, 0.7, up)), 1.0, indoor);
	ALBEDO = col;
	ALPHA = seen(p);
}
