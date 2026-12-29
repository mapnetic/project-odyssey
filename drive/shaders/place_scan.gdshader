shader_type canvas_item;
render_mode unshaded, blend_disabled;
// How much of each spot of the picture has been scanned (scripts/archive.gd keeps it from above): done apart and only where
// something changes, so that the picture itself asks one small thing a pixel. Smaller than the picture: its edges ask again.
#include "place.gdshaderinc"
#include "scanned.gdshaderinc"
uniform sampler2D scan_t : filter_linear, repeat_disable;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // the piece being done: from, how much

void fragment() {
	vec2 uv = part.xy + UV * part.zw;
	COLOR = vec4(vec3(scanned(scan_t, win.x + uv.x * win.z, texture(ground_y_t, uv).r, texture(hide_t, uv).r * hide_m)), 1.0);
}
