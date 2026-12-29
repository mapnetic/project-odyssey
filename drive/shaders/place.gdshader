shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "place.gdshaderinc"
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D now_t : filter_linear, repeat_disable;           // the picture in the light of the hour (scripts/bake.gd), roots
uniform sampler2D was_t : filter_linear, repeat_disable;           // and a little before
uniform sampler2D under_now_t : filter_linear, repeat_disable;
uniform sampler2D under_was_t : filter_linear, repeat_disable;
uniform float now_k = 1.0;
uniform sampler2D tint_t : source_color, filter_linear_mipmap, repeat_disable;        // the colours without light, for the headlights
uniform sampler2D face_t : filter_linear_mipmap, repeat_disable;
uniform float film[18];                                                               // (tools/relit.py)
uniform float paper = 0.0;                                         // 1: the archive's map, where nothing is scanned (scripts/archive.gd)
uniform sampler2D scan_t : filter_linear, repeat_disable;          // from above: 0 the paper .. 0.35 points .. 1 as it is
uniform sampler2D seen_t : filter_linear, repeat_disable;          // the same on the picture, smaller (place_scan.gdshader)
uniform sampler2D ink_t : filter_linear, repeat_disable;
uniform sampler2D paper_t : source_color, filter_linear, repeat_disable;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// the picture larger than its pixels: Catmull-Rom, sharper than the plain blend
vec3 picture(sampler2D pic, vec2 uv) {
	vec2 n = vec2(textureSize(pic, 0));
	vec2 fw = fwidth(uv) * n;
	if (max(fw.x, fw.y) > 0.9) return texture(pic, uv).rgb;
	vec2 s = uv * n, c = floor(s - 0.5) + 0.5, f = s - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2, p0 = (c - 1.0) / n, p3 = (c + 2.0) / n, p12 = (c + w2 / w12) / n;
	vec3 r = textureLod(pic, vec2(p12.x, p0.y), 0.0).rgb * w12.x * w0.y
		+ textureLod(pic, vec2(p0.x, p12.y), 0.0).rgb * w0.x * w12.y
		+ textureLod(pic, p12, 0.0).rgb * w12.x * w12.y
		+ textureLod(pic, vec2(p3.x, p12.y), 0.0).rgb * w3.x * w12.y
		+ textureLod(pic, vec2(p12.x, p3.y), 0.0).rgb * w12.x * w3.y;
	float w = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
	return max(r / w, vec3(0.0));
}
// the same, for the one painted in the game (a shader's function takes one kind of texture)
vec3 painted(sampler2D pic, vec2 uv) {
	vec2 n = vec2(textureSize(pic, 0));
	vec2 fw = fwidth(uv) * n;
	if (max(fw.x, fw.y) > (n.x > 8000.0 ? 1.7 : 0.9)) {        // (0.05 m a dot: its finest things are two dots wide, one look is enough for longer; four made fewer pixels slower than more)                                                  // (from far: no smaller copies of it are kept)
		vec2 d = max(fw, vec2(1.0)) * 0.25 / n;
		return 0.25 * (textureLod(pic, uv + d, 0.0).rgb + textureLod(pic, uv - d, 0.0).rgb + textureLod(pic, uv + vec2(d.x, -d.y), 0.0).rgb + textureLod(pic, uv + vec2(-d.x, d.y), 0.0).rgb);
	}
	if (n.x > 8000.0) return textureLod(pic, uv, 0.0).rgb;                          // (0.05 m a dot: the plain blend looks the same, a quarter of the work less)
	vec2 s = uv * n, c = floor(s - 0.5) + 0.5, f = s - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2, p0 = (c - 1.0) / n, p3 = (c + 2.0) / n, p12 = (c + w2 / w12) / n;
	vec3 r = textureLod(pic, vec2(p12.x, p0.y), 0.0).rgb * w12.x * w0.y
		+ textureLod(pic, vec2(p0.x, p12.y), 0.0).rgb * w0.x * w12.y
		+ textureLod(pic, p12, 0.0).rgb * w12.x * w12.y
		+ textureLod(pic, vec2(p3.x, p12.y), 0.0).rgb * w3.x * w12.y
		+ textureLod(pic, vec2(p12.x, p3.y), 0.0).rgb * w12.x * w3.y;
	float w = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
	return max(r / w, vec3(0.0));
}

uniform vec3 low_mid = vec3(0.0, 0.0, 0.55);          // the two boxes that throw the car's shadow
uniform vec3 low_half = vec3(2.15, 0.8, 0.33);
uniform vec3 high_mid = vec3(-0.3, 0.0, 1.2);
uniform vec3 high_half = vec3(0.8, 0.62, 0.42);
// how much of the ray from a (the car's own axes) toward the sun goes through a box
float through(vec3 a, vec3 d, vec3 mid, vec3 h) {
	vec3 m = (a - mid) / d, k = abs(h / d);
	vec3 t1 = -m - k, t2 = -m + k;
	float tn = max(max(max(t1.x, t1.y), t1.z), 0.0), tf = min(min(t2.x, t2.y), t2.z);
	return smoothstep(0.0, 0.22, tf - tn);
}

