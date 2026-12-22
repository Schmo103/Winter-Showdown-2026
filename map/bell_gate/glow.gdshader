shader_type canvas_item;
render_mode unshaded, blend_add;
// Firelight on whatever is behind it, in rings with brushed edges. It flickers with the fire.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float radius = 190.0;
uniform float strength : hint_range(0.0, 1.0) = 0.36;
uniform float drawings_per_second = 13.0;
uniform vec3 color : source_color = vec3(1.0, 0.50, 0.17);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float time = floor(TIME * drawings_per_second) / drawings_per_second;
	float flicker = texture(noise, vec2(0.7, time * 0.23)).r - 0.5;
	float near = 1.0 - length(at) / (radius * (1.0 + flicker * 0.12));
	float brushed = (texture(noise, at / vec2(300.0, 150.0)).b - 0.5) * 0.10;
	float smooth_light = clamp(near, 0.0, 1.0);
	float rings = floor(clamp(near + brushed, 0.0, 0.99) * 6.0) / 5.0;
	float light = mix(smooth_light, rings, 0.45);
	COLOR = vec4(color, light * light * strength * (1.0 + flicker * 0.45) * step(0.0, near));
}
