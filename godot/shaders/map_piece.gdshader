shader_type canvas_item;
// A piece of the detailed map: faded at the sides where it is its block's edge (left, top, right, bottom; the px it
// fades over, 0: not at all): into the land beyond, or over the block drawn before it where they overlap.

uniform vec4 feather = vec4(0.0);
uniform vec2 px = vec2(1.0);        // the piece's size in pixels

float fade(float d, float w) {
	return w > 0.0 ? smoothstep(0.0, w, d) : 1.0;
}

void fragment() {
	vec2 p = UV * px;
	COLOR.a *= fade(p.x, feather.x) * fade(p.y, feather.y) * fade(px.x - p.x, feather.z) * fade(px.y - p.y, feather.w);
}
