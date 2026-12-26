// The three looks: 0 painted, as the map; 1 a model of card and wood; 2 evening, lit windows. (Adrian, 26 Dec 2026)
uniform int look = 0;
varying vec3 wp;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.5 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 3.0) * 0.2; }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
// a brush: long soft strokes of a little warmer and colder, lighter and darker
vec3 brush(vec3 c, vec2 g, float s) {
	float a = fbm(g * vec2(0.9, 5.0) / s), b = fbm(g * vec2(3.0, 1.1) / s + 19.0);
	c *= 0.72 + 0.56 * a;
	return mix(c * vec3(1.10, 1.0, 0.84), c * vec3(0.90, 0.99, 1.14), b);
}
