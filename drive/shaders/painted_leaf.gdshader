shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
// The crowns: cards of painted leaves. COLOR: the tree's green times how deep in the crown the card is; UV.x over 5: bark
uniform sampler2D leaf_t : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;
varying vec3 lit;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float sun = sunny(wp + n * 0.4 + vec3(0.0, 0.8, 0.0));       // (a look a corner is enough for a crown)
	vec3 c = UV.x > 5.0 ? vec3(0.13, 0.10, 0.075) : COLOR.rgb * vec3(0.94, 1.06, 0.72) * 1.35;
	vec3 through = sun_c * vec3(0.55, 0.75, 0.25) * max(0.0, 0.35 - 0.65 * dot(n, to_sun)) * sun * (UV.x > 5.0 ? 0.0 : 0.55);
	lit = c * (lit_by(n, sun, wp) + through);
}

void fragment() {
	vec4 t = vec4(0.77, 0.77, 0.77, 1.0);
	if (UV.x < 5.0) {
		t = texture(leaf_t, vec2(UV.x / 5.0, UV.y));
		if (t.a < 0.42) discard;
	}
	ALBEDO = shown(lit * t.rgb * 1.5, length(wp - CAMERA_POSITION_WORLD));
}
