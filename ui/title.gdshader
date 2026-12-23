shader_type canvas_item;
// The title breathes: what is hot flickers slowly, and now and then light runs over the cold steel.

uniform float beat = 1.1;
uniform float glint_every = 6.5;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float heat = smoothstep(0.12, 0.45, picture.r - picture.b);
	float wave = sin(UV.x * 17.0 + TIME * beat) * sin(UV.x * 7.0 - TIME * beat * 1.7 + UV.y * 9.0);
	picture.rgb *= 1.0 + heat * (0.08 + 0.13 * wave);
	float at = fract(TIME / glint_every) * 2.6 - 0.4;
	float glint = smoothstep(0.045, 0.0, abs(UV.x + UV.y * 0.35 - at));
	float cold = smoothstep(0.0, 0.12, picture.b - picture.r) * step(UV.y, 0.52);
	picture.rgb += glint * cold * 0.45 * picture.a;
	COLOR = picture;
}
