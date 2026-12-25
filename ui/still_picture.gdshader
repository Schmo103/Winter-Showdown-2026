shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Shows a picture that was drawn on nothing. Its colors are weakened by their opacity already.

varying float shown;

void vertex() {
	shown = COLOR.a;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * shown;
}
