shader_type spatial;
// a bird that flies up (scripts/birds.gd): its wings beat here. INSTANCE_CUSTOM: the angles of the arm and of the hand of its wing, which kind, how much of it is seen
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float shade = 0.0;               // 1: its shadow on the ground
varying vec3 wn;
varying vec2 at;                         // along it, across it
varying flat vec4 d;
const float ARM = 0.42;                  // of a wing: up to the joint

void vertex() {
	d = INSTANCE_CUSTOM;
	at = VERTEX.xz;
	float s = abs(VERTEX.z), side = sign(VERTEX.z);
	if (UV.x > 0.5) {
		float a = min(s, ARM), h = max(s - ARM, 0.0);
		VERTEX.y += a * sin(d.x) + h * sin(d.y);
		VERTEX.z = side * (a * cos(d.x) + h * cos(d.y));
		float t = s > ARM ? d.y : d.x;
		NORMAL = vec3(0.0, cos(t), -side * sin(t));
	}
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float s = abs(at.y);
	vec3 pigeon = mix(vec3(0.47, 0.50, 0.56), vec3(0.17, 0.18, 0.20), smoothstep(0.60, 0.75, s));    // (its hand is dark, a white bar before it)
	pigeon = mix(pigeon, vec3(0.88), step(0.36, s) * step(s, 0.47));
	pigeon = mix(pigeon, vec3(0.16), step(at.x, -0.42) * step(s, 0.2));
	vec3 crow = vec3(0.075, 0.078, 0.09);
	vec3 n = normalize(wn) * (wn.y < 0.0 && !FRONT_FACING ? -1.0 : 1.0);
	float sun = abs(dot(n, normalize(to_sun)));
	ALBEDO = mix(pigeon, crow, step(0.5, d.z)) * (0.55 + 0.75 * sun);
	if (shade > 0.5) ALBEDO = vec3(0.03, 0.04, 0.05);
	ALPHA = shade > 0.5 ? 0.42 * d.w : 1.0;
}
