shader_type canvas_item;
// A piece of the map as a whole, faded out over its last pixels on the sides where it is the map's edge: the land
// beyond it (seen from above, coarser) shows through there, so the two meet without a seam.

uniform vec4 edges = vec4(0.0);      // which of its sides are the map's edge: left, top, right, bottom (1: it is)
uniform vec2 px = vec2(1.0);         // its size, in its pixels
uniform float feather = 150.0;       // px

void fragment() {
	vec2 p = UV * px;
	float a = 1.0;
	a *= mix(1.0, smoothstep(0.0, feather, p.x), edges.x);
	a *= mix(1.0, smoothstep(0.0, feather, p.y), edges.y);
	a *= mix(1.0, smoothstep(0.0, feather, px.x - p.x), edges.z);
	a *= mix(1.0, smoothstep(0.0, feather, px.y - p.y), edges.w);
	COLOR.a *= a;
}
