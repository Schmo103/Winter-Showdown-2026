shader_type canvas_item;
render_mode unshaded;
// Moves cloth or branches in the wind by bending the picture sideways.

#include "res://map/bell_gate/wind.gdshaderinc"
#include "res://map/red_moon/night.gdshaderinc"

// How far up the picture it is held still, and where it moves freely, from 0 (top) to 1.
uniform float held_at = 0.1;
uniform float free_at = 0.92;
// Map pixels the free end moves.
uniform float reach = 7.0;
uniform float pace = 2.6;
// Ripples that run down the cloth: map pixels, how many, and how fast.
uniform float ripple = 2.0;
uniform float ripples = 2.2;
uniform float ripple_pace = 5.0;
// How much the ripples catch the light.
uniform float sheen = 0.16;
// Width of the picture in map pixels.
uniform float width = 76.0;

varying float x;

void vertex() {
	x = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).x;
}

void fragment() {
	float loose = clamp((UV.y - held_at) / (free_at - held_at), 0.0, 1.2);
	float strength = gust(x, TIME);
	float turn = (loose * ripples + UV.x * 0.35) * 6.28 - TIME * ripple_pace;
	float shift = lean(x, TIME - loose * 0.25, pace, 0.0) * reach * loose * loose;
	shift += sin(turn) * ripple * loose * (0.35 + strength);
	vec4 paint = texture(TEXTURE, UV - vec2(shift / width, 0.0));
	paint.rgb *= 1.0 + cos(turn) * sheen * min(loose * 2.0, 1.0) * (0.35 + strength);
	paint.rgb = at_night(paint.rgb, SCREEN_UV, SCREEN_PIXEL_SIZE);
	COLOR = paint;
}
