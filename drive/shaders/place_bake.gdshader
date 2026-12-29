shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The picture from above in the light of an hour, painted into a texture (scripts/bake.gd): the colours of things, where
// they look, the sun with its shade and the sky on them; then as painted-map's picture shows it. No car in it.
#include "place.gdshaderinc"
uniform sampler2D tint_t : source_color, filter_linear, repeat_disable;               // the colours without light
uniform sampler2D face_t : filter_linear, repeat_disable;                             // where it looks; the sky that reaches it
uniform float film[18];                                                               // (tools/relit.py)
uniform sampler2D sun_t : filter_linear, repeat_disable;     // the sun as Blender worked it out at this hour (tools/suns.py), the root of its half
uniform vec4 sun_win = vec4(0.0);        // the piece of the picture it is of: from, how much of it (0: none)
uniform sampler2D oil_t : filter_linear, repeat_disable;     // the picture painted in oils (looks/oil.py), and the ground under what stands there
uniform sampler2D oil_u : filter_linear, repeat_disable;
uniform vec4 oil_win = vec4(0.0);        // the piece it is of, as sun_win
uniform float bare = 0.0;                // 1: the ground under what stands there
uniform vec2 part = vec2(0.0, 1.0);      // the strip being done: from, how much

void fragment() {
	vec2 uv = vec2(UV.x, part.x + UV.y * part.y);
	float gy = texture(ground_y_t, uv).r;
	vec3 p = vec3(win.x + uv.x * win.z, gy - texture(hide_t, uv).r * hide_m * (1.0 - bare), 0.0);
	p.z = (win.y + (1.0 - uv.y) * win.w - p.y * SP) / CP;
	vec4 face = texture(face_t, uv);
	vec3 tint = texture(tint_t, uv).rgb, n = face.xyz * 2.0 - 1.0;
	float crown = 1.0 - smoothstep(0.72, 0.86, length(n));                    // (tools/relit.py marks them so)
	vec3 out_ = abs(n.z) < 0.5 && crown < 0.5 ? vec3(n.xy, 0.0) * 0.85 : vec3(0.0);   // (a wall: what stands before it, not its own eaves)
	float sun_ = crown > 0.5 ? smoothstep(-2.5, 1.5, p.z - org.z - shade_at(p.xy)) : sun_at(p + out_ + vec3(0.0, 0.0, 0.08));
	vec3 sky = vec3(film[15], film[16], film[17]) * day_sky * max(face.a * 0.8, 0.14);
	vec3 sun = vec3(film[0], film[1], film[2]) * day_sun * max(0.0, (dot(n, to_sun) + 0.06) / 1.06) * sun_;
	if (sun_win.z > 0.0 && bare < 0.5) {
		vec2 at = (uv - sun_win.xy) / sun_win.zw, e = min(at, 1.0 - at) * sun_win.zw;
		vec3 b = textureLod(sun_t, at, 0.0).rgb;
		sun = mix(sun, vec3(film[0], film[1], film[2]) * day_sun * b * b * 2.0, step(0.0, min(e.x, e.y)));
	}
	vec3 l = tint * (sky + sun);
	vec3 m = max(l + vec3(dot(l, vec3(film[3], film[4], film[5])), dot(l, vec3(film[6], film[7], film[8])), dot(l, vec3(film[9], film[10], film[11]))), vec3(0.0)) * film[12];
	m = pow(m, vec3(film[13]));
	COLOR = vec4(sqrt(clamp(dim(m * (1.0 + m * film[14]) / (1.0 + m)), 0.0, 1.0)), 1.0);      // (its root: the dark needs the finer steps)
	if (oil_win.z > 0.0) {
		vec2 at = (uv - oil_win.xy) / oil_win.zw;
		vec2 past = vec2(step(oil_win.x, 0.001), step(0.999, oil_win.x + oil_win.z));       // (where it reaches the place's edge it goes on in the next one: no fading)
		vec2 e = vec2(min(at.x + past.x, 1.0 - at.x + past.y), min(at.y, 1.0 - at.y) * 0.5736);
		vec3 c = bare > 0.5 ? textureLod(oil_u, at, 0.0).rgb : textureLod(oil_t, at, 0.0).rgb;
		c = sqrt(c + 0.028 * exp(-11.0 * c));                                    // (so that the screen shows it as it was painted: measured with a grey scale)
		COLOR.rgb = mix(COLOR.rgb, c, smoothstep(0.0, 0.045, min(e.x, e.y)));
	}
}
