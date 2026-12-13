// The land beyond the scene out to the horizon (cockpit.gd, _far_mesh; its data tools/export_far.py's): its picture
// from straight above laid on it, the finer one near (60 km each way), the coarser one farther (250 km); brought to the
// scene's land colours beyond the map's painting (tint); and the earth's curve: the land dropping away from the eye
// as the distance squared over its diameter (refraction in), counted from where the scene's own land, drawn flat,
// ends that way, so the two meet. Unshaded: the light is in the picture. The haze is the scene's own (its fog). The
// sea of fog's shore on it, as on the scene's own land (fog_top.gdshaderinc; by its height before the curve).
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/shown.gdshaderinc"

#include "res://shaders/fog_top.gdshaderinc"
#include "res://shaders/radar_view.gdshaderinc"

uniform sampler2D near_pic : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_pic : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 near_box = vec4(-60000.0, 60000.0, 120000.0, 120000.0);     // west, north, width, height (m)
uniform vec4 far_box = vec4(-250000.0, 250000.0, 500000.0, 500000.0);
uniform vec4 scene_box = vec4(-1.0, -1.0, 1.0, 1.0);                     // the scene's land: west, south, east, north
uniform vec3 tint = vec3(1.0);                                          // (linear)
uniform float earth_r = 7322988.0;

varying vec2 place;                     // east, north (m)
varying float high;                     // its height (m), before the curve drops it

void vertex() {
	place = UV;
	high = VERTEX.y;
	vec3 eye3 = INV_VIEW_MATRIX[3].xyz;
	vec2 eye = vec2(eye3.x, -eye3.z);
	vec2 d = place - eye;
	float dist = length(d);
	vec2 u = d / max(dist, 1.0);
	float flat_to = 0.0;                // how far the scene's flat land reaches from the eye this way
	if (eye.x > scene_box.x && eye.x < scene_box.z && eye.y > scene_box.y && eye.y < scene_box.w) {
		float tx = u.x > 1.0e-6 ? (scene_box.z - eye.x) / u.x : (u.x < -1.0e-6 ? (scene_box.x - eye.x) / u.x : 1.0e9);
		float ty = u.y > 1.0e-6 ? (scene_box.w - eye.y) / u.y : (u.y < -1.0e-6 ? (scene_box.y - eye.y) / u.y : 1.0e9);
		flat_to = min(min(tx, ty), dist);
	}
	VERTEX.y -= (dist * dist - flat_to * flat_to) / (2.0 * earth_r);
}

void fragment() {
	if (radar_view.x > 0.5) {           // (the Mother's camera: beyond the scene, nothing scanned)
		ALBEDO = SHOWN(RADAR_NODATA);
	} else {
	vec2 nuv = vec2((place.x - near_box.x) / near_box.z, (near_box.y - place.y) / near_box.w);
	vec2 fuv = vec2((place.x - far_box.x) / far_box.z, (far_box.y - place.y) / far_box.w);
	vec3 near_c = texture(near_pic, nuv).rgb;
	vec3 far_c = texture(far_pic, fuv).rgb;
	vec2 m = min(nuv, 1.0 - nuv);
	vec3 c = mix(far_c, near_c, smoothstep(0.0, 0.05, min(m.x, m.y)));   // (the near one fading into the far one)
	vec4 fog = fog_over(vec3(place.x, high, -place.y), INV_VIEW_MATRIX[3].xyz);   // (the sea of fog: its shore)
	ALBEDO = SHOWN(mix(day_land(c * tint), fog.rgb, fog.a));
	}
}
