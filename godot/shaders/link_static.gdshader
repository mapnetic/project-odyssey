shader_type canvas_item;
// The quadcopter's picture as its radio link to the mother weakens (the ground between them, or too far: main.gd's
// link): static creeping in from the view's edges, grains and torn lines, more of it and farther in as the link
// goes, the middle clear till it is nearly lost. No words: the picture says it. Drawn only while the link is weak.

uniform float amount = 0.0;                 // 0: clear; 1: lost

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));      // 0 at the edge, 0.5 in the middle
	float reach = 0.03 + 0.42 * amount * amount;
	float m = 1.0 - smoothstep(0.0, reach, edge);
	float t = floor(TIME * 30.0);
	vec2 px = floor(FRAGCOORD.xy / 2.0);
	float grain = hash(px + vec2(t * 17.0, t * 31.0));
	float torn = step(1.0 - 0.06 * amount, hash(vec2(floor(FRAGCOORD.y / 3.0), t)));   // a line torn across, now and then
	float a = clamp(amount * 1.4, 0.0, 1.0) * (m * (0.25 + 0.75 * grain) + torn * 0.5 * amount);
	COLOR = vec4(vec3(mix(0.55, 1.0, grain)), clamp(a, 0.0, 0.9));
}
