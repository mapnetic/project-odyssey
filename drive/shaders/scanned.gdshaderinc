// how much of what a pixel shows is scanned: where it stands, or the ground behind it (on a slope that rises toward the eye the trees
// before a road stand a hundred metres nearer: the road scanned, they are there too). A house goes by where it stands alone: never half of one.
uniform sampler2D home_t : filter_nearest, repeat_disable;
float scanned(sampler2D t, float x, float ground, float south) {
	vec2 a = vec2(x - org.x, org.y - ground + south) / size + 0.5, b = vec2(a.x, (org.y - ground) / size + 0.5);
	float s = textureLod(t, a, 0.0).r;
	return south > 0.35 && textureLod(home_t, a, 0.0).r < 0.5 ? max(s, textureLod(t, b, 0.0).r) : s;
}
