shader_type canvas_item;
render_mode unshaded;
// A thin plume in two flat tones, bent by the wind. It rises from 0, 0.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float height = 250.0;
uniform float lean = -70.0;
uniform float drawings_per_second = 13.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform vec3 dark : source_color = vec3(0.20, 0.22, 0.25);
uniform vec3 light : source_color = vec3(0.42, 0.42, 0.42);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float time = floor(TIME * drawings_per_second) / drawings_per_second;
	float up = clamp(-at.y / height, 0.0, 1.0);
	float sway = texture(noise, vec2(0.4, up * 0.16 + time * 0.045)).r - 0.5;
	float x = at.x - lean * up * up - sway * 85.0 * up;
	float width = 7.0 + 40.0 * up;
	vec2 place = vec2(x, at.y) / 270.0 + vec2(0.0, time * 0.17);
	float puffs = texture(noise, place).r * 0.55 + texture(noise, place * 2.1 + vec2(0.3, time * 0.05)).g * 0.45;
	float thick = 1.0 - abs(x) / width + (puffs - 0.5) * 1.9 - up * 0.4;
	thick = min(thick, (-at.y / height) * 14.0);
	float lit = texture(noise, place + vec2(0.045, -0.03)).r - puffs + x / width * 0.35;
	vec3 color = mix(dark, light, step(0.02, lit));
	float edge = fwidth(thick) + 0.02;
	float shown = smoothstep(0.0, edge, thick) * 0.6 + smoothstep(0.32, 0.32 + edge, thick) * 0.4;
	COLOR = vec4(color, shown * opacity * (1.0 - up * up));
}
