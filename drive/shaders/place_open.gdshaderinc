// What the car does to the picture under it (place.gdshader, square.gdshader): its shadow, the road opened ahead of it.
uniform vec3 low_mid = vec3(0.0, 0.0, 0.55);          // the two boxes that throw the car's shadow
uniform vec3 low_half = vec3(2.15, 0.8, 0.33);
uniform vec3 high_mid = vec3(-0.3, 0.0, 1.2);
uniform vec3 high_half = vec3(0.8, 0.62, 0.42);
uniform vec2 foot = vec2(2.0, 0.68);                   // the dark under it: half its length, its width
// how much of the ray from a (the car's own axes) toward the sun goes through a box
float through(vec3 a, vec3 d, vec3 mid, vec3 h) {
	vec3 m = (a - mid) / d, k = abs(h / d);
	vec3 t1 = -m - k, t2 = -m + k;
	float tn = max(max(max(t1.x, t1.y), t1.z), 0.0), tf = min(min(t2.x, t2.y), t2.z);
	return smoothstep(0.0, 0.22, tf - tn);
}

// the road ahead, opened through what stands before it: its own small picture (scripts/way.gd, way_mask.gdshader), round what is open
uniform sampler2D way_t : filter_linear, repeat_disable;
uniform vec4 way_box = vec4(1.0, 1.0, 0.0, 0.0);
uniform float way_y = 0.0;
vec2 way_at(vec3 p) {        // how far open, and the road's y there
	vec2 q = vec2(p.x, p.y * SP + p.z * CP);
	if (q.x < way_box.x || q.y < way_box.y || q.x > way_box.z || q.y > way_box.w) return vec2(0.0);
	vec2 a = textureLod(way_t, (q - way_box.xy) / (way_box.zw - way_box.xy), 0.0).rg;
	return vec2(a.r, (a.g - 0.5) * 128.0 + way_y);
}

