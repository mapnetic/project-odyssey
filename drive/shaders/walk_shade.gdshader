shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// the walking machine laid flat along the sun on the slope under it: its shadow, on a small picture of its own (scripts/spider.gd)
uniform vec3 org;
uniform vec3 to_sun;
uniform vec3 on;         // the machine's middle on the ground
uniform vec2 slope;      // the ground's there, a metre east, a metre north

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 p = vec3(w.x, -w.z, w.y) + org;
	p -= to_sun * max(0.0, (p.z - on.z - dot(slope, p.xy - on.xy)) / max(to_sun.z - dot(slope, to_sun.xy), 0.1));
	p -= org;
	VERTEX = (VIEW_MATRIX * vec4(p.x, p.z, -p.y, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() { ALBEDO = vec3(1.0); }
