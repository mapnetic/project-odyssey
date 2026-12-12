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
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);   // the moon (photo_moon, below)
uniform vec3 moon_light = vec3(0.93, 0.95, 1.0);

vec3 photo_glow(vec3 c, vec3 d) {     // (its halos: on the sky, and on the fog's far edge, which melts into the
	float toward = max(dot(d, sun_dir), 0.0);   // sky; Adrian, 12 Dec: "jagged zones", where the sky's halo
	c += sun_light * (0.06 * pow(toward, 8.0) + 0.25 * pow(toward, 150.0) + 0.5 * pow(toward, 1500.0));   // stopped
	float moon = max(dot(d, moon_dir), 0.0);   // at the fog's edge)
	return c + moon_light * (0.03 * pow(moon, 30.0) + 0.08 * pow(moon, 600.0));
}

vec3 photo_sun(vec3 c, vec3 d) {
	c = photo_glow(c, d);
	float toward = max(dot(d, sun_dir), 0.0);
	return mix(c, sun_light * 1.6, smoothstep(0.99985, 0.99993, toward));   // (its disc, half a degree across)
}

// The moon (Adrian, 12 Dec: "now do the night with the moon"): full, opposite the sun (the photos' own taken out:
// tools/photo_sky.py --deglow, --unsun), its disc with its seas, darker grey patches, and a faint halo round it.

vec3 photo_moon(vec3 c, vec3 d) {
	float toward = dot(d, moon_dir);
	if (toward < 0.0) {
		return c;
	}
	// (its halo: photo_glow)
	vec3 right = normalize(cross(moon_dir, abs(moon_dir.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(right, moon_dir);
	const float R = 0.0135;             // (its radius, radians: 0.8 degrees, larger than the true, as the sun's)
	vec2 p = vec2(dot(d, right), dot(d, up)) / R;   // (on its disc: -1 to 1)
	float r = length(p);
	float seas = smoothstep(0.42, 0.3, length(p - vec2(-0.25, 0.3))) * 0.8
			+ smoothstep(0.3, 0.18, length(p - vec2(0.2, 0.35))) * 0.7
			+ smoothstep(0.36, 0.2, length(p - vec2(0.05, -0.05))) * 0.6
			+ smoothstep(0.25, 0.12, length(p - vec2(-0.45, -0.25))) * 0.7
			+ smoothstep(0.2, 0.1, length(p - vec2(0.35, -0.4))) * 0.5;
	vec3 disc = moon_light * mix(1.05, 0.7, clamp(seas, 0.0, 1.0)) * mix(1.0, 0.85, r * r);   // (its limb a little
	return mix(c, disc, smoothstep(1.0, 0.9, r));                                             // darker)
}
#endif
