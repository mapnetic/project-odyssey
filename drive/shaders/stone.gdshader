shader_type spatial;
// the stones a foot that slips sends down (spider.gd): each of its own grey, lit by the sun of the picture
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
varying vec3 wn;
varying float grey;

void vertex() {
	wn = mat3(MODEL_MATRIX) * NORMAL;
	grey = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5);
}

void fragment() {
	float sun = max(dot(normalize(wn), normalize(to_sun)), 0.0);
	ALBEDO = mix(vec3(0.38, 0.36, 0.32), vec3(0.62, 0.59, 0.53), grey) * (0.35 + 0.85 * sun);
}
