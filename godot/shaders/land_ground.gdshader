shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/shown.gdshaderinc"
// The whole surface (every 40 m), the land's picture from above on it by its own UV (land: one of its pieces), and
// the painting over it (land_paint.gdshaderinc). Inside near_cut the ground round the eye is drawn finer instead
// (land_near.gdshader): its corners sunk out of sight under it there (not cut out: a shader that cuts, discard, loses
// the graphics card's depth test before it, and the painting is then worked out for every hill behind another).
// Where the sea of fog's top meets it, the ground fades into it (fog_top.gdshaderinc: its shore).

#include "res://shaders/land_paint.gdshaderinc"
#include "res://shaders/fog_top.gdshaderinc"
#include "res://shaders/radar_view.gdshaderinc"

uniform sampler2D land : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 near_cut = vec4(0.0);          // x0, y0 (south-west), x1, y1 (m): drawn finer there (none: empty;
                                            // 40 m inside the finer square's edge: the two lie as one there; the
                                            // corners on it stay, those inside it sink)
const float NEAR_SINK = 600.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (world.x > near_cut.x + 1.0 && world.x < near_cut.z - 1.0 && -world.z > near_cut.y + 1.0
			&& -world.z < near_cut.w - 1.0) {
		world.y -= NEAR_SINK;
		VERTEX.y -= NEAR_SINK;
	}
}

void fragment() {
	if (radar_view.x > 0.5) {           // (the Mother's camera: the ground as her radar has it)
		ALBEDO = SHOWN(radar_ground(world));
	} else {
	vec2 uv_dx = dFdx(UV);              // (the screen's derivatives, for the reads in the branches below)
	vec2 uv_dy = dFdy(UV);
	vec2 p = frame_px(world);
	vec2 p_dx = dFdx(p);
	vec2 p_dy = dFdy(p);
	vec2 q = frame_px_n(world);
	vec2 q_dx = dFdx(q);
	vec2 q_dy = dFdy(q);
	vec4 paint = painting(world, CAMERA_POSITION_WORLD, p, p_dx, p_dy, q, q_dx, q_dy);
	vec3 col = paint.rgb;
	if (paint.a < 0.999) {              // (the picture from above, where the painting leaves some of it)
		col += textureGrad(land, UV, uv_dx, uv_dy).rgb * fixed(world) * (1.0 - paint.a);
	}
	vec4 fog = fog_over(world, CAMERA_POSITION_WORLD);   // (the sea of fog: its shore, soft)
	ALBEDO = SHOWN(mix(day_land(col), fog.rgb, fog.a));
	}
}
