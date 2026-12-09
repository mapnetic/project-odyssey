shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
// The ground nearest the eye at 2 m, the relief Blender draws (fine.gdshaderinc: its rock, its crests, its
// couloirs), so the painting, which Blender rendered from that relief, lies on the ground it was rendered from. A
// grid of fine_mesh.z points each way moved with the eye (cockpit.gd) in steps of the 40 m surface's squares; at
// its edge the 20 m ground round it (land_near.gdshader), which leaves its square out but for that ring. Its
// colours as land_near's (land_pictures.gdshaderinc).
//
// Its mesh: a vertex at each point (x, z: its column and row from the grid's first; y 0), each square cut from
// north-west to south-east.

#define FINE_MESH
#include "res://shaders/land_pictures.gdshaderinc"

void vertex() {
	ivec2 p = fine_mesh.xy + ivec2(round(VERTEX.xz));
	vec2 at = fine_place(p);
	world = vec3(at.x, fine_ground(p), -at.y);
	VERTEX = world;
}
