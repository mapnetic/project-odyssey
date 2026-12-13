#include "res://shaders/shown.gdshaderinc"
// The land's pictures on the ground round the eye, for land_near (every 20 m) and land_fine (every 2 m): the
// painting (land_paint.gdshaderinc) and, where it leaves some of it, the land's picture from above read by the place
// (its pieces, land0..3: up to 2 x 2). Where the sea of fog's top meets it, the ground fades into it
// (fog_top.gdshaderinc: its shore).

#include "res://shaders/land_paint.gdshaderinc"
#include "res://shaders/fine.gdshaderinc"
#include "res://shaders/fog_top.gdshaderinc"
#include "res://shaders/radar_view.gdshaderinc"

uniform sampler2D land0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D land3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 land_frame;                    // the land's first pixel's middle: x, y (m); its metres per pixel
uniform vec2 land_cut = vec2(1e9);          // its pixels where its pieces' parts meet: across, down (none: far)
uniform vec4 land_at0; uniform vec4 land_at1; uniform vec4 land_at2; uniform vec4 land_at3;  // first px, size

varying vec3 world;

vec3 land_at(sampler2D tex, vec4 at, vec2 g, vec2 dx, vec2 dy) {
	return textureGrad(tex, (g - at.xy) / at.zw, dx / at.zw, dy / at.zw).rgb;
}

void fragment() {
	if (radar_view.x > 0.5) {           // (the Mother's camera: the ground as her radar has it)
		ALBEDO = SHOWN(radar_ground(world));
	} else {
	vec2 g = vec2(world.x - land_frame.x, land_frame.y + world.z) / land_frame.z + 0.5;   // the land's pixels
	vec2 g_dx = dFdx(g);
	vec2 g_dy = dFdy(g);
	vec2 p = frame_px(world);
	vec2 p_dx = dFdx(p);
	vec2 p_dy = dFdy(p);
	vec2 q = frame_px_n(world);
	vec2 q_dx = dFdx(q);
	vec2 q_dy = dFdy(q);
	vec4 paint = painting(world, CAMERA_POSITION_WORLD, p, p_dx, p_dy, q, q_dx, q_dy);
	vec3 col = paint.rgb;
	if (paint.a < 0.999) {              // (the picture from above, where the painting leaves some of it)
		vec3 l;
		if (g.y < land_cut.y) {
			l = g.x < land_cut.x ? land_at(land0, land_at0, g, g_dx, g_dy) : land_at(land1, land_at1, g, g_dx, g_dy);
		} else {
			l = g.x < land_cut.x ? land_at(land2, land_at2, g, g_dx, g_dy) : land_at(land3, land_at3, g, g_dx, g_dy);
		}
		col += l * fixed(world) * (1.0 - paint.a);
	}
	vec4 fog = fog_over(world, CAMERA_POSITION_WORLD);   // (the sea of fog: its shore, soft)
	ALBEDO = SHOWN(mix(day_land(col), fog.rgb, fog.a));
	}
}
