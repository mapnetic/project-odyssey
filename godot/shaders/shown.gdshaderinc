// Our colours as the GL Compatibility renderer shows them (Adrian's laptop: all of them were chosen there), on
// Forward+ too: there a shader's colour is taken as linear light and made sRGB for the screen, so the same numbers
// came out paler and greyer (12 Dec: the sea of fog washed out); SHOWN takes them from sRGB to linear first.
#ifndef SHOWN_INC
#define SHOWN_INC
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define SHOWN(c) (c)
#else
#define SHOWN(c) shown_linear(c)
vec3 shown_linear(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
#endif
#endif
