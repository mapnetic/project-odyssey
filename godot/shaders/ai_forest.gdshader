shader_type canvas_item;
// The AI's forest (ai_layer.gd): its tiles (grey: 1, tree cover) drawn on the map's own frame as a green tint over
// the radar, only over the ground scanned when it was computed (cover: the radar's mask then).

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 cover_at = vec4(0.0, 0.0, 1.0, 1.0);  // the mask on the map's frame (px)
uniform vec4 tint : source_color = vec4(0.30, 0.78, 0.36, 0.42);
varying vec2 p;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 q = (p - cover_at.xy) / cover_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(cover, q).r;
	float f = texture(TEXTURE, UV).r;
	COLOR = vec4(tint.rgb, tint.a * f * smoothstep(0.3, 0.7, s));
}
