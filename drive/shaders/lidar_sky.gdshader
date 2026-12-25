shader_type sky;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	COLOR = pow(mix(vec3(0.120, 0.140, 0.170), vec3(0.050, 0.061, 0.080), sqrt(h)), vec3(0.56));
}
