shader_type canvas_item;
render_mode unshaded, blend_disabled;
// How much of each spot of the picture has been scanned (scripts/archive.gd keeps it from above): done apart and only where
// something changes, so that the picture itself asks one small thing a pixel. Smaller than the picture: its edges ask again.
#include "place.gdshaderinc"
uniform sampler2D scan_t : filter_linear, repeat_disable;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // the piece being done: from, how much

void fragment() {
	vec2 uv = part.xy + UV * part.zw;
	float y = texture(ground_y_t, uv).r - texture(hide_t, uv).r * hide_m;
	COLOR = vec4(vec3(texture(scan_t, vec2(win.x + uv.x * win.z - org.x, org.y - y) / size + 0.5).r), 1.0);
}
