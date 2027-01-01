shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// a square of a large place (scripts/wide.gd): the render as it is, the car's shadow on it, opened where it hides the car or the road ahead
#include "place.gdshaderinc"
#include "place_open.gdshaderinc"
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform float fine = 1.0;                                          // 0: the picture alone is there
uniform sampler2D walk_t : filter_linear, repeat_disable;                 // the walking machine's shadow (scripts/spider.gd) ...
uniform float aloft = 0.0;                                         // (1: it is high in the air)
uniform vec3 walk = vec3(0.0);                                     // ... on the picture: its middle, how wide; 0: none
uniform float lost = 0.0;                                          // the roads are gone (tools/lost.py) ...
uniform sampler2D lost_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D done_t : hint_default_black, filter_linear, repeat_disable;       // ... but where they are mended (scripts/wide.gd)
uniform sampler2D was_t : source_color, filter_linear_mipmap, repeat_disable;       // the picture before a house was built on (scripts/houses.gd) ...
uniform float born = 1.0;                                          // ... passing into this one, 0..1
uniform vec3 cut_at = vec3(0.0);                                   // the woods over a house being cleared (scripts/fell.gd): its middle on the picture; z 1: now
uniform vec4 cut = vec4(0.0);                                      // each drone's way round it: where it began, how far it is
uniform float wooded = 0.0;                                        // the forest stands in it (scripts/wood.gd) ...
uniform sampler2D wood_shade_t : hint_default_black, filter_linear, repeat_disable;      // ... its shade on the ground
uniform float water_time = 0.0;
varying vec3 wp;

float ripple(vec2 q) { return dabs(q * 0.42) * 0.45 + dabs(q * 1.1 + 17.0) * 0.35 + dabs(q * 2.9 + 5.0) * 0.20; }

