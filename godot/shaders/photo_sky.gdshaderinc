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
// The sun itself, drawn where ours is (the photos' own taken out: tools/photo_sky.py --unsun; Adrian, 12 Dec: "two
// suns are seen"): a broad halo (the light the air's haze scatters forwards), a brighter one close round it, its disc.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // towards it (Godot's axes)
uniform vec3 sun_light = vec3(1.0, 0.97, 0.92);

vec3 photo_sun(vec3 c, vec3 d) {
	float toward = max(dot(d, sun_dir), 0.0);
	c += sun_light * (0.06 * pow(toward, 8.0) + 0.25 * pow(toward, 150.0) + 0.5 * pow(toward, 1500.0));
	return mix(c, sun_light * 1.6, smoothstep(0.99985, 0.99993, toward));   // (its disc, half a degree across)
}
#endif
