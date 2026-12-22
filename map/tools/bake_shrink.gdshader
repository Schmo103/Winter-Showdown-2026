shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Halves a drawing made at twice its size, and fades it into the air.

uniform vec3 top_air : source_color = vec3(0.7);
uniform vec3 bottom_air : source_color = vec3(0.7);
// How much of the air's color covers the top and the bottom of the picture.
uniform float air_at_top : hint_range(0.0, 1.0) = 0.0;
uniform float air_at_bottom : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	ivec2 corner = ivec2(floor(UV / TEXTURE_PIXEL_SIZE * 0.5)) * 2;
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		sum += texelFetch(TEXTURE, corner + ivec2(i % 2, i / 2), 0);
	}
	// A see-through viewport holds colors that are already multiplied by their opacity.
	vec3 color = sum.rgb / max(sum.a, 0.001);
	vec3 air = mix(top_air, bottom_air, UV.y);
	color = mix(color, air, mix(air_at_top, air_at_bottom, UV.y));
	COLOR = vec4(color, sum.a * 0.25);
}