// can the headlights reach what is seen at far (m from the car on the picture)? it may stand up to 20 m high, so a line of places is asked about
bool ahead(vec2 far) {
	if (lamp < 0.01 || dot(far, far) > 8100.0) return false;
	vec2 f = vec2(cos(car.w), sin(car.w)), l = vec2(-f.y, f.x);
	vec2 a = vec2(far.x, far.y / SP), b = a - vec2(0.0, 20.0 * CP / SP);
	vec2 along = vec2(dot(a, f), dot(b, f)) * 0.78 + 1.0, across = vec2(dot(a, l), dot(b, l));
	return max(along.x - across.x, along.y - across.y) > 0.0 && max(along.x + across.x, along.y + across.y) > 0.0 && max(along.x, along.y) > 0.0;
}

// the archive's map: paper, its ink sharp however near one is
vec3 drawn(vec2 uv) {
	float a = textureLod(ink_t, uv, 0.0).r;
	vec3 c = textureLod(paper_t, uv, 0.0).rgb;
	return mix(c, vec3(0.026, 0.020, 0.016), a * 0.92) * 0.97;
}
// what the scanning has of it: the LiDAR's points on the paper first, then the thing itself round them, dab by dab
vec3 uncover(vec3 real, vec2 uv, vec3 p, float m, float up) {
	vec3 c = drawn(uv);
	if (m < 0.004) return c;
	vec2 q = vec2(p.x, p.y * SP + p.z * CP) / 0.42, i = floor(q);
	vec2 o = vec2(dab(i), dab(i + 37.0));
	float on = smoothstep(o.x * 0.62, o.x * 0.62 + 0.04, m);
	float r = length(q - i - 0.3 - 0.4 * vec2(o.y, fract(o.x * 7.0)));
	float px = fwidth(q.x);
	float dot_ = on * (1.0 - smoothstep(0.17 - px * 0.5, 0.17 + px, r));
	float a = smoothstep(0.38, 0.95, m);
	float in_ = smoothstep(-0.10, 0.02, a * 1.12 - 0.02 - (0.55 * dabs(q * 0.55) + 0.45 * dabs(q * 1.7 + 5.0)) - 0.10 * (1.0 - a));
	in_ = m > 0.97 ? 1.0 : in_;
	c *= 1.0 - 0.30 * smoothstep(0.0, 0.3, m);                         // (the paper goes dark under them)
	c = mix(c, real, in_);
	vec3 amber = mix(vec3(0.95, 0.42, 0.07), vec3(1.0, 0.86, 0.52), clamp(up / 6.0, 0.0, 1.0));
	return mix(c, amber, dot_ * (1.0 - smoothstep(0.5, 0.95, m)));
}

// the road ahead, opened through what stands before it (scripts/way.gd): its points on the picture (x, v), their y, how far open
uniform vec4 way[14];
uniform vec4 way_box = vec4(1.0, 1.0, 0.0, 0.0);
vec2 way_at(vec3 p) {        // how far open, and the road's y there
	vec2 q = vec2(p.x, p.y * SP + p.z * CP), got = vec2(0.0);
	if (q.x < way_box.x || q.y < way_box.y || q.x > way_box.z || q.y > way_box.w) return got;
	for (int i = 0; i < 13; i++) {
		vec4 a = way[i], b = way[i + 1];
		if (max(a.w, b.w) < 0.01) continue;
		vec2 l = b.xy - a.xy;
		float t = clamp(dot(q - a.xy, l) / max(dot(l, l), 0.01), 0.0, 1.0);
		float o = mix(a.w, b.w, t) * (1.0 - smoothstep(3.0, 6.2, length((q - a.xy - l * t) * vec2(1.0, 1.2))));
		if (o > got.x) got = vec2(o, mix(a.z, b.z, t));
	}
	return got;
}

