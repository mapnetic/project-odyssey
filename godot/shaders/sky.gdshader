// The painted view's sky (Adrian, 11 Dec: a sky worked out by where the sun is, so it goes with the time of day;
// Godot's own physical sky came out grey in this renderer): deep blue overhead (high up, the air thin), paling to the
// horizon's colour (cockpit.gd's set_hour: the same the fog melts into at its horizon); round the sun a halo (the
// light the air's haze scatters forwards) and its disc; when it is low, the horizon warm on its side, and the whole
// sky a little dimmer. Cheap: a few powers a pixel, and the sky is drawn once a frame.
shader_type sky;
#include "res://shaders/shown.gdshaderinc"

global uniform vec4 fog_sun;            // towards the sun (Godot's axes)
uniform vec3 zenith = vec3(0.16, 0.33, 0.68);
uniform vec3 horizon = vec3(0.76, 0.83, 0.9);
uniform vec3 sun_light = vec3(1.0, 0.97, 0.92);   // the sun's light (warmer when it is low)
uniform float low = 0.0;                // 1: the sun at the horizon; 0: 30 degrees up and higher
uniform float thin = 0.0;               // how thin the air over the eye is (cockpit.gd, by its height: 0 by 2.5 km,
                                        // 1 at 12 km; Adrian, 11 Dec: "the sky much darker overhead from so high")
uniform float dip = 0.0;                // the sine of how far under level the horizon lies, seen from so high (the
                                        // earth's curve: cockpit.gd, by the eye's height over the fog)

void sky() {
	vec3 d = EYEDIR;
	vec3 s = normalize(fog_sun.xyz);
	float up = max(d.y + dip, 0.0) / (1.0 + dip);   // (from the true horizon: no pale band between it and level)
	float k = mix(4.0, 9.0, thin);      // (from high up its pale band at the horizon narrower, overhead deep cobalt)
	vec3 c = mix(horizon, mix(zenith, vec3(0.07, 0.18, 0.48), thin), (1.0 - exp(-k * up)) / (1.0 - exp(-k)));   // (smooth from the horizon up:
	                                    // no straight edge where it begins)
	float toward = dot(d, s);
	vec2 dh = normalize(d.xz + vec2(1.0e-5));
	vec2 sh = normalize(s.xz + vec2(1.0e-5));
	float side = max(dot(dh, sh), 0.0);   // (the horizon on the sun's side)
	c = mix(c, vec3(1.0, 0.8, 0.6), 0.55 * low * pow(side, 3.0) * (1.0 - smoothstep(0.0, 0.35, up)));
	c *= mix(1.0, 0.85, low * smoothstep(0.1, 0.8, up));
	c += sun_light * (0.08 * pow(max(toward, 0.0), 6.0) + 0.35 * pow(max(toward, 0.0), 120.0));
	c = mix(c, sun_light * 1.6, smoothstep(0.99985, 0.99993, toward));   // (its disc, about half a degree across)
	if (d.y + dip < 0.0) {
		c = mix(c, horizon, smoothstep(0.0, 0.05, -(d.y + dip)));
	}
	COLOR = SHOWN(c);
}
