shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "place.gdshaderinc"
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 to_sun;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// the picture larger than its pixels: Catmull-Rom, sharper than the plain blend
vec3 picture(vec2 uv) {
	vec2 n = vec2(textureSize(map_t, 0));
	vec2 fw = fwidth(uv) * n;
	if (max(fw.x, fw.y) > 0.9) return texture(map_t, uv).rgb;
	vec2 s = uv * n, c = floor(s - 0.5) + 0.5, f = s - c;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2, p0 = (c - 1.0) / n, p3 = (c + 2.0) / n, p12 = (c + w2 / w12) / n;
	vec3 r = textureLod(map_t, vec2(p12.x, p0.y), 0.0).rgb * w12.x * w0.y
		+ textureLod(map_t, vec2(p0.x, p12.y), 0.0).rgb * w0.x * w12.y
		+ textureLod(map_t, p12, 0.0).rgb * w12.x * w12.y
		+ textureLod(map_t, vec2(p3.x, p12.y), 0.0).rgb * w3.x * w12.y
		+ textureLod(map_t, vec2(p12.x, p3.y), 0.0).rgb * w12.x * w3.y;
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

void fragment() {
	vec3 p = place_of(wp);
	vec2 uv = uv_of(p);
	vec3 col = picture(uv);
	float h = texture(hide_t, uv).r * 25.5;
	float gy = texture(ground_y_t, uv).r;
	// the opening: only through what stands in front of the car
	vec3 g = vec3(p.x, gy, (win.y + (1.0 - uv.y) * win.w - gy * SP) / CP);     // the ground at this pixel
	float k = open_at(p) * step(0.3, h) * smoothstep(-1.0, 0.5, who.y - (gy - h));
	k = max(k * 0.9, step(0.3, h) * gone(vec2(p.x, gy - h)));
	col = mix(col, texture(under_t, uv).rgb, k);
	// the car's shadow, where the ground is seen and the sun is on it
	vec2 r = g.xy - car.xy;
	if (dot(r, r) < 100.0) {
		float c = cos(car.w), s = sin(car.w);
		vec3 a = vec3(r.x * c + r.y * s, -r.x * s + r.y * c, g.z - car.z);
		vec3 d = vec3(to_sun.x * c + to_sun.y * s, -to_sun.x * s + to_sun.y * c, to_sun.z);
		d += vec3(1e-4);
		a.z = clamp(a.z, -0.1, 0.1);
		float sh = max(through(a, d, vec3(0.0, 0.0, 0.55), vec3(2.15, 0.8, 0.33)),
			through(a, d, vec3(-0.3, 0.0, 1.2), vec3(0.8, 0.62, 0.42)));
		vec2 q = max(abs(a.xy) - vec2(2.0, 0.68), 0.0);
		float ao = 1.0 - smoothstep(0.0, 0.55, length(q));                        // (dark under the car itself)
		float ground = max(1.0 - smoothstep(0.1, 0.5, h), k);
		float lit = texture(light_t, uv).r;
		col *= mix(vec3(1.0), vec3(0.20, 0.23, 0.30), sh * lit * ground);
		col *= 1.0 - 0.62 * ao * ground * (1.0 - 0.5 * sh * lit);
	}
	ALBEDO = col;
}
