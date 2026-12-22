shader_type canvas_item;
render_mode unshaded;
// One tall pine that sways from its foot, at the sprite's own position.

#include "res://map/bell_gate/wind.gdshaderinc"

// How far the top moves, as a share of the height.
uniform float amount = 0.03;
uniform float pace = 1.5;
uniform vec3 air : source_color = vec3(0.17, 0.22, 0.25);
uniform float haze : hint_range(0.0, 1.0) = 0.2;

void vertex() {
	vec2 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	VERTEX.x += -VERTEX.y * amount * lean(foot.x, TIME, pace, foot.y * 0.7 + foot.x * 0.05);
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	COLOR = vec4(mix(paint.rgb, air, haze), paint.a);
}
