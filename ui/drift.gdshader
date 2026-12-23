shader_type canvas_item;
render_mode unshaded;
// Moves a picture that repeats sideways along with the wind. The node has to allow repeating.

// Widths of the picture per second.
uniform float speed = 0.004;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	COLOR = texture(TEXTURE, UV + vec2(TIME * speed, 0.0));
	COLOR.a *= opacity;
}
