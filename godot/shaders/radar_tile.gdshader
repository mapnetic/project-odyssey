shader_type canvas_item;
// A tile of the Mother's radar (radar_layer.gd): shown only where she has scanned (the seen mask: the frame's land,
// white where scanned, its edges soft).

uniform sampler2D seen : filter_linear, repeat_disable;
uniform vec4 at = vec4(0.0, 0.0, 1.0, 1.0);        // the tile on the map's frame (px): x, y, width, height
uniform vec4 seen_at = vec4(0.0, 0.0, 1.0, 1.0);   // the mask on it, the same way

void fragment() {
	vec2 p = at.xy + UV * at.zw;
	vec2 q = (p - seen_at.xy) / seen_at.zw;
	float s = (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) ? 0.0 : texture(seen, q).r;
	COLOR = vec4(texture(TEXTURE, UV).rgb, s);
}
