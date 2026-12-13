shader_type canvas_item;
// The AI's products' lines (ai_layer.gd), drawn on the screen's pixels: shown only over the ground scanned when the
// product was computed (cover: the radar's mask then, on the map's frame).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);  // the mask on the map's frame (px)
uniform vec2 view_o = vec2(0.0);                   // where the map's top left corner is on the screen
uniform float view_s = 1.0;                        // screen px for one of the map's
varying vec2 p;

void vertex() {
	p = (VERTEX - view_o) / view_s;
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	COLOR.a *= smoothstep(0.3, 0.7, s);
}
