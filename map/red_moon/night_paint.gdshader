shader_type canvas_item;
render_mode unshaded;
// For everything in the arena that has no shader of its own, only while it is night.

#include "res://map/red_moon/night.gdshaderinc"

void fragment() {
	COLOR.rgb = at_night(COLOR.rgb, SCREEN_UV, SCREEN_PIXEL_SIZE);
}
