shader_type canvas_item;
// Ice that grows: every spot of the picture appears when it is due, and is white with frost while
// it is new.

// When each spot freezes, from black (first) to white (last).
uniform sampler2D growth : filter_linear;
// How far it has grown, from 0 to a bit over 1.
uniform float grown = 0.0;
// How long new ice stays white.
uniform float fresh = 0.16;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float age = grown - texture(growth, UV).r;
	float cold = 1.0 - smoothstep(0.0, fresh, age);
	picture.rgb = mix(picture.rgb, vec3(0.72, 0.80, 0.86), cold * 0.5);
	picture.a *= smoothstep(-0.004, 0.012, age);
	COLOR = picture;
}
