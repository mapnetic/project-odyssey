// The car's LiDAR (Adrian, 25 Dec 2026: "could we add the game's LiDAR view in a window? as a first person view, to
// complete what one sees"), after the game's calm style: slate ground with the scan's points on it, cream houses.
uniform vec4 car;            // the car's nose (the scene's axes), and how fast it goes (m/s)
uniform vec3 way;            // where it points
const vec3 SKY = vec3(0.105, 0.125, 0.155);

// (the colours here are worked in light; the window shows them as they come: toned here)
vec3 tone(vec3 c) { return pow(max(c, vec3(0.0)), vec3(0.56)) * 0.98; }
vec3 far_off(vec3 col, float d) { return tone(mix(col, SKY, 1.0 - exp(-d / 900.0))); }
// what the car is about to hit, in front of it: amber, then red; the faster, the farther ahead
vec3 warn(vec3 col, vec3 at) {
	vec3 r = at - car.xyz;
	r.y = 0.0;
	float ahead = dot(r, way), side = length(r - way * ahead);
	float reach = 5.0 + car.w * 0.9;
	float k = (1.0 - smoothstep(reach * 0.35, reach, ahead)) * step(-1.0, ahead) * (1.0 - smoothstep(1.0, 1.9, side));
	vec3 hot = mix(vec3(0.95, 0.55, 0.10), vec3(1.0, 0.10, 0.05), 1.0 - smoothstep(reach * 0.15, reach * 0.5, ahead));
	return mix(col, hot, k * 0.85);
}
float dots(vec2 g, float s, mat2 to_px, float foot) {        // (the game's: a grid's point under the fragment)
	vec2 off = g - round(g / s) * s;
	float r = clamp(0.05 * s / foot, 0.8, 2.2);
	return 1.0 - smoothstep(r - 0.35, r + 0.45, length(to_px * off));
}
float scan(vec2 g, float finest) {
	vec2 gx = dFdx(g), gy = dFdy(g);
	mat2 jac = mat2(gx, gy);
	mat2 to_px = abs(determinant(jac)) > 1.0e-10 ? inverse(jac) : mat2(0.0);
	float foot = max(length(gx), length(gy));
	float lv = log2(max(foot * 9.0, finest));
	float l0 = floor(lv);
	return mix(dots(g, exp2(l0), to_px, foot), dots(g, exp2(l0 + 1.0), to_px, foot), lv - l0);
}
