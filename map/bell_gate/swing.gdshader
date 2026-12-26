shader_type canvas_item;
// Swings a hanging sprite, such as a bell, around the point it hangs from.

#include "res://map/bell_gate/wind.gdshaderinc"
#include "res://map/red_moon/night.gdshaderinc"

// Where it hangs, in map pixels from the sprite's own position.
uniform vec2 hangs_from = vec2(0.0, -220.0);
uniform float degrees = 3.0;
// Swings per second, times 6.28.
uniform float pace = 2.1;
// Later swings for what is dragged along, like a clapper.
uniform float delay = 0.0;
// Size of the sprite: its scale.
uniform float sprite_scale = 0.5;

void vertex() {
	float x = (MODEL_MATRIX * vec4(hangs_from / sprite_scale, 0.0, 1.0)).x;
	// Hanging down, it turns clockwise to go left.
	float angle = -radians(degrees) * lean(x, TIME - delay, pace, 0.0);
	vec2 pivot = hangs_from / sprite_scale;
	vec2 arm = VERTEX - pivot;
	VERTEX = pivot + vec2(arm.x * cos(angle) - arm.y * sin(angle), arm.x * sin(angle) + arm.y * cos(angle));
}

void fragment() {
	COLOR.rgb = at_night(COLOR.rgb, SCREEN_UV, SCREEN_PIXEL_SIZE);
}
