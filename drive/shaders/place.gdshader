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
	if (max(fw.x, fw.y) > 0.9) {                                                  // (from far: no smaller copies of it are kept)
		vec2 d = max(fw, vec2(1.0)) * 0.25 / n;
		return 0.25 * (textureLod(pic, uv + d, 0.0).rgb + textureLod(pic, uv - d, 0.0).rgb + textureLod(pic, uv + vec2(d.x, -d.y), 0.0).rgb + textureLod(pic, uv + vec2(-d.x, d.y), 0.0).rgb);
	}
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

// how much of the ray from a (the car's own axes) toward the sun goes through a box
float through(vec3 a, vec3 d, vec3 mid, vec3 h) {
	vec3 m = (a - mid) / d, k = abs(h / d);
	vec3 t1 = -m - k, t2 = -m + k;
	float tn = max(max(max(t1.x, t1.y), t1.z), 0.0), tf = min(min(t2.x, t2.y), t2.z);
	return smoothstep(0.0, 0.22, tf - tn);
}

// from near, a dot of the picture (0.1 m) is several of the screen's: what is finer is made up here (drive.gd: near)
uniform float near = 0.0;
uniform sampler2D near_t : filter_linear_mipmap, repeat_enable;      // grass, gravel, asphalt, plaster (tools/near.py)
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;     // clouds
uniform sampler2D roads_t : filter_linear, repeat_disable;           // how far inside the asphalt, the lane

// blades, stones, grit: how much lighter or darker (1: as it is). c: the picture there, its root; g: the ground; h: how far off the ground
float grain(vec3 c, vec3 g, vec2 uv, float h, float k) {
	vec2 q = vec2(uv.x * win.z, uv.y * win.w) / 6.0;                             // (the picture's own metres: a tile is 6)
	float big = texture(noise_t, q * 0.37).r;
	vec4 a = mix(texture(near_t, q), texture(near_t, q * 0.91 + vec2(0.37, 0.61)), smoothstep(0.40, 0.60, big)) - 0.5;   // (two, by patches: it does not repeat)
	float low = max(1.0 - smoothstep(0.08, 0.35, h), k);
	vec2 s = texture(roads_t, vec2(g.x - org.x, org.y - g.y) / size + 0.5).rg * 255.0 / 40.0 - 3.2;
	float black = smoothstep(-0.05, 0.05, s.r), stony = max(smoothstep(-0.95, -0.6, s.r), smoothstep(-0.3, 0.1, s.g));
	float bare = 1.0 - smoothstep(-0.03, 0.03, c.g - c.r);                       // (no green in it: trodden earth)
	float grass = mix(a.r * 1.15 + (big - 0.5) * 0.10, a.r * 0.4 + a.g * 0.45, bare * 0.7);
	return 1.0 + mix(a.a * 0.17, mix(mix(grass, a.g * 0.95, stony), a.b * 0.62, black), low);
}

void fragment() {
	vec3 p = place_of(wp);
	vec2 uv = uv_of(p);
	float h = texture(hide_t, uv).r * 25.5;
	float gy = texture(ground_y_t, uv).r;
	// the opening: only through what stands in front of the car
	vec3 g = vec3(p.x, gy, (win.y + (1.0 - uv.y) * win.w - gy * SP) / CP);     // the ground at this pixel
	float k = open_at(p) * step(0.3, h) * smoothstep(-1.0, 0.5, who.y - (gy - h));
	k = max(k * 0.9, step(0.3, h) * gone(vec2(p.x, gy - h)));
	float sh = 0.0, ao = 0.0;
	// the car's shadow, where the ground is seen and the sun is on it
	vec2 r = g.xy - car.xy;
	if (dot(r, r) < 100.0) {
		float c = cos(car.w), s = sin(car.w);
		vec3 a = vec3(r.x * c + r.y * s, -r.x * s + r.y * c, g.z - car.z);
		vec3 d = vec3(to_sun.x * c + to_sun.y * s, -to_sun.x * s + to_sun.y * c, to_sun.z);
		d += vec3(1e-4);
		a.z = clamp(a.z, -0.1, 0.1);
		sh = max(through(a, d, vec3(0.0, 0.0, 0.55), vec3(2.15, 0.8, 0.33)),
			through(a, d, vec3(-0.3, 0.0, 1.2), vec3(0.8, 0.62, 0.42)));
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
		float fine = near > 0.0 ? mix(1.0, max(grain(col, g, uv, h, k), 0.0), near) : 1.0;
		col *= col;
		if (sh > 0.001) {                                                         // the car's shade: the sky's light alone is left
			vec3 sky = vec3(film[15], film[16], film[17]) * day_sky * 0.46;
			vec3 sun = vec3(film[0], film[1], film[2]) * day_sun * max(to_sun.z, 0.0);
			col *= mix(vec3(1.0), pow(sky / (sky + sun), vec3(film[13])), sh * sun_at(g + vec3(0.0, 0.0, 0.1)));
		}
		col *= 1.0 - 0.62 * ao;
		if (lamp > 0.01 && dot(r, r) < 6400.0) {
			vec3 on = mix(vec3(p.x, gy - h, 0.0), g, k);
			on.z = (win.y + (1.0 - uv.y) * win.w - on.y * SP) / CP;
			vec3 b = beams(on, texture(face_t, uv).xyz * 2.0 - 1.0) * (1.0 - ao);
			if (b.r > 0.002) {
				vec3 m = pow(texture(tint_t, uv).rgb * b * film[12] * 1.15, vec3(film[13]));
				col += m / (1.0 + m);
			}
		}
		col *= fine * fine;
	} else {
		float lit = texture(light_t, uv).r;
		col = mix(picture(map_t, uv), texture(under_t, uv).rgb, k);
		col *= mix(vec3(1.0), vec3(0.20, 0.23, 0.30), sh * lit);
		col *= 1.0 - 0.62 * ao * (1.0 - 0.5 * sh * lit);
	}
	ALBEDO = col;
}
