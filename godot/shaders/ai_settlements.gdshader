shader_type canvas_item;
// The AI's settlements (ai_layer.gd): the built-up areas' tiles (grey: 1, built up) drawn on the map's own frame as a
// faint fill with a fine edge (where the tile crosses a half, about a screen pixel wide whatever the zoom), only over
// the ground scanned when it was computed (cover: the radar's mask then).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 fill : source_color = vec4(0.80, 0.62, 1.0, 0.16);
uniform vec4 edge : source_color = vec4(0.86, 0.72, 1.0, 0.9);
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	float f = texture(TEXTURE, UV).r;
	float w = max(fwidth(f), 1e-4);
	float line = 1.0 - smoothstep(0.6, 1.4, abs(f - 0.5) / w);
	float inside = smoothstep(0.4, 0.6, f);
	vec4 c = mix(vec4(fill.rgb, fill.a * inside), vec4(edge.rgb, edge.a), line);
	COLOR = vec4(c.rgb, c.a * smoothstep(0.3, 0.7, s));
}
