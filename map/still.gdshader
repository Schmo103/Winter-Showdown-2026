shader_type canvas_item;
render_mode unshaded, blend_disabled;
// A picture without holes. Not mixing it with what is behind it saves time.

void fragment() {
	COLOR = texture(TEXTURE, UV);
}
