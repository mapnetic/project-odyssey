shader_type canvas_item;
// The AI's settlements (ai_layer.gd): the built-up areas' tiles (grey: 1, built up) drawn on the map's own frame as
// a white grain, no outline and no fill (Adrian: "with the points whiter, the area need not be circled"; it fades
// out softly at the area's edge): the grain fixed to the ground (soft, on a 10 m lattice, brighter here and there: what a 10 m radar
// makes of houses, likely dwellings, none of them on its own; Adrian: "as a grain, round points do not look real");
// far off, where its cells would be under a screen pixel, its mean instead (no shimmer). Only over the ground scanned when it was computed (cover: the radar's mask then).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 speck : source_color = vec4(0.97, 0.97, 1.0, 0.85);   // (the grain: its colour, at most this strong)
uniform vec2 cell = vec2(10.0, 5.74);   // the map's px of 10 m of ground (across; along: 10 m x sin 35)
varying vec2 p;

void vertex() {
	p = VERTEX;
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {                    // (value noise: soft between its lattice's points)
	vec2 i = floor(x);
	vec2 u = fract(x);
	u = u * u * (3.0 - 2.0 * u);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), u.x), u.y);
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	float f = texture(TEXTURE, UV).r;
	vec2 g = p / cell;
	float block = 0.6 + 0.8 * noise(g / 4.0 + 41.0);           // (some blocks brighter than others)
	float grain = smoothstep(0.35, 0.95, 0.6 * noise(g) + 0.4 * noise(g * 2.0 + 5.0));   // (dark gaps, bright patches)
	float px = length(fwidth(g));                             // (cells a screen pixel: near, small)
	float near = 1.0 - smoothstep(0.25, 0.6, px);
	float spk = mix(0.3, grain, near) * block * smoothstep(0.25, 0.9, f) * speck.a;
	COLOR = vec4(speck.rgb, clamp(spk, 0.0, 1.0) * smoothstep(0.3, 0.7, s));
}
