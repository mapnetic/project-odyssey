// The ground as the Mother's radar has it, for her 360-degree camera (cockpit.gd, radar_view: Adrian, 13 Dec 2026:
// "the mother has no other vision than the camera in real light, where the clouds and the sun are seen, and the SAR,
// so under her with the 360 camera you can see strictly what you have scanned"): the radar's picture (one mosaic of
// its small tiles, radar_layer.gd) read where each point of the ground lies on the map's frame (the radar's camera:
// from the south, 35 degrees down; the same formula as the map's), only where she has scanned (the map's mask); black
// elsewhere, as on the map.
#ifndef RADAR_VIEW_INC
#define RADAR_VIEW_INC
global uniform vec4 radar_view;             // x: 1, the ground as the radar has it (0: the painted land)
global uniform sampler2D radar_pic : source_color, filter_linear_mipmap, repeat_disable;
global uniform vec4 radar_pic_at;           // the mosaic on the map's frame: x, y, w, h (px)
global uniform sampler2D radar_seen : filter_linear, repeat_disable;
global uniform vec4 radar_seen_at;          // the scanned mask on the map's frame: x, y, w, h (px)
global uniform vec4 radar_frame;            // the map's frame: u0, v0 + size sin(pitch), mpp; w: the pitch (radians)
const vec3 RADAR_NODATA = vec3(0.015, 0.02, 0.025);

vec3 radar_ground(vec3 world) {
	float sp = sin(radar_frame.w);
	float cp = cos(radar_frame.w);
	vec2 p = vec2((world.x - radar_frame.x) / radar_frame.z,
			(radar_frame.y - (-world.z * sp + world.y * cp)) / radar_frame.z);
	vec2 u = (p - radar_pic_at.xy) / radar_pic_at.zw;
	vec2 s = (p - radar_seen_at.xy) / radar_seen_at.zw;
	vec3 c = texture(radar_pic, clamp(u, vec2(0.0), vec2(1.0))).rgb;   // (read always: no branch round a read)
	float got = texture(radar_seen, clamp(s, vec2(0.0), vec2(1.0))).r;
	bool in_u = u.x >= 0.0 && u.y >= 0.0 && u.x <= 1.0 && u.y <= 1.0;
	bool in_s = s.x >= 0.0 && s.y >= 0.0 && s.x <= 1.0 && s.y <= 1.0;
	float k = (in_u && in_s) ? smoothstep(0.3, 0.7, got) : 0.0;
	return mix(RADAR_NODATA, c, k);
}
#endif
