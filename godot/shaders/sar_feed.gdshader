shader_type canvas_item;
// The SAR's window (sar_feed.gd): the ground as the Mother's radar has it, seen from straight above with her way up
// (a strip map's look: what she has scanned, her swath beside her way, black elsewhere). Each pixel's place on the
// ground (her place, her heading, the window's metres a pixel), its height there (the ground's corners: fine.gdshaderinc's
// ground_rg), then the radar's picture as her camera's 3D view reads it (radar_view.gdshaderinc: the map's frame, the
// scanned mask, the radar's shadow).
#include "res://shaders/fine.gdshaderinc"
#include "res://shaders/radar_view.gdshaderinc"

uniform vec2 rect_px = vec2(100.0);         // the window's body (px)
uniform vec2 her = vec2(0.0);               // where she is (east, north: m)
uniform float hdg = 0.0;                    // her heading (radians from the north, clockwise)
uniform vec2 anchor = vec2(50.0);           // her place on the window (px)
uniform float mpp = 20.0;                   // m a pixel of the window

void fragment() {
	vec2 p = UV * rect_px - anchor;
	vec2 fwd = vec2(sin(hdg), cos(hdg));
	vec2 right = vec2(cos(hdg), -sin(hdg));
	vec2 g = her + right * (p.x * mpp) - fwd * (p.y * mpp);
	vec2 f = vec2(g.x - ground_grid.x, ground_grid.y - g.y) / ground_grid.z;
	vec2 top = vec2(ground_n - 1);
	if (f.x < 0.0 || f.y < 0.0 || f.x >= top.x || f.y >= top.y) {
		COLOR = vec4(RADAR_NODATA * 0.6, 1.0);   // (beyond the land: nothing at all)
	} else {
		ivec2 i = ivec2(floor(f));
		vec2 t = f - vec2(i);
		float z = mix(mix(ground_corner(i), ground_corner(i + ivec2(1, 0)), t.x),
				mix(ground_corner(i + ivec2(0, 1)), ground_corner(i + ivec2(1, 1)), t.x), t.y);
		COLOR = vec4(radar_ground(vec3(g.x, z, -g.y)), 1.0);
	}
}
