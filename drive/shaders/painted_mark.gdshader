shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "painted.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {                        // the dashes on the asphalt, worn
	float worn = texture(noise_t, wp.xz / 5.0).r;
	ALBEDO = shown(mix(vec3(0.16), vec3(0.62, 0.59, 0.50), 0.35 + 0.65 * worn) * lit_by(vec3(0.0, 1.0, 0.0), sunny(wp + vec3(0.0, 0.05, 0.0)), wp), length(wp - CAMERA_POSITION_WORLD));
}
