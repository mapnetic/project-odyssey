shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The road ahead, opened (scripts/way.gd): how far, and the road's y there, round the car, on a small picture of its own once a frame. Asked at
// every pixel of the screen it was thirteen pieces of road each time, over most of it where a road runs under trees all the way.
uniform vec4 way[14];
uniform vec4 way_box = vec4(0.0, 0.0, 1.0, 1.0);
uniform float way_y = 0.0;

void fragment() {
	vec2 q = mix(way_box.xy, way_box.zw, UV);
	float o = 0.0, y = way_y, best = 1e9;
	for (int i = 0; i < 13; i++) {
		vec4 a = way[i], b = way[i + 1];
		if (max(a.w, b.w) < 0.01) continue;
		vec2 l = b.xy - a.xy;
		float t = clamp(dot(q - a.xy, l) / max(dot(l, l), 0.01), 0.0, 1.0);
		float d = length((q - a.xy - l * t) * vec2(1.0, 1.2));
		o = max(o, mix(a.w, b.w, t) * (1.0 - smoothstep(3.0, 6.2, d)));
		if (d < best) { best = d; y = mix(a.z, b.z, t); }
	}
	COLOR = vec4(o, clamp((y - way_y) / 128.0 + 0.5, 0.0, 1.0), 0.0, 1.0);
}
