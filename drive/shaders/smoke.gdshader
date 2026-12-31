shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_never, depth_test_disabled;
// a puff of a chimney's smoke (scripts/plan.gd): over the forest behind it, whose trees would cut it in strips

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(1.0, 0.15, r);
}
