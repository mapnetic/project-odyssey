shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// the large place from far off, under the squares (scripts/wide.gd)
#include "place.gdshaderinc"
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 p = place_of(wp);
	ALBEDO = clouded(texture(map_t, UV).rgb, cloud_at(vec2(p.x, p.y * SP + p.z * CP)));
}
