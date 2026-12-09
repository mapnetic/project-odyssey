shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// The ground nearest the eye at 2 m, the relief Blender draws (fine.gdshaderinc: its rock, its crests, its
// couloirs), so the painting, which Blender rendered from that relief, lies on the ground it was rendered from. Two
// grids moved with the eye (cockpit.gd) in steps of the 40 m surface's squares: the core at every point (2 m), and
// round it the outer at every 2nd (4 m), at whose edge the 20 m ground round it (land_near.gdshader), whose corners
// under it sink but for that ring. Its colours as land_near's (land_pictures.gdshaderinc).
//
// Its meshes: a vertex at each of their points (x, z: its column and row from the grid's first; y: 0 the core's,
// 1 the outer's), each square cut from north-west to south-east.

#include "res://shaders/land_pictures.gdshaderinc"

void vertex() {
	bool core = VERTEX.y < 0.5;             // (the core's mesh: y 0, its points 2 m apart; the outer's: y 1, 4 m)
	ivec2 local = ivec2(round(VERTEX.xz));
	ivec2 p = core ? fine_core.xy + local : fine_mesh.xy + 2 * local;
	vec2 at = fine_place(p);
	float h = core ? fine_core_ground(p) : fine_ground(p) - (fine_core_sunk(p) ? FINE_SINK : 0.0);
	world = vec3(at.x, h, -at.y);
	VERTEX = world;
}
