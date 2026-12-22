shader_type canvas_item;
render_mode unshaded;
// One tall pine that sways from its foot, at the sprite's own position.

#include "res://map/bell_gate/wind.gdshaderinc"

// How far the top moves, as a share of the height.
uniform float amount = 0.03;
uniform float pace = 1.5;
uniform vec3 air : source_color = vec3(0.17, 0.22, 0.25);
uniform float haze : hint_range(0.0, 1.0) = 0.2;

// Which of the pines this is: where along the hills it stands, for the gusts, and how far out
// of step with the others it sways. Set for each tree. Don't work these out from where the
// tree is in the world: the backdrop trails the camera, so that changes with every step and
// jump, and the trees shake.
instance uniform float along = 0.0;
instance uniform float phase = 0.0;

void vertex() {
	VERTEX.x += -VERTEX.y * amount * lean(along, TIME, pace, phase);
}

void fragment() {
	vec4 paint = texture(TEXTURE, UV);
	COLOR = vec4(mix(paint.rgb, air, haze), paint.a);
}
