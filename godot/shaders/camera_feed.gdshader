// The cockpit view as a drone's camera gives it (Adrian, 11 Dec, a suggestion passed on: "you are not at an
// aeroplane's window: you watch a compressed video feed from a drone... a very fine vignette, a little of a
// camera's contrast"): its corners a little darker, its tones a little steeper, the colours a hair less full, the
// red and blue drawn apart a little towards the edges (a lens's), and a faint grain changing every frame. Cheap: three
// reads of the view and a hash, once a pixel.
shader_type canvas_item;

uniform float vignette = 0.3;           // how much darker its corners
uniform float contrast = 0.3;           // 0: none; 1: a full S curve
uniform float fringe = 0.0025;          // the colours drawn apart at its corners (of the view's width)
uniform float grain = 0.018;            // the grain's strength
uniform float glitch = 0.0;             // the LiDAR's look (P): its colours split all over, the frame trembling,
                                        // now and then a band of it thrown sideways (Adrian, 20 Dec: Crimson Desert's)

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	float aspect = TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x;
	vec2 d = UV - 0.5;
	float r = length(d * vec2(aspect, 1.0)) / length(vec2(0.5 * aspect, 0.5));   // (0 at its middle, 1 at a corner)
	vec2 uv = UV;
	vec2 off = d * fringe * r * r;
	if (glitch > 0.0) {
		float t = floor(TIME * 14.0);
		float band = floor(UV.y * 70.0);
		float thrown = step(0.988, hash(vec2(band, t))) * (hash(vec2(t, band + 3.0)) - 0.5) * 0.02;
		float shake = (hash(vec2(t, 1.0)) - 0.5) * 0.0016;
		float pulse = step(0.9, hash(vec2(floor(TIME * 6.0), 7.0)));   // (a split now and then three times as wide)
		uv.x += glitch * (thrown + shake);
		off += glitch * vec2(0.0011 + 0.0022 * r, 0.00025) * (1.0 + 2.0 * pulse);
	}
	vec3 c = vec3(texture(TEXTURE, uv - off).r, texture(TEXTURE, uv).g, texture(TEXTURE, uv + off).b);
	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
	c = mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, 0.94);
	c *= 1.0 - vignette * smoothstep(0.3, 1.1, r);
	c += grain * (hash(FRAGCOORD.xy + floor(TIME * 30.0) * vec2(37.1, 17.7)) - 0.5);
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