// the stream over what the picture shows at v: the thing seen there stands at (x, y, z)
vec3 watered(vec3 c, vec3 s, float v, float cloud, float shore) {
	float top = water_at(s.xy), d = top - s.z;
	if (d < 0.0) return c;
	vec2 q = vec2(s.x, (v - top * CP) / SP);                                // (where the water itself is seen)
	float now = flow_at(water_uv(s.xy));
	vec2 go = textureLod(run_t, water_uv(q), 0.0).rg * mix(0.5, 1.2, now / 3.0);
	float fast = length(go);
	// its waves go with it: two looks at them, each begun anew while the other is seen
	float t = water_time * 0.5, a = fract(t), b = fract(t + 0.5);
	vec2 w = vec2(1.0, 1.0);
	float wa = ripple((q - go * (a - 0.5) * 2.0) * w), wb = ripple((q - go * (b - 0.5) * 2.0) * w + 41.0);
	float wave = mix(wa, wb, abs(1.0 - 2.0 * a));
	float mud = smoothstep(0.4, 2.2, now);
	vec3 deep = mix(vec3(0.030, 0.062, 0.058), vec3(0.152, 0.141, 0.104), mud);      // (clear and dark; in the flood brown)
	float cover = 1.0 - exp(-d * mix(1.1, 3.2, mud));
	vec3 o = mix(c * mix(vec3(0.62, 0.72, 0.70), vec3(0.58, 0.52, 0.40), mud), deep, cover);
	o *= 0.62 + 0.80 * wave;
	o += vec3(0.085, 0.105, 0.120) * smoothstep(0.52, 0.80, wave) * (0.35 + 0.65 * cover) * (1.0 - 0.6 * cloud);           // (the sky on them)
	float white = smoothstep(1.6, 4.6, fast) * smoothstep(0.62, 0.80, wave) + shore * (1.0 - smoothstep(0.03, 0.22, d)) * smoothstep(0.42, 0.62, wave) * smoothstep(0.3, 1.5, fast) * 0.7;
	o = mix(o, mix(vec3(0.46, 0.49, 0.48), vec3(0.42, 0.37, 0.28), mud), clamp(white, 0.0, 1.0) * 0.75);
	return mix(c, o, smoothstep(0.0, 0.10, d));
}

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 p = place_of(wp);
	vec2 uv = uv_of(p);
	vec3 col = texture(map_t, uv).rgb;
	if (born < 1.0) {
		vec2 q = vec2(p.x, p.y * SP + p.z * CP);
		float n = dabs(q * 1.3) * 0.6 + dabs(q * 4.1) * 0.4;
		col = mix(texture(was_t, uv).rgb, col, smoothstep(n - 0.12, n + 0.12, born * 1.3 - 0.15));
	}
	if (cut_at.z > 0.5) {
		vec2 q = vec2(p.x, p.y * SP + p.z * CP);
		vec2 o = (q - cut_at.xy) / vec2(1.0, SP);
		float n = (dabs(q * 1.1) * 0.6 + dabs(q * 3.7) * 0.4 - 0.5) * 0.35, a = atan(o.y, o.x);
		vec2 on = mod(vec2(a) - cut.xz + 0.35 + n * 1.6, 6.2832);                // (it begins a little before it, unevenly)
		vec2 k = smoothstep(vec2(-0.07), vec2(0.07), cut.yw - on + 0.35 + n * 0.6) * smoothstep(0.0, 0.12, on) * smoothstep(0.0, 0.5, cut.yw);
		col = mix(texture(was_t, uv).rgb, col, max(k.x, k.y));
	}
	vec4 gone_ = vec4(0.0);                                        // (what lies on the road, and how far it covers it)
	if (lost > 0.5) {
		gone_ = texture(lost_t, uv);
		if (gone_.a > 0.003) {
			vec2 q = vec2(p.x, p.y * SP + p.z * CP);
			float n = dabs(q * 1.6) * 0.5 + dabs(q * 4.7) * 0.3 + dabs(q * 0.45) * 0.2;
			vec2 dn = texture(done_t, uv).rg * 1.2 - 0.12;
			float whole = smoothstep(n - 0.06, n + 0.10, dn.r), bare = smoothstep(n - 0.06, n + 0.10, dn.g);
			// cleared: bare earth, the road's own shadows on it, chips and roots, a tuft here and there
			float m = dabs(q * 2.3) * 0.5 + dabs(q * 7.0) * 0.5;
			vec3 earth = texture(map_t, uv).rgb * mix(vec3(0.40, 0.325, 0.235), vec3(0.68, 0.58, 0.45), m);
			earth *= 1.0 - 0.45 * smoothstep(0.70, 0.86, dabs(q * vec2(5.0, 8.5) + 31.0));
			earth = mix(earth, vec3(0.42, 0.33, 0.19) * 0.9, 0.55 * smoothstep(0.80, 0.90, dabs(q * vec2(9.0, 6.0) + 7.0)) * smoothstep(0.15, 0.35, texture(map_t, uv).g));
			gone_.rgb = mix(gone_.rgb, earth, bare * smoothstep(0.30, 0.42, 1.0 - 0.75 * dabs(q * 1.3 + 11.0)));
			if (wooded > 0.5) gone_.rgb *= mix(vec3(1.0), vec3(0.40, 0.42, 0.47), texture(wood_shade_t, uv).r);
			gone_.a *= 1.0 - whole;
			col = mix(col, gone_.rgb, gone_.a * (1.0 - smoothstep(0.15, 0.45, texture(hide_t, uv).r * hide_m)));
		}
	}
	float cloud = cloud_at(vec2(p.x, p.y * SP + p.z * CP));
	float v_ = p.y * SP + p.z * CP;
	if (water_box.z > 0.0 && fine > 0.5) {
		float h_ = textureLod(hide_t, uv, 0.0).r * hide_m, y_ = textureLod(ground_y_t, uv, 0.0).r - h_;
		col = watered(col, vec3(p.x, y_, (v_ - y_ * SP) / CP), v_, cloud, 1.0 - step(0.15, h_));       // (no foam round the crowns)
	}
	vec2 far = vec2(p.x - car.x, p.y * SP + p.z * CP - (car.y * SP + car.z * CP));
	vec2 on_way = way_at(p);
	if (on_way.x > 0.001 || dot(far, far) < (walk.z > 0.0 ? walk.z * walk.z * 0.5 : 200.0) || (walk.z > 0.0 && max(abs(p.x - walk.x), abs(p.y * SP + p.z * CP - walk.y)) < walk.z * 0.5) || open_at(p) > 0.001) {
		float h = fine * textureLod(hide_t, uv, 0.0).r * hide_m, gy = textureLod(ground_y_t, uv, 0.0).r;
		if (fine < 0.5) gy = (p.y * SP + p.z * CP - car.z * CP) / SP;                       // (as if level)
		vec3 g = vec3(p.x, gy, (win.y + (1.0 - uv.y) * win.w - gy * SP) / CP);
		float k = max(open_at(p) * smoothstep(-1.0, 0.5, who.y - (gy - h)), on_way.x * smoothstep(-1.0, 0.5, on_way.y - (gy - h)));
		k *= 0.9 * step(0.3, h);
		if (k > 0.001) {
			vec3 below = mix(textureLod(under_t, uv, 0.0).rgb, gone_.rgb, gone_.a);
			if (water_box.z > 0.0 && fine > 0.5) below = watered(below, vec3(g.xy, (v_ - g.y * SP) / CP), v_, cloud, 1.0);
			col = mix(col, below, k);
		}
		vec2 r = g.xy - car.xy;
		if (walk.z > 0.0) {
			vec2 q = (vec2(p.x, p.y * SP + p.z * CP) - walk.xy) / walk.z;
			if (max(abs(q.x), abs(q.y)) < 0.49) {
				q = vec2(q.x, -q.y) + 0.5;
				vec2 e = vec2(0.0035 * walk.z, 0.0) / walk.z;
				float sh = (textureLod(walk_t, q + e.xy, 0.0).a + textureLod(walk_t, q - e.xy, 0.0).a + textureLod(walk_t, q + e.yx, 0.0).a + textureLod(walk_t, q - e.yx, 0.0).a) * 0.25;
				float ground = max(max(1.0 - smoothstep(0.1, 0.5, h), k), 0.8 * wooded), lit = fine > 0.5 ? textureLod(light_t, uv, 0.0).r : 1.0;       // (on the crowns too)
				lit = mix(lit, 1.0, max(0.7 * step(0.5, wooded), 0.6 * aloft));
				col *= mix(vec3(1.0), vec3(0.24, 0.27, 0.36), sh * lit * ground * (1.0 - 0.8 * cloud));
				col *= 1.0 - 0.22 * (1.0 - aloft) * (1.0 - smoothstep(1.0, 13.0, length(r))) * ground;
			}
		} else if (dot(r, r) < 100.0) {
			float c = cos(car.w), s = sin(car.w);
			vec3 a = vec3(r.x * c + r.y * s, -r.x * s + r.y * c, clamp(g.z - car.z, -0.1, 0.1));
			vec3 d = vec3(to_sun.x * c + to_sun.y * s, -to_sun.x * s + to_sun.y * c, to_sun.z) + vec3(1e-4);
			float sh = max(through(a, d, low_mid, low_half), through(a, d, high_mid, high_half));
			float ao = 1.0 - smoothstep(0.0, 0.55, length(max(abs(a.xy) - foot, 0.0)));
			float ground = max(1.0 - smoothstep(0.1, 0.5, h), k), lit = fine > 0.5 ? textureLod(light_t, uv, 0.0).r : 1.0;
			col *= mix(vec3(1.0), vec3(0.24, 0.27, 0.36), sh * lit * ground);
			col *= 1.0 - 0.62 * ao * ground * (1.0 - 0.5 * sh * lit);
		}
	}
	ALBEDO = cloud > 0.0 ? clouded(col, cloud) : col;
}
