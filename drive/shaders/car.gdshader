shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, blend_mix, depth_draw_always;
#include "place.gdshaderinc"
uniform float brake;
uniform float indoor = 0.0;
uniform vec3 paint : source_color;
uniform float stand = -1e6;    // (the walking machine, in pieces: the ground's height under it)
uniform float made = 1.0;    // (now.gd: a thing painted into the map, dab by dab)
varying vec3 wp;
varying vec3 wn;
varying float up;
varying flat float foot_z;
varying vec3 own;
// the vertices' colours; their alpha says what they are: 1 as coloured, 0.8 the paint, 0.5 glass, 0.2 a tail light

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
	up = VERTEX.y;
	own = VERTEX;
	foot_z = MODEL_MATRIX[3].y + org.z;
	if (stand > -1e5) { foot_z = stand; up = wp.y + org.z - stand; }
}

void fragment() {
	vec3 p = place_of(wp);
	vec3 n = normalize(wn);
	n = vec3(n.x, -n.z, n.y);
	vec3 base = COLOR.rgb;
	float a = COLOR.a;
	if (a > 0.7 && a < 0.9) base *= paint;
	vec3 foot = vec3(p.xy, foot_z);
	float lit = relit > 0.5 ? sun_at(p + vec3(0.0, 0.0, 0.1)) : texture(light_t, uv_of(foot)).r;
	lit = mix(relit > 0.5 ? lit : smoothstep(0.1, 0.8, lit), 0.62, indoor);
	if (stand > -1e5) lit = mix(lit, 1.0, smoothstep(6.0, 13.0, up));      // (it stands higher than what shades the ground)
	lit *= 1.0 - 0.85 * cloud_at(vec2(p.x, p.y * SP + foot_z * CP)) * (1.0 - indoor);
	vec3 ds = mix(day_sun, vec3(1.0), indoor), dk = mix(day_sky, vec3(1.0), indoor);
	vec3 eye = vec3(0.0, -CP, SP);
	float s = max(dot(n, to_sun), 0.0);
	vec3 sky = mix(vec3(0.20, 0.20, 0.15), vec3(0.42, 0.50, 0.60), n.z * 0.5 + 0.5);
	vec3 col = base * (sky * dk * mix(0.75, 1.0, lit) + s * lit * ds * vec3(1.45, 1.30, 1.05));
	if (indoor > 0.5) col = base * (0.62 + 0.38 * dot(n, normalize(vec3(-0.35, -0.55, 0.75)))) * vec3(1.0, 0.96, 0.88);
	vec3 hv = normalize(eye + to_sun);
	if (a > 0.4 && a < 0.6) {                    // glass: the sky in it
		col = mix(vec3(0.02, 0.025, 0.03), vec3(0.30, 0.38, 0.46), 0.25 + 0.55 * max(n.z, 0.0)) * mix(0.55, 1.0, lit) * dk;
		col += pow(max(dot(n, hv), 0.0), 30.0) * lit * ds * 0.25;
	} else if (a > 0.7 && a < 0.9) {
		col += pow(max(dot(n, hv), 0.0), 60.0) * lit * ds * 0.5;
	} else if (a < 0.3) {
		col += vec3(1.0, 0.06, 0.03) * max(brake, 0.45 * lamp);
	}
	col *= mix(mix(0.55, 1.0, smoothstep(0.15, 0.7, up)), 1.0, indoor);
	if (oil > 0.5 && indoor < 0.5) {             // in oils: fewer lights, a warm one and a plum one, the brush's way along it
		float brush = dabs(vec2(own.x * 2.6, (own.y + own.z) * 15.0)), broad = dabs(vec2(own.x * 1.3 + 5.0, (own.y * 1.5 + own.z) * 3.2));
		float t = smoothstep(0.10, 0.55, s * lit + (broad - 0.5) * 0.22);
		vec3 b = mix(vec3(dot(base, vec3(0.30, 0.59, 0.11))), base, 0.80);
		if (a > 0.4 && a < 0.6) b = vec3(0.10, 0.11, 0.14);
		col = b * mix(vec3(0.36, 0.31, 0.42), vec3(1.32, 1.10, 0.80), t);
		col *= 0.76 + 0.48 * brush;
		col += vec3(0.10, 0.085, 0.06) * smoothstep(0.70, 0.95, brush) * t;                // (dry paint on the light)
		col = col * 0.93 + vec3(0.016, 0.012, 0.013);
		if (a < 0.3) col += vec3(0.8, 0.10, 0.04) * brake;
		col *= mix(0.62, 1.0, smoothstep(0.15, 0.7, up));
	}
	ALBEDO = mix(dim(col), col, indoor);
	ALPHA = seen(p) * (made > 0.999 ? 1.0 : step(dabs(vec2(p.x + p.y * 0.7, p.z + p.y * 0.4) * 5.0) * 0.96, made));
}
