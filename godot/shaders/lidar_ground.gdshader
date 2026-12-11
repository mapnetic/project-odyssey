shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The ground as the LiDAR sees it, in two styles.
// Vivid (calm 0): points on a dark ground, coloured by their height (low blue, then teal, green, yellow, the summits
// pale), brighter where the ground faces the eye; no sun, no shadows. The points lie on a grid on the ground whose
// step doubles with the distance (each step's points are among the finer step's: they fade in as the eye nears),
// about dots_px pixels apart however far: no shimmer; near, larger. Where crowns cover the ground (canopy) the
// points are the forest's green (paler near, where the trees themselves are drawn as points). Faint lines every
// 50 m of height. A pulse (the sensor's sweep) runs out from the eye now and then.
// Calm (calm 1): easier on the eyes for long: the ground a solid surface in muted slate greys, paler up high, the
// forests their crowns' relief over it (crowns(): no green on the ground), shaded by its slopes as a relief map is (from the north-west and from above, no cast
// shadows), going into a grey haze far off; the points only a faint grain on it, the lines of height faint; no pulse.
// In both, near the ground (rings: 1), the rings a scanning sensor draws round itself, a ring every 1.5 degrees
// under the eye: on a slope they bend with it.
// The roads (tools/export_lidar.py's pieces of them, listed per 40 m square: each fragment measures its distance to
// the pieces of its square, so their edges are sharp however near): in vivid as a LiDAR's intensity shows them,
// the asphalt's points dark (it returns little) between bright edge lines and dashes (the paint returns much), the
// gravel's and the earth's paler, a path a thin pale line, the railway's ballast with its two rails bright; far off,
// where a road is a pixel or two wide, a pale line. In calm as a map draws them: paved roads pale with a darker
// edge, the main ones a little warm, tracks greyer, paths dashed, the railway dark. A road narrower than a pixel is
// drawn a pixel wide and fainter by as much, so it does not flicker.

#include "res://shaders/lidar_ground.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (fine_sunk(vec2(world.x, -world.z))) {   // (under the fine mesh, lidar_fine.gdshader: out of sight)
		world.y -= FINE_SINK;
		VERTEX.y -= FINE_SINK;
	}
	vec2 g = vec2((world.x - surface.x) / surface.z, (surface.y + world.z) / surface.z);   // (the corner it is)
	ivec2 c = clamp(ivec2(round(g)), ivec2(1), surface_n - ivec2(2));
	float he = texelFetch(heights, c + ivec2(1, 0), 0).r;
	float hw = texelFetch(heights, c - ivec2(1, 0), 0).r;
	float hs = texelFetch(heights, c + ivec2(0, 1), 0).r;    // (rows run south)
	float hn = texelFetch(heights, c - ivec2(0, 1), 0).r;
	world_n = normalize(vec3(-(he - hw), 2.0 * surface.z, hn - hs));
}
