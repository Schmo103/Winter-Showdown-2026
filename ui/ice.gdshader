shader_type canvas_item;
// Ice that grows: every spot of the picture appears when it is due, and is white with frost while
// it is new.

// When each spot freezes, from black (first) to white (last).
uniform sampler2D growth : filter_linear;
// How far it has grown, from 0 to a bit over 1.
uniform float grown = 0.0;
// How long new ice stays white.
uniform float fresh = 0.16;
uniform float glint_every = 5.0;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float age = grown - texture(growth, UV).r;
	float cold = 1.0 - smoothstep(0.0, fresh, age);
	picture.rgb = mix(picture.rgb, vec3(0.93, 0.98, 1.0), cold * 0.85);
	// Now and then light runs through it.
	float at = fract(TIME / glint_every) * 3.0 - 0.8;
	float bright = smoothstep(0.35, 0.8, picture.g);
	picture.rgb += smoothstep(0.07, 0.0, abs(UV.x - UV.y * 0.4 - at)) * bright * 0.22;
	picture.a *= smoothstep(-0.004, 0.012, age);
	COLOR = picture;
}
