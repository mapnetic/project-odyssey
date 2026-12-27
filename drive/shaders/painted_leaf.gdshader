shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
// The crowns: cards of painted leaves. COLOR: the tree's green times how deep in the crown the card is; UV.x over 5: bark
uniform sampler2D leaf_t : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 lit;                        // as shown, but for the leaf's own strokes
varying float bark;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float sun = sunny(wp + n * 0.4 + vec3(0.0, 0.8, 0.0));       // (a look a corner is enough for a crown)
	vec3 c = UV.x > 5.0 ? vec3(0.13, 0.10, 0.075) : COLOR.rgb * vec3(0.94, 1.06, 0.72) * 1.35;
	vec3 through = sun_c * vec3(0.55, 0.75, 0.25) * max(0.0, 0.35 - 0.65 * dot(n, to_sun)) * sun * (UV.x > 5.0 ? 0.0 : 0.55);
	vec3 eye = CAMERA_POSITION_WORLD - wp;
	float d = length(eye);
	bark = step(5.0, UV.x);
	lit = shown(c * (lit_by(n, sun, wp) + through) * 1.155, d);  // (once a corner, not once a pixel: trees were half the picture's cost)
	vec3 from = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(0.0, 0.64, 0.0, 1.0)).xyz;
	if (bark < 0.5 && dot(n, from) < -0.40 * length(from)) VERTEX = vec3(0.0);   // (the crown's far side: the near one hides it)
}

void fragment() {
	vec3 t = vec3(1.0);
	if (bark < 0.5) {
		vec4 l = texture(leaf_t, vec2(UV.x / 5.0, UV.y));
		if (l.a < 0.42) discard;
		t = l.rgb * 1.3;
	}
	ALBEDO = lit * t;
}
