shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, world_vertex_coords;
// The LiDAR's ground nearest the eye at 2 m (fine.gdshaderinc: the relief Blender draws), in its two styles
// (lidar_ground.gdshaderinc). Its meshes, moved with the eye, as land_fine's (cockpit.gd): the core at 2 m, the
// outer at 4 m; at the outer's edge the whole surface (40 m), whose corners under it sink but for that ring. Its
// normal (calm's light) from the fine heights round each point, its mesh's step away (where the core turns into
// the outer, turning into the outer's; where the outer turns into the whole surface, into that surface's, between
// that surface's corners).

#include "res://shaders/lidar_ground.gdshaderinc"

vec3 fine_normal(ivec2 p, int s) {     // from the fine heights s points round (Godot's axes)
	float he = fine_point(p + ivec2(s, 0));
	float hw = fine_point(p - ivec2(s, 0));
	float hs = fine_point(p + ivec2(0, s));    // (rows run south)
	float hn = fine_point(p - ivec2(0, s));
	return normalize(vec3(-(he - hw), 2.0 * float(s) * ground_grid.z / float(FINE_PER), hn - hs));
}

void vertex() {
	bool core = VERTEX.y < 0.5;             // (the core's mesh: y 0, its points 2 m apart; the outer's: y 1, 4 m)
	ivec2 local = ivec2(round(VERTEX.xz));
	ivec2 p = core ? fine_core.xy + local : fine_mesh.xy + 2 * local;
	vec2 at = fine_place(p);
	float h = core ? fine_core_ground(p) : fine_ground(p) - (fine_core_sunk(p) ? FINE_SINK : 0.0);
	world = vec3(at.x, h, -at.y);
	VERTEX = world;
	if (core) {
		world_n = fine_normal(p, 1);
		float w = smoothstep(FINE_CORE_MORPH.x, FINE_CORE_MORPH.y, fine_in(p, fine_core.xyz));
		if (w < 1.0) {
			world_n = normalize(mix(fine_normal(p, 2), world_n, w));
		}
	} else {
		world_n = fine_normal(p, 2);
		float w = fine_weight(p);
		if (w < 1.0) {
			world_n = normalize(mix(surface_normal(at), world_n, w));
		}
	}
}
