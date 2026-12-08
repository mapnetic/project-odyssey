shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// A cumulus over a thermal, puff by puff (cockpit.gd: one lumpy sphere, each puff its own turn and size; its cloud's
// base in its own data, INSTANCE_CUSTOM.r): flattened onto that base; white on the sun's side, blue-grey in its own
// shade, darker towards the base, grey under it; its thin edge paler, and bright against the sun (the silver lining);
// from inside, the cloud's white.

uniform vec3 sun_dir;                               // towards the sun (Godot's axes)
uniform vec3 lit : source_color = vec3(1.0, 0.99, 0.97);
uniform vec3 dark : source_color = vec3(0.56, 0.61, 0.70);
uniform vec3 edge : source_color = vec3(0.86, 0.90, 0.95);
uniform vec3 bottom : source_color = vec3(0.44, 0.48, 0.56);   // the flat base, seen from under it
uniform float low_part = 350.0;                     // m: the lowest part, in the cloud's own shadow

varying vec3 world;
varying vec3 normal_w;
varying float base;

void vertex() {
	base = INSTANCE_CUSTOM.r;
	if (VERTEX.y < base) {
		VERTEX.y = base;
		NORMAL = vec3(0.0, -1.0, 0.0);
	}
	world = VERTEX;
	normal_w = NORMAL;
}

void fragment() {
	if (!FRONT_FACING) {
		ALBEDO = edge;
	} else {
		vec3 n = normalize(normal_w);
		vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
		float sunny = smoothstep(-0.2, 0.7, dot(n, sun_dir));
		float low = 1.0 - smoothstep(0.0, low_part, world.y - base);
		float under = clamp(-n.y, 0.0, 1.0);
		vec3 col = mix(dark, lit, sunny * (1.0 - 0.45 * low));
		col = mix(col, bottom, smoothstep(0.3, 0.95, under));
		float thin = pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 3.0) * (1.0 - under);   // (an edge, not the base)
		float against = pow(clamp(dot(-eye, sun_dir), 0.0, 1.0), 3.0);
		col = mix(col, lit, thin * against * 0.9);
		ALBEDO = mix(col, edge, thin * 0.2);
	}
}
