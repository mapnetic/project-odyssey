// The photographed sky through the day (Adrian, 12 Dec 2026: "start with the day cycle"): photo_sky.gdshaderinc
// (cockpit.gd's PHOTO_DAY: Poly Haven's, CC0, made ready by tools/photo_sky.py). The pictures hold the colours as
// shown (sRGB), as our other colours: SHOWN.
shader_type sky;

#include "res://shaders/shown.gdshaderinc"

#include "res://shaders/photo_sky.gdshaderinc"

void sky() {
	COLOR = SHOWN(photo_moon(photo_sun(photo_sky(EYEDIR), EYEDIR), EYEDIR));
}
