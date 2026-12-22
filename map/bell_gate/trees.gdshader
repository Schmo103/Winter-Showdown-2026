shader_type canvas_item;
render_mode unshaded;
// Sways a whole picture of small trees, each in its own time.

#include "res://map/bell_gate/wind.gdshaderinc"

// Painted along with the trees: red is how far each spot swings, green is when.
uniform sampler2D sway : repeat_disable, filter_linear;
// Map pixels that the top of the tallest tree moves.
uniform float reach = 3.6;
uniform float pace = 1.8;
// Width of the picture in map pixels.
uniform float width = 2100.0;

void fragment() {
	vec2 tree = texture(sway, UV).rg;
	float shift = lean((UV.x - 0.5) * width, TIME, pace, tree.g * 6.28) * tree.r * reach;
	COLOR = texture(TEXTURE, UV - vec2(shift / width, 0.0));
}