// the picture as it is
vec3 as_it_is(vec3 p, vec2 uv) {
	// what stands here is asked only where it matters: near the car, in its opening, in its lamps' reach (else a tenth of the work for nothing)
	float h = 0.0, gy = 0.0, k = 0.0;
	vec3 g = p;
	vec2 far = vec2(p.x - car.x, p.y * SP + p.z * CP - (car.y * SP + car.z * CP));       // from the car, on the picture
	bool lamps_on = ahead(far);
	vec2 on_way = way_at(p);
	bool near = on_way.x > 0.001 || dot(far, far) < 200.0 || home_h.w > 0.001 || relit < 0.5 || lamps_on || open_at(p) > 0.001;
	if (near) {
		h = textureLod(hide_t, uv, 0.0).r * hide_m;
		gy = textureLod(ground_y_t, uv, 0.0).r;
		// the opening: only through what stands in front of the car
		g = vec3(p.x, gy, (win.y + (1.0 - uv.y) * win.w - gy * SP) / CP);     // the ground at this pixel
		k = open_at(p) * step(0.3, h) * smoothstep(-1.0, 0.5, who.y - (gy - h));
		k = max(k, on_way.x * step(0.3, h) * smoothstep(-1.0, 0.5, on_way.y - (gy - h)));
		k = max(k * 0.9, step(0.3, h) * gone(vec2(p.x, gy - h)));
	}
	float sh = 0.0, ao = 0.0;
	// the car's shadow, where the ground is seen and the sun is on it
	vec2 r = near ? g.xy - car.xy : vec2(1e4);
	if (dot(r, r) < 100.0) {
		float c = cos(car.w), s = sin(car.w);
		vec3 a = vec3(r.x * c + r.y * s, -r.x * s + r.y * c, g.z - car.z);
		vec3 d = vec3(to_sun.x * c + to_sun.y * s, -to_sun.x * s + to_sun.y * c, to_sun.z);
		d += vec3(1e-4);
		if (oil > 0.5) a.xy += (vec2(dabs(g.xy * vec2(3.0, 9.0)), dabs(g.yx * vec2(9.0, 3.0) + 7.0)) - 0.5) * 0.30;      // (a brush's edge)
		a.z = clamp(a.z, -0.1, 0.1);
		sh = max(through(a, d, low_mid, low_half),
			through(a, d, high_mid, high_half));
		vec2 q = max(abs(a.xy) - vec2(2.0, 0.68), 0.0);
		ao = 1.0 - smoothstep(0.0, 0.55, length(q));                        // (dark under the car itself)
		float ground = max(1.0 - smoothstep(0.1, 0.5, h), k);
		sh *= ground;
		ao *= ground;
	}
	vec3 col;
	if (relit > 0.5) {
		col = painted(now_t, uv);
		if (now_k < 0.999) col = max(col + (textureLod(was_t, uv, 0.0).rgb - textureLod(now_t, uv, 0.0).rgb) * (1.0 - now_k), vec3(0.0));
		if (k > 0.001) col = mix(col, mix(texture(under_was_t, uv).rgb, texture(under_now_t, uv).rgb, now_k), k);
		col *= col;
		if (oil > 0.5) col *= mix(vec3(1.0), vec3(0.40, 0.36, 0.50), sh * 0.92);
		else if (sh > 0.001) {                                                         // the car's shade: the sky's light alone is left
			vec3 sky = vec3(film[15], film[16], film[17]) * day_sky * 0.46;
			vec3 sun = vec3(film[0], film[1], film[2]) * day_sun * max(to_sun.z, 0.0);
			col *= mix(vec3(1.0), pow(sky / (sky + sun), vec3(film[13])), sh * sun_at(g + vec3(0.0, 0.0, 0.1)));
		}
		col *= 1.0 - 0.62 * ao;
		if (lamps_on && dot(r, r) < 6400.0) {
			vec3 on = mix(vec3(p.x, gy - h, 0.0), g, k);
			on.z = (win.y + (1.0 - uv.y) * win.w - on.y * SP) / CP;
			// (outside both cones, and a little more: nothing to work out)
			vec3 o = on - car.xyz;
			float fore = o.x * cos(car.w) + o.y * sin(car.w);
			vec3 b = vec3(0.0);
			if (fore > 0.0 && fore * fore > 0.55 * (dot(o, o) - 25.0)) b = beams(on, textureLod(face_t, uv, 0.0).xyz * 2.0 - 1.0) * (1.0 - ao);
			if (b.r > 0.002) {
				vec3 m = pow(textureLod(tint_t, uv, 0.0).rgb * b * film[12] * 1.15, vec3(film[13]));
				col += m / (1.0 + m);
			}
		}
	} else {
		float lit = texture(light_t, uv).r;
		col = mix(picture(map_t, uv), texture(under_t, uv).rgb, k);
		col *= mix(vec3(1.0), vec3(0.20, 0.23, 0.30), sh * lit);
		col *= 1.0 - 0.62 * ao * (1.0 - 0.5 * sh * lit);
	}
	return col;
}

void fragment() {
	vec3 p = place_of(wp);
	vec2 uv = uv_of(p);
	// (first the small one, then only what it calls for: nearly all of the screen is wholly paper or wholly seen)
	float m = paper > 0.5 ? textureLod(seen_t, uv, 0.0).r : 1.0;
	vec3 c;
	if (m < 0.003) c = drawn(uv);
	else {
		c = as_it_is(p, uv);
		if (m < 0.985) {
			float h = textureLod(hide_t, uv, 0.0).r * hide_m, gy = textureLod(ground_y_t, uv, 0.0).r;
			m = textureLod(scan_t, vec2(p.x - org.x, org.y - (gy - h)) / size + 0.5, 0.0).r;
			if (m < 0.985) c = uncover(c, uv, vec3(p.x, gy, (win.y + (1.0 - uv.y) * win.w - gy * SP) / CP), m, h * SP / CP);
		}
	}
	ALBEDO = c;
}
