shader_type canvas_item;
// The spirit wolf. Red is how light a piece is, green how much of it is over the fur behind it, and alpha how
// much of the wolf is there: where it is not all there, the wind has torn holes with bright edges into it.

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

varying vec2 place;
varying vec4 given;

void vertex() {
	place = VERTEX;
	given = COLOR;
}

void fragment() {
	vec4 seen = texture(TEXTURE, UV);
	vec3 color = seen.rgb * mix(vec3(0.72, 0.86, 1.0), vec3(1.0), given.r) * given.r;
	float alpha = seen.a * given.g;
	if (given.a < 0.995) {
		float grain = noise(place * vec2(0.10, 0.22)) * 0.6 + noise(place * vec2(0.3, 0.5)) * 0.4;
		float edge = 1.05 - given.a * 1.1;
		if (grain < edge) {
			alpha = 0.0;
		} else if (grain < edge + 0.09 && seen.a > 0.4) {
			color = mix(color, vec3(0.78, 0.94, 1.0), 0.85);
		}
	}
	COLOR = vec4(color, alpha);
}
