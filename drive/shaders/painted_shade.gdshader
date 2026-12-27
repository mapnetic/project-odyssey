shader_type canvas_item;
render_mode unshaded, blend_disabled;
// One pass of the shade (scripts/day.gd): the highest of four places on the way to the light, less the light's descent
uniform sampler2D from : filter_linear, repeat_disable;
uniform vec2 way;                        // towards the light, in the texture, a metre
uniform float down;                      // how much the light comes down in a metre
uniform float start;
uniform float each;
uniform vec2 part = vec2(0.0, 1.0);      // the strip of it being done: from, how much

void fragment() {
	float h = -900.0;
	for (int i = 0; i < 4; i++) {
		float d = start + float(i) * each;
		vec2 u = vec2(UV.x, part.x + UV.y * part.y) + way * d;
		vec2 q = abs(u - 0.5);
		if (max(q.x, q.y) < 0.4995) h = max(h, textureLod(from, u, 0.0).r - d * down);
	}
	COLOR = vec4(max(h, -900.0), 0.0, 0.0, 1.0);
}
