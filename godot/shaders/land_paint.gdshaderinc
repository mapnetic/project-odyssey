// The land in the cockpit view, shared by its two shaders (land_ground: the whole surface, every 40 m; land_near:
// the ground round the eye, every 20 m): over the picture from straight above, the map's detailed blocks (the
// oblique render, 35 degrees down from the south: the painting itself), and where it was rendered also from the
// north (looking south: the north faces), each laid on the ground from the direction it was taken, where its camera
// saw the ground and saw it well: the ground's place on a picture is the map's own formula; how well it was seen
// (seen: red from the south, green from the north) is how far the picture's rows climb over the ground behind it,
// per 40 m. Each the more, the nearer the eye looks the way its camera did (seen against it, its houses lean, its
// slopes face away); where both are (looking down), shared out by those weights. The picture from above brought to
// the painting's colours, place by place (fix), so they meet without a change of colour.

uniform sampler2D fix : filter_linear, repeat_disable;    // what brings it to the painting's colours (linear light)
uniform vec4 fix_at;                        // x0, y1 (m), and the field's metres per texel
uniform vec2 fix_n;                         // its texels: columns, rows
uniform sampler2D seen : filter_linear, repeat_disable;   // m: the pictures' rows gained over the ground behind (r, g)
uniform vec4 seen_at;                       // x0, y1 (m), and the texture's metres per texel, its texels across
uniform vec2 seen_n;                        // its texels: columns, rows
uniform vec2 seen_ramp = vec2(12.0, 26.0);  // m gained per texel: a painting from not at all to wholly
uniform vec2 pitch_sc;                      // sin, cos of the map's pitch
uniform vec2 facing_ramp = vec2(0.0, 0.75); // the eye's ray against a camera's (cosine): its painting not at all, wholly
// from the south: its frame (u0, v0 + size sin(pitch), mpp), the way its camera looks (Godot's axes), up to six
// pieces of it: where each lies on the frame (px), its pixels, its fade at the sides (its own px)
uniform vec4 frame;
uniform vec3 paint_dir;
uniform sampler2D map0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map4 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D map5 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 at0; uniform vec4 at1; uniform vec4 at2; uniform vec4 at3; uniform vec4 at4; uniform vec4 at5;
uniform vec4 fade0; uniform vec4 fade1; uniform vec4 fade2; uniform vec4 fade3; uniform vec4 fade4; uniform vec4 fade5;
uniform int pieces = 0;
// from the north, the same, up to four (its frame: u0, v0 + size sin(pitch), mpp on the plane u = -x,
// v = -y sin + z cos)
uniform vec4 frame_n;
uniform vec3 paint_dir_n;
uniform sampler2D mapn0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mapn1 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mapn2 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mapn3 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 atn0; uniform vec4 atn1; uniform vec4 atn2; uniform vec4 atn3;
uniform vec4 faden0; uniform vec4 faden1; uniform vec4 faden2; uniform vec4 faden3;
uniform int pieces_n = 0;

float fade(float d, float w) {
	return w > 0.0 ? smoothstep(0.0, w, d) : 1.0;
}

// A point of the ground (Godot's axes) on the frame of the painting from the south (its pixels); from the north.
vec2 frame_px(vec3 world) {
	return vec2((world.x - frame.x) / frame.z, (frame.y - (-world.z * pitch_sc.x + world.y * pitch_sc.y)) / frame.z);
}

vec2 frame_px_n(vec3 world) {
	return vec2((-world.x - frame_n.x) / frame_n.z, (frame_n.y - (world.z * pitch_sc.x + world.y * pitch_sc.y)) / frame_n.z);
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

// The paintings at a point of the ground seen from the eye (p, q: its place on the frames from the south and from
// the north; their change across the screen's pixels, taken in fragment()): their colour, premultiplied by their
// share (rgb), and their share (a).
vec4 painting(vec3 world, vec3 eye, vec2 p, vec2 p_dx, vec2 p_dy, vec2 q, vec2 q_dx, vec2 q_dy) {
	vec2 st = vec2((world.x - seen_at.x) / seen_at.z + 0.5, (seen_at.y + world.z) / seen_at.z + 0.5) / seen_n;
	vec2 well = smoothstep(vec2(seen_ramp.x), vec2(seen_ramp.y), texture(seen, st).rg);
	vec3 ray = normalize(world - eye);
	float how = pieces > 0 ? well.x * smoothstep(facing_ramp.x, facing_ramp.y, dot(ray, paint_dir)) : 0.0;
	float how_n = pieces_n > 0 ? well.y * smoothstep(facing_ramp.x, facing_ramp.y, dot(ray, paint_dir_n)) : 0.0;
	vec4 acc = vec4(0.0);
	if (how > 0.0) {                    // (none read where it is not laid)
		acc = over(acc, map0, at0, fade0, p, p_dx, p_dy);
		if (pieces > 1) { acc = over(acc, map1, at1, fade1, p, p_dx, p_dy); }
		if (pieces > 2) { acc = over(acc, map2, at2, fade2, p, p_dx, p_dy); }
		if (pieces > 3) { acc = over(acc, map3, at3, fade3, p, p_dx, p_dy); }
		if (pieces > 4) { acc = over(acc, map4, at4, fade4, p, p_dx, p_dy); }
		if (pieces > 5) { acc = over(acc, map5, at5, fade5, p, p_dx, p_dy); }
		acc *= how;
	}
	vec4 acc_n = vec4(0.0);
	if (how_n > 0.0) {
		acc_n = over(acc_n, mapn0, atn0, faden0, q, q_dx, q_dy);
		if (pieces_n > 1) { acc_n = over(acc_n, mapn1, atn1, faden1, q, q_dx, q_dy); }
		if (pieces_n > 2) { acc_n = over(acc_n, mapn2, atn2, faden2, q, q_dx, q_dy); }
		if (pieces_n > 3) { acc_n = over(acc_n, mapn3, atn3, faden3, q, q_dx, q_dy); }
		acc_n *= how_n;
	}
	vec4 both = acc + acc_n;            // (where both are laid wholly: shared out by their weights)
	return both / max(both.a, 1.0);
}

// What brings the picture from above to the painting's colours at a point of the ground.
vec3 fixed(vec3 world) {
	return texture(fix, vec2((world.x - fix_at.x) / fix_at.z + 0.5, (fix_at.y + world.z) / fix_at.z + 0.5) / fix_n).rgb;
}
