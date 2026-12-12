// The photographed sky through the day (cockpit.gd's PHOTO_DAY): the two photographs either side of the hour, one
// fading into the other, each turned so its sun stands where the sun's path has it (turn: added to the picture's
// across, 0 to 1). As the sky shows it (sRGB: SHOWN after): photo_sky.gdshader draws it; fog_sea.gdshader melts its
// horizon into it, so its far edge does not show.
#ifndef PHOTO_SKY_INC
#define PHOTO_SKY_INC
uniform sampler2D sky_a : filter_linear, repeat_enable;
uniform sampler2D sky_b : filter_linear, repeat_enable;
uniform float turn_a = 0.0;
uniform float turn_b = 0.0;
uniform float blend = 0.0;

vec3 photo_seen(sampler2D pic, vec3 d, float turn) {
	float across = fract(atan(-d.x, d.z) / TAU + turn);
	float down = acos(clamp(d.y, -1.0, 1.0)) / PI;
	return textureLod(pic, vec2(across, down), 0.0).rgb;
}

vec3 photo_sky(vec3 d) {               // (d: the way looked, Godot's axes)
	vec3 c = photo_seen(sky_a, d, turn_a);
	if (blend > 0.001) {
		c = mix(c, photo_seen(sky_b, d, turn_b), blend);
	}
	return c;
}
#endif
