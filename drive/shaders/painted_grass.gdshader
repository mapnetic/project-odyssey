shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
// Tufts of grass that go with the eye: each has its place in a square that repeats, so that it stands still in the world
uniform sampler2D leaf_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D height_t : filter_linear, repeat_disable;
uniform sampler2D roads_t : filter_linear, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D light_t : filter_linear, repeat_disable;
uniform float zmin;
uniform vec4 win;
uniform float span = 56.0;
varying vec3 wp;
varying vec3 lit;

void vertex() {
	vec2 eye = CAMERA_POSITION_WORLD.xz;
	vec2 at = INSTANCE_CUSTOM.xy * span;
	at = eye + mod(at - eye + span * 0.5, span) - span * 0.5;
	vec2 uv = at / size + 0.5;
	vec2 s = textureLod(roads_t, uv, 0.0).rg * 255.0 / 40.0 - 3.2;
	float d = length(at - eye);
	float k = (1.0 - smoothstep(span * 0.32, span * 0.5, d)) * step(s.r, -0.55 - INSTANCE_CUSTOM.w) * step(s.g, -0.35 - 0.4 * INSTANCE_CUSTOM.w);
	k *= step(max(abs(uv.x - 0.5), abs(uv.y - 0.5)), 0.498);
	float a = INSTANCE_CUSTOM.z * 6.2832;
	wp = vec3(at.x, textureLod(height_t, uv, 0.0).r - zmin, at.y);
	if (home_h.w > 0.5 && at_home(wp)) k = 0.0;
	vec3 p = vec3(wp.x + org.x, org.y - wp.z, wp.y + org.z);
	vec2 m = vec2((p.x - win.x) / win.z, 1.0 - (p.y * 0.573576 + p.z * 0.819152 - win.y) / win.w);
	vec3 c = clamp(textureLod(under_t, m, 2.0).rgb / mix(0.42, 1.0, textureLod(light_t, m, 0.0).r), 0.0, 1.0);
	lit = meadow(c) * vec3(1.25, 1.35, 1.0) * lit_by(vec3(0.0, 1.0, 0.0), sunny(wp + vec3(0.0, 0.25, 0.0)) * 1.5, wp);
	wp += (vec3(cos(a), 0.0, sin(a)) * VERTEX.x * 0.42 + vec3(0.0, VERTEX.y * (0.12 + 0.20 * INSTANCE_CUSTOM.w) - 0.02, 0.0)) * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(leaf_t, vec2(0.8 + UV.x * 0.199, UV.y));
	if (t.a < 0.42) discard;
	ALBEDO = shown(lit * (0.55 + 0.75 * (1.0 - UV.y)), length(wp - CAMERA_POSITION_WORLD));
}
