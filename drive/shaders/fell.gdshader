shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// a tree that falls (scripts/fell.gd): a row of the picture, from one of its cells into the next
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 d;

void vertex() { d = INSTANCE_CUSTOM; }

void fragment() {
	vec2 q = clamp(UV, 0.004, 0.996);
	float f = floor(d.y);
	vec4 a = texture(map_t, (vec2(f, d.x) + q) / 8.0), b = texture(map_t, (vec2(min(f + 1.0, 7.0), d.x) + q) / 8.0);
	float k = smoothstep(0.25, 0.75, d.y - f);
	vec4 c = vec4(mix(a.rgb * a.a, b.rgb * b.a, k), mix(a.a, b.a, k));
	ALBEDO = c.rgb / max(c.a, 0.001);
	ALPHA = c.a * d.z;
}
