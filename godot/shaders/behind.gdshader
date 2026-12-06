shader_type canvas_item;
// What is drawn with this goes faint where the picture's own ground is nearer than it: a glider behind a crest.
// The scene keeps, for every depth_step-th pixel of its picture, how far what the picture shows there is (a uint16
// of depth_unit metres, its two bytes in the texture's red and green; 65535: the sky).

uniform sampler2D depth_tex : filter_nearest, repeat_disable;
uniform vec2 view_o = vec2(0.0);        // the picture's corner on the screen
uniform float view_s = 1.0;             // screen px per picture px
uniform float depth_step = 4.0;         // picture px per depth sample
uniform float depth_unit = 2.0;         // m
uniform float own_l = 0.0;              // m: how far from the camera the thing drawn is
uniform float hide_m = 40.0;            // m: the ground this much nearer hides it
uniform float faint = 0.22;             // what is left of it there

varying vec2 pic;                       // the picture's pixel under the fragment

void vertex() {
	pic = (VERTEX - view_o) / view_s;
}

void fragment() {
	ivec2 size = textureSize(depth_tex, 0);
	ivec2 t = ivec2(floor(pic / depth_step));
	float l = 1.0e9;
	if (t.x >= 0 && t.y >= 0 && t.x < size.x && t.y < size.y) {
		vec2 c = texelFetch(depth_tex, t, 0).rg;
		float q = floor(c.r * 255.0 + 0.5) + 256.0 * floor(c.g * 255.0 + 0.5);
		if (q < 65535.0) {
			l = q * depth_unit;
		}
	}
	if (own_l > l + hide_m) {
		COLOR.a *= faint;
	}
}
