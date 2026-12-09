shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, world_vertex_coords;
// The LiDAR's ground nearest the eye at 2 m (fine.gdshaderinc: the relief Blender draws), in its two styles
// (lidar_ground.gdshaderinc). Its mesh, moved with the eye, as land_fine's (cockpit.gd); at its edge the whole
// surface (40 m), which leaves its square out but for that ring. Its normal (calm's light) from its neighbours,
// where it turns into the whole surface turning into that surface's (between that surface's corners).

#define FINE_MESH
#include "res://shaders/lidar_ground.gdshaderinc"

void vertex() {
	ivec2 p = fine_mesh.xy + ivec2(round(VERTEX.xz));
	vec2 at = fine_place(p);
	world = vec3(at.x, fine_ground(p), -at.y);
	VERTEX = world;
	float c = ground_grid.z / float(FINE_PER);
	float he = fine_ground(p + ivec2(1, 0));
	float hw = fine_ground(p - ivec2(1, 0));
	float hs = fine_ground(p + ivec2(0, 1));     // (rows run south)
	float hn = fine_ground(p - ivec2(0, 1));
	world_n = normalize(vec3(-(he - hw), 2.0 * c, hn - hs));
	float w = fine_weight(p);
	if (w < 1.0) {
		world_n = normalize(mix(surface_normal(at), world_n, w));
	}
}
