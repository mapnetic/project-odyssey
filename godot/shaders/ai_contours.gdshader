shader_type canvas_item;
// The AI's contours (ai_layer.gd), drawn on the map's own frame (a node in its world: its vertices are the frame's
// px): shown only over the ground scanned when they were computed (cover: the radar's mask then).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);  // the mask on the map's frame (px)
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	COLOR.a *= smoothstep(0.3, 0.7, s);
}
