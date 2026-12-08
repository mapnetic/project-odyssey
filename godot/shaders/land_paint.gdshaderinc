// The land in the cockpit view, shared by its two shaders (land_ground: the whole surface, every 40 m; land_near:
// the ground round the eye, every 20 m): over the picture from straight above, the map's detailed blocks (the
// oblique render, 35 degrees down from the south: the painting itself), laid on the ground from the direction they
// were taken, where that camera saw the ground and saw it well: the ground's place on the picture is the map's own
// formula; how well it was seen (seen) is how far the picture's rows climb over the ground behind it, per 40 m. The
// painting the more, the nearer the eye looks the way that camera did (seen against it, its houses lean, its slopes
// face away); the picture from above brought to the painting's colours, place by place (fix), so the two meet
// without a change of colour.

uniform sampler2D fix : filter_linear, repeat_disable;    // what brings it to the painting's colours (linear light)
uniform vec4 fix_at;                        // x0, y1 (m), and the field's metres per texel
uniform vec2 fix_n;                         // its texels: columns, rows
uniform sampler2D seen : filter_linear, repeat_disable;   // m: the picture's rows gained over the ground behind
uniform vec4 seen_at;                       // x0, y1 (m), and the texture's metres per texel, its texels across
uniform vec2 seen_n;                        // its texels: columns, rows
uniform vec2 seen_ramp = vec2(12.0, 26.0);  // m gained per texel: the painting from not at all to wholly
uniform vec4 frame;                         // u0, v0 + size sin(pitch), mpp, 0
uniform vec2 pitch_sc;                      // sin, cos of the map's pitch
uniform vec3 paint_dir;                     // the way the map's camera looks (Godot's axes)
uniform vec2 facing_ramp = vec2(0.0, 0.75); // the eye's ray against it (cosine): the painting not at all, wholly
// up to six pieces of the map: where each lies on the frame (px), its pixels, its fade at the sides (its own px)
uniform sampler2D map0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map4 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map5 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 at0; uniform vec4 at1; uniform vec4 at2; uniform vec4 at3; uniform vec4 at4; uniform vec4 at5;
uniform vec4 fade0; uniform vec4 fade1; uniform vec4 fade2; uniform vec4 fade3; uniform vec4 fade4; uniform vec4 fade5;
uniform int pieces = 0;

float fade(float d, float w) {
	return w > 0.0 ? smoothstep(0.0, w, d) : 1.0;
}

// A point of the ground (Godot's axes) on the map's frame (its pixels).
vec2 frame_px(vec3 world) {
	return vec2((world.x - frame.x) / frame.z, (frame.y - (-world.z * pitch_sc.x + world.y * pitch_sc.y)) / frame.z);
}

// a piece over the pieces before it (acc: their colour, premultiplied, and how much of the ground they cover): at
// (its place on the frame: x, y; its size: w, h), its fade at the sides. The pieces are joined first, how well the
// ground was seen weighs them once, after (weighed piece by piece, an overlap would read twice as strong: a band).
// Read only where it lies, its detail level from the frame's pixels' change across the screen's (dx, dy: taken
// outside any branch; inside one they are not defined along the piece's edge, a thin line there).
vec4 over(vec4 acc, sampler2D tex, vec4 at, vec4 f, vec2 p, vec2 dx, vec2 dy) {
	vec2 q = p - at.xy;
	if (q.x < 0.0 || q.y < 0.0 || q.x > at.z || q.y > at.w) {
		return acc;
	}
	vec3 t = textureGrad(tex, q / at.zw, dx / at.zw, dy / at.zw).rgb;
	float w = fade(q.x, f.x) * fade(q.y, f.y) * fade(at.z - q.x, f.z) * fade(at.w - q.y, f.w);
	return mix(acc, vec4(t, 1.0), w);
}

// The painting at a point of the ground seen from the eye (p: its place on the frame; p_dx, p_dy: that place's
// change across the screen's pixels, taken in fragment()): its colour, premultiplied by its share (rgb), and its
// share (a).
vec4 painting(vec3 world, vec3 eye, vec2 p, vec2 p_dx, vec2 p_dy) {
	if (pieces <= 0) {
		return vec4(0.0);
	}
	vec2 st = vec2((world.x - seen_at.x) / seen_at.z + 0.5, (seen_at.y + world.z) / seen_at.z + 0.5) / seen_n;
	float how = smoothstep(seen_ramp.x, seen_ramp.y, texture(seen, st).r)
			* smoothstep(facing_ramp.x, facing_ramp.y, dot(normalize(world - eye), paint_dir));
	if (how <= 0.0) {                   // (none read where the painting is not laid)
		return vec4(0.0);
	}
	vec4 acc = over(vec4(0.0), map0, at0, fade0, p, p_dx, p_dy);
	if (pieces > 1) { acc = over(acc, map1, at1, fade1, p, p_dx, p_dy); }
	if (pieces > 2) { acc = over(acc, map2, at2, fade2, p, p_dx, p_dy); }
	if (pieces > 3) { acc = over(acc, map3, at3, fade3, p, p_dx, p_dy); }
	if (pieces > 4) { acc = over(acc, map4, at4, fade4, p, p_dx, p_dy); }
	if (pieces > 5) { acc = over(acc, map5, at5, fade5, p, p_dx, p_dy); }
	return vec4(acc.rgb * how, acc.a * how);
}

// What brings the picture from above to the painting's colours at a point of the ground.
vec3 fixed(vec3 world) {
	return texture(fix, vec2((world.x - fix_at.x) / fix_at.z + 0.5, (fix_at.y + world.z) / fix_at.z + 0.5) / fix_n).rgb;
}
