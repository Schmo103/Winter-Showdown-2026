shader_type canvas_item;
// The picture of a fighter that stays behind: in one color, and torn away, faded or blown off as it ages.

uniform vec3 tint = vec3(0.6, 0.8, 1.0);
uniform float strength = 0.75;
// How far it is gone, from 0 to 1.
uniform float gone = 0.0;
// How much of the real colors is left in it.
uniform float real = 0.0;
// 0: torn away, 1: fades, 2: blown up as smoke.
uniform int mode = 0;

float chance(vec2 place) {
	return fract(sin(dot(place, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 place) {
	vec2 cell = floor(place);
	vec2 part = fract(place);
	part = part * part * (3.0 - 2.0 * part);
	return mix(
		mix(chance(cell), chance(cell + vec2(1.0, 0.0)), part.x),
		mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), part.x),
		part.y
	);
}

void fragment() {
	vec2 place = UV;
	if (mode == 2) {
		place.y += gone * 0.05 * noise(UV * 30.0);
		place.x += (noise(UV * 24.0 + vec2(0.0, gone * 2.0)) - 0.5) * gone * 0.05;
	}
	vec4 seen = texture(TEXTURE, place);
	float light = dot(seen.rgb, vec3(0.3, 0.59, 0.11));
	vec3 color = tint * (light > 0.42 ? 1.25 : light > 0.13 ? 0.85 : light > 0.045 ? 0.5 : 0.12);
	color = mix(color, seen.rgb, real);
	float alpha = seen.a * strength;
	if (mode == 1) {
		alpha *= 1.0 - gone;
	} else {
		float grain = noise(UV * vec2(70.0, 53.0)) * 0.65 + noise(UV * vec2(170.0, 130.0)) * 0.35;
		float edge = gone * 1.15 - 0.1;
		if (grain < edge) {
			alpha = 0.0;
		} else if (grain < edge + 0.07 && seen.a > 0.4) {
			color = mix(color, tint * 1.4, 0.8);
		}
	}
	COLOR = vec4(color, alpha);
}
