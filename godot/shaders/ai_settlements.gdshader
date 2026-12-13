shader_type canvas_item;
// The AI's settlements (ai_layer.gd): the built-up areas' tiles (grey: 1, built up) drawn on the map's own frame as a
// faint fill with a fine edge (where the tile crosses a half, about a screen pixel wide whatever the zoom) and,
// inside, a speckle of bright points on a 10 m lattice fixed to the ground (what a 10 m radar makes of houses: likely
// dwellings, none of them on its own); far off, where a point would be under a screen pixel, their mean instead (no
// shimmer). Only over the ground scanned when it was computed (cover: the radar's mask then).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 fill : source_color = vec4(0.80, 0.62, 1.0, 0.14);
uniform vec4 edge : source_color = vec4(0.86, 0.72, 1.0, 0.9);
uniform vec4 speck : source_color = vec4(0.97, 0.93, 1.0, 1.0);
uniform vec2 cell = vec2(10.0, 5.74);   // the map's px of 10 m of ground (across; along: 10 m x sin 35)
uniform float most = 0.35;              // the share of cells lit, deep in a town
varying vec2 p;

void vertex() {
	p = VERTEX;
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	float f = texture(TEXTURE, UV).r;
	float w = max(fwidth(f), 1e-4);
	float line = 1.0 - smoothstep(0.6, 1.4, abs(f - 0.5) / w);
	float inside = smoothstep(0.4, 0.6, f);
	vec2 g = p / cell;
	vec2 c = floor(g);
	float block = 0.4 + 1.2 * hash(floor(c / 4.0) + 41.0);        // (clusters: some blocks thicker than others)
	float lit = step(hash(c), most * block * smoothstep(0.5, 1.0, f));
	vec2 off = vec2(hash(c + 3.0), hash(c + 7.0)) - 0.5;      // (each point off its cell's middle, its own size)
	float rad = 0.35 + 0.5 * hash(c + 11.0);
	vec2 d = (fract(g) - 0.5 - off * 0.5) * 2.0;
	float dot_ = lit * (1.0 - smoothstep(rad * 0.6, rad, length(d))) * (0.4 + 0.6 * pow(hash(c + 17.0), 0.6));
	float px = length(fwidth(g));                             // (cells a screen pixel: near, small)
	float near = 1.0 - smoothstep(0.25, 0.6, px);
	float spk = mix(most * 0.25 * smoothstep(0.5, 1.0, f), dot_, near);
	vec4 col = vec4(fill.rgb, fill.a * inside);
	col = mix(col, vec4(0.05, 0.03, 0.08, 0.35), (1.0 - lit) * near * 0.5 * inside);   // (the gaps: darker)
	col = mix(col, vec4(speck.rgb, 1.0), spk * speck.a * inside);
	col.a = max(col.a, spk * speck.a * inside);
	col = mix(col, vec4(edge.rgb, edge.a), line);
	COLOR = vec4(col.rgb, col.a * smoothstep(0.3, 0.7, s));
}
