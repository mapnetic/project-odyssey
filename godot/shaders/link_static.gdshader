shader_type canvas_item;
// The quadcopter's picture as its radio link to the mother weakens (the ground between them, or too far: main.gd's
// link): static creeping in from the view's edges, grains and torn lines, more of it and farther in as the link
// goes, the middle clear till it is nearly lost. No words: the picture says it. Drawn only while the link is weak.

uniform float amount = 0.0;                 // 0: clear; 1: lost

// An integer hash: the old fract(sin(...)) one, fed rows and a frame count that grows all game, lost its precision on
// Intel graphics and froze into the same few rows torn, fixed lines across the whole view that never went away.
float hash(int x, int y, int z) {
	uint h = uint(x) * 0x8da6b343u ^ uint(y) * 0xd8163841u ^ uint(z) * 0xcb1ab31fu;
	h ^= h >> 15u; h *= 0x2c1b3c6du; h ^= h >> 12u; h *= 0x297a2d39u; h ^= h >> 15u;
	return float(h >> 8u) / 16777216.0;
}

void fragment() {
	vec2 uv = UV;
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));      // 0 at the edge, 0.5 in the middle
	float reach = 0.03 + 0.42 * amount * amount;
	float m = 1.0 - smoothstep(0.0, reach, edge);
	int t = int(mod(floor(TIME * 30.0), 1048576.0));                  // the frame, 30 a second
	ivec2 px = ivec2(floor(FRAGCOORD.xy / 2.0));
	float grain = hash(px.x, px.y, t);
	float torn = step(1.0 - 0.06 * amount, hash(int(floor(FRAGCOORD.y / 3.0)), -7, t));   // a line torn across, now and then   // a line torn across, now and then
	float a = clamp(amount * 1.4, 0.0, 1.0) * (m * (0.25 + 0.75 * grain) + torn * 0.5 * amount);
	COLOR = vec4(vec3(mix(0.55, 1.0, grain)), clamp(a, 0.0, 0.9));
}
