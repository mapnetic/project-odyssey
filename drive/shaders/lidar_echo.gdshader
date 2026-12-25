// (the game's godot/shaders/lidar_edges.gdshader, for the car's window)
// BOT-1's LiDAR seen as an echo of the world's shapes (Adrian, 21 Dec 2026, a picture of a game's "eye" view: the
// stones, the shelves, a man, all dark, their edges glowing ice blue; "would the LiDAR cost much if we made it look
// like this?"; then "do the probe on BOT-1"). A full-screen pass over the LiDAR's view, after it is drawn: from the
// depth alone (the Compatibility renderer gives no normals) each pixel's place is made again, its face's way from
// its neighbours'; where the depth breaks (an outline) or the face turns (a fold, a crease) it glows; the faces
// turned away from the eye glow a little (a rim); the rest dark. What the LiDAR drew there (its points, its lines)
// shows through, tinted. A frost of sparks on the edges, fixed to the world (not swimming with the eye). Far off,
// it fades into the dark. Cheap: nine reads of the depth and one of the view, once a pixel.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D view_tex : hint_screen_texture, filter_linear;
uniform vec3 glow = vec3(0.42, 0.86, 1.0);      // the edges' ice blue
uniform vec3 dark = vec3(0.006, 0.016, 0.026);  // the faces'
uniform float reach = 260.0;                    // m: the shapes fade out so far off
uniform float width = 1.0;                      // the edges' width, in pixels (at 1080 lines: more at 4K)

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);       // (the quad over the whole screen, wherever the camera looks)
}

vec3 place(vec2 uv, mat4 inv_proj) {            // the pixel's place, in the eye's frame (m)
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 px = width * max(1.0, VIEWPORT_SIZE.y / 1080.0) / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 c = place(uv, INV_PROJECTION_MATRIX);
	vec3 l = place(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 r = place(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 b = place(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 t = place(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float z = -c.z;
	vec3 seen = texture(view_tex, uv).rgb;
	float sky = step(5000.0, z);                // (nothing there: the sky)
	// its face's way: from the nearer neighbour on each side (so an outline does not bend it)
	vec3 dx = abs(r.z - c.z) < abs(c.z - l.z) ? r - c : c - l;
	vec3 dy = abs(t.z - c.z) < abs(c.z - b.z) ? t - c : c - b;
	vec3 n = normalize(cross(dx, dy));
	vec3 to_eye = normalize(-c);
	if (dot(n, to_eye) < 0.0) n = -n;
	// an outline: the depth breaking; a fold: the depth's slope breaking
	float lin = abs(l.z + r.z - 2.0 * c.z) + abs(b.z + t.z - 2.0 * c.z);
	float outline = smoothstep(0.02, 0.08, lin / max(z, 0.5));
	float jump = max(max(abs(l.z - c.z), abs(r.z - c.z)), max(abs(b.z - c.z), abs(t.z - c.z)));
	outline = max(outline, smoothstep(0.03, 0.12, jump / max(z, 0.5)));
	vec2 px4 = px * 3.5;                        // (a wider ring: the folds, softer, a few pixels wide)
	float l4 = place(uv - vec2(px4.x, 0.0), INV_PROJECTION_MATRIX).z;
	float r4 = place(uv + vec2(px4.x, 0.0), INV_PROJECTION_MATRIX).z;
	float b4 = place(uv - vec2(0.0, px4.y), INV_PROJECTION_MATRIX).z;
	float t4 = place(uv + vec2(0.0, px4.y), INV_PROJECTION_MATRIX).z;
	float fold = abs(l4 + r4 - 2.0 * c.z) + abs(b4 + t4 - 2.0 * c.z);
	fold = smoothstep(0.015, 0.09, fold / max(z, 0.5)) * (1.0 - outline);
	float rim = pow(1.0 - clamp(dot(n, to_eye), 0.0, 1.0), 6.0);
	// the frost: fine sparks, about a pixel each, thick on the edges, rare on the faces
	vec3 w = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;
	float cell = max(0.004, z * 0.0022 / max(1.0, VIEWPORT_SIZE.y / 1080.0));
	float spark = step(0.965 - 0.35 * outline - 0.08 * rim, hash(floor(w / cell) + 0.5));
	float near = 1.0 - smoothstep(reach * 0.35, reach, z);
	float lit = near * (outline * 0.95 + fold * 0.4 + rim * 0.22 + spark * (0.25 + 0.6 * outline + 0.5 * fold));
	float own = smoothstep(0.5, 0.9, dot(seen, vec3(0.3, 0.55, 0.15)));   // (the LiDAR's own lines, through)
	vec3 col = dark * (0.4 + 0.6 * near) + glow * lit + glow * own * 0.6 * (0.3 + 0.7 * near);
	col += glow * glow * smoothstep(0.7, 1.4, lit) * 0.5;   // (the brightest edges whiter)
	col = mix(col, dark * 0.6, sky);
	ALBEDO = col;
}
