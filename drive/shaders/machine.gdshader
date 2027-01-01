shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_always;
#include "place.gdshaderinc"
// the walking machine as Blender made it (tools/machine.py): its paint, wear and dark corners from one picture, which way its surface looks from another;
// here the light alone: the sun and the sky the map was rendered under, the grass from below, the hull's shadow on its legs
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D look : hint_default_white, filter_linear_mipmap, repeat_disable;       // rgb: the normal in the piece's axes (x, y left, z up); a: its shine
uniform float stand = 0.0;     // the ground's height under it
uniform mat4 to_hull;          // the scene -> the hull's own axes
uniform float under = 0.0;     // 1: what the hull and the cover shade
uniform float tips = 0.0;      // 1: the legs' lower pieces, whose tips go into the ground:
uniform float soil[8];         // its height at each foot
uniform float coat[8];         // how far up from its tip each is muddy, m
uniform vec3 toe[8];           // and where that tip is (scene)
varying vec3 wp;
varying flat vec4 mired;
varying flat float floor_;
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	floor_ = tips > 0.5 ? soil[INSTANCE_ID % 8] : -1e6;
	mired = tips > 0.5 ? vec4(toe[INSTANCE_ID % 8], coat[INSTANCE_ID % 8]) : vec4(0.0);
	ax = normalize(MODEL_MATRIX[0].xyz);
	ay = normalize(MODEL_MATRIX[1].xyz);
	az = normalize(MODEL_MATRIX[2].xyz);
}

// how much of the sun a box lets by, softly
float past(vec3 a, vec3 d, vec3 mid, vec3 half_) {
	vec3 m = 1.0 / (d + vec3(1e-5)), n = m * (a - mid), k = abs(m) * half_;
	vec3 t1 = -n - k, t2 = -n + k;
	float near = max(max(t1.x, t1.y), t1.z), far = min(min(t2.x, t2.y), t2.z);
	return far < 0.0 ? 1.0 : 1.0 - smoothstep(-0.05, 0.12, far - max(near, 0.0));
}

void fragment() {
	vec3 p = place_of(wp);
	if (p.z < floor_) discard;
	vec4 t = texture(look, UV);
	vec3 o = normalize(t.rgb * 2.0 - 1.0);
	vec3 w = normalize(ax * o.x + ay * o.z - az * o.y);
	vec3 n = vec3(w.x, -w.z, w.y);
	vec3 base = texture(skin, UV).rgb;
	base = mix(vec3(dot(base, vec3(0.3, 0.6, 0.1))), base, 0.80) * 0.94;       // (nothing else on the map is as bright)
	if (mired.w > 0.05) {          // (the mud it stood in, still on it, its edge uneven)
		float far = distance(wp, mired.xyz), rough = dabs(vec2(p.x * 3.0 + far, p.z * 1.3));
		float on = 1.0 - smoothstep(-0.25, 0.1, far - mired.w * (0.78 + 0.3 * rough));
		base = mix(base, vec3(0.120, 0.082, 0.050) * (0.75 + 0.5 * rough), on * 0.94);
		t.a *= 1.0 - 0.8 * on;
	}
	float up = p.z - stand;
	vec3 foot = vec3(p.xy, stand);
	float lit = mix(smoothstep(0.1, 0.8, texture(light_t, uv_of(foot)).r), 1.0, smoothstep(5.0, 12.0, up));      // (it stands higher than what shades the ground)
	lit *= 1.0 - 0.85 * cloud_at(vec2(p.x, p.y * SP + stand * CP));
	if (under > 0.5) {
		vec3 a = (to_hull * vec4(wp, 1.0)).xyz;
		vec3 d = normalize((to_hull * vec4(to_sun.x, to_sun.z, -to_sun.y, 0.0)).xyz);
		lit *= min(past(a, d, vec3(-0.2, 0.0, 0.0), vec3(2.6, 0.45, 1.05)), past(a, d, vec3(2.85, 0.1, 0.0), vec3(0.6, 0.5, 0.72)));
		lit *= past(a, d, vec3(-1.3, 1.2, 0.0), vec3(2.2, 0.55, 0.9));
	}
	float s = max(dot(n, to_sun), 0.0);
	vec3 sky = mix(vec3(0.26, 0.26, 0.15), vec3(0.40, 0.48, 0.60), smoothstep(-0.7, 0.8, n.z));
	vec3 col = base * (sky + s * lit * vec3(1.72, 1.46, 1.08));
	vec3 eye = vec3(0.0, -CP, SP), hv = normalize(eye + to_sun), r = reflect(-eye, n);
	float glass = smoothstep(0.75, 0.95, t.a);
	col += mix(vec3(0.05, 0.06, 0.035), vec3(0.32, 0.42, 0.56), smoothstep(-0.2, 0.7, r.z)) * mix(0.05 * t.a, 0.55, glass);
	col += pow(max(dot(n, hv), 0.0), mix(12.0, 70.0, t.a)) * lit * t.a * vec3(1.0, 0.88, 0.68) * 0.22;
	col *= mix(0.70, 1.0, smoothstep(0.0, 1.6, up));             // (the grass closes in on its feet)
	if (tips > 0.5) col *= mix(0.72, 1.0, smoothstep(0.0, 0.8, p.z - floor_));        // (the grass's shade on it)
	if (water_box.z > 0.0) {                                                // (what of it stands in the stream)
		float d = water_at(p.xy) - p.z, mud = smoothstep(0.4, 2.2, flow_at(water_uv(p.xy)));
		col = mix(col, mix(vec3(0.040, 0.075, 0.070), vec3(0.152, 0.141, 0.104), mud), (1.0 - exp(-max(d, 0.0) * mix(1.6, 5.0, mud))) * 0.97);
		col += vec3(0.16, 0.17, 0.16) * (1.0 - smoothstep(0.0, 0.16, abs(d)));       // (its line round it)
	}
	ALBEDO = col;
	ALPHA = seen(p);
	if (floor_ > -1e5) {           // (in the ground: it is lost softly among the grass, a little more behind some blades than others)
		float blades = dabs(vec2(p.x * 22.0, p.z * 3.0)) * 0.6 + dabs(vec2(p.x * 9.0, 5.0)) * 0.4;
		ALPHA *= smoothstep(0.0, 1.0, (p.z - floor_) / 0.42 + 0.35 - 0.7 * blades);
	}
}
