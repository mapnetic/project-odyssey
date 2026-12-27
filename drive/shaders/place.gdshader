shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "place.gdshaderinc"
uniform sampler2D map_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tint_t : source_color, filter_linear_mipmap, repeat_disable;        // the colours without light
uniform sampler2D face_t : filter_linear_mipmap, repeat_disable;                      // where it looks; the sky that reaches it
uniform sampler2D under_tint_t : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D under_face_t : filter_linear_mipmap, repeat_disable;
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

// a surface of this colour, looking so, at p: in the light of the hour, then as painted-map's picture shows it
vec3 seen_as(vec3 tint, vec4 face, vec3 p, float shadow, float under_car) {
	vec3 n = face.xyz * 2.0 - 1.0;
	float crown = 1.0 - smoothstep(0.72, 0.86, length(n));                    // (tools/relit.py marks them so)
	float up = p.z - org.z;
	vec3 out_ = abs(n.z) < 0.5 && crown < 0.5 ? vec3(n.xy, 0.0) * 0.85 : vec3(0.0);   // (a wall: what stands before it, not its own eaves)
	float sun_ = crown > 0.5 ? smoothstep(-2.5, 1.5, up - shade_at(p.xy)) : sun_at(p + out_ + vec3(0.0, 0.0, 0.08));
	vec3 sky = vec3(film[15], film[16], film[17]) * day_sky * max(face.a * 0.8, 0.14) * under_car;
	vec3 sun = vec3(film[0], film[1], film[2]) * day_sun * max(0.0, (dot(n, to_sun) + 0.06) / 1.06) * sun_ * shadow;
	vec3 l = tint * (sky + sun + beams(p, n) * under_car);
	vec3 m = max(l + vec3(dot(l, vec3(film[3], film[4], film[5])), dot(l, vec3(film[6], film[7], film[8])), dot(l, vec3(film[9], film[10], film[11]))), vec3(0.0)) * film[12];
	m = pow(m, vec3(film[13]));
	return dim(m * (1.0 + m * film[14]) / (1.0 + m));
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
		vec3 on = vec3(p.x, gy - h, 0.0);                                         // (what is seen here, in the place)
		on.z = (win.y + (1.0 - uv.y) * win.w - on.y * SP) / CP;
		col = seen_as(picture(tint_t, uv), texture(face_t, uv), on, 1.0 - sh, 1.0 - 0.75 * ao);
		if (k > 0.001) col = mix(col, seen_as(texture(under_tint_t, uv).rgb, texture(under_face_t, uv), g, 1.0 - sh, 1.0 - 0.75 * ao), k);
	} else {
		float lit = texture(light_t, uv).r;
		col = mix(picture(map_t, uv), texture(under_t, uv).rgb, k);
		col *= mix(vec3(1.0), vec3(0.20, 0.23, 0.30), sh * lit);
		col *= 1.0 - 0.62 * ao * (1.0 - 0.5 * sh * lit);
	}
	ALBEDO = col;
}
