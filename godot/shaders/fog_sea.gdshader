shader_type spatial;
render_mode unshaded, cull_disabled;
// The sea of fog's lowest layer of its top: opaque (what is under it is not seen). fog_sea.gdshaderinc.

#include "res://shaders/fog_sea.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n;
	ALBEDO = fog_colour(world.xz, n);
}
