shader_type canvas_item;
render_mode unshaded;
// Flames in three flat tones with an ink line. They change a dozen times a second, like
// drawings. The fire stands on 0, 0.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 size = vec2(24.0, 62.0);
uniform float drawings_per_second = 13.0;
uniform vec3 ink : source_color = vec3(0.09, 0.04, 0.045);
uniform vec3 outer : source_color = vec3(0.70, 0.24, 0.10);
uniform vec3 middle : source_color = vec3(0.93, 0.52, 0.17);
uniform vec3 inner : source_color = vec3(1.0, 0.86, 0.55);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float time = floor(TIME * drawings_per_second) / drawings_per_second;
	float x = at.x / size.x;
	float y = -at.y / size.y;
	float slow = texture(noise, vec2(0.13, time * 0.11)).r - 0.5;
	x += slow * 1.1 * max(y, 0.0);
	float big = texture(noise, vec2(x * 0.13 + 0.2, y * 0.20 + time * 0.42)).r;
	float small = texture(noise, vec2(x * 0.20, y * 0.20 + time * 0.75)).g;
	float up = clamp(y, 0.0, 1.0);
	// A round foot that narrows upward, torn into tongues by the noise.
	float body = 1.0 - abs(x) / (0.62 + 0.36 * smoothstep(-0.05, 0.22, y) - 0.62 * up);
	float heat = body * 0.95 - up * 0.62 + (big * 0.6 + small * 0.6 - 0.56) * (0.25 + 1.75 * up);
	// The tips cool to a point before the top of the shape cuts them off.
	float tip = max(y - 0.55, 0.0);
	heat -= tip * tip * 2.7;
	heat = min(heat, min((y + 0.10) * 7.0, (1.2 - y) * 2.5));
	float streak = (texture(noise, at / vec2(26.0, 90.0)).g - 0.5) * 0.12;
	vec3 color = mix(ink, outer, step(0.07, heat));
	color = mix(color, middle, step(0.26, heat + streak));
	color = mix(color, inner, step(0.52, heat + streak));
	float edge = fwidth(heat);
	COLOR = vec4(color, smoothstep(-edge, edge, heat));
}
