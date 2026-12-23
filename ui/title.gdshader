shader_type canvas_item;
// Now and then light runs over the steel of the title.

uniform float glint_every = 6.5;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float at = fract(TIME / glint_every) * 2.6 - 0.4;
	float glint = smoothstep(0.045, 0.0, abs(UV.x + UV.y * 0.35 - at));
	float bright = smoothstep(0.1, 0.6, max(picture.r, picture.b));
	picture.rgb += glint * bright * 0.4 * picture.a;
	COLOR = picture;
}
