shader_type canvas_item;
render_mode unshaded;
// A winter evening sky: torn clouds over a low sun, in a few flat tones with brushed edges
// and hatching, like the Heavy Ink style. Six texture lookups a pixel.

// Red and green are cloudy noise, blue is streaks. All three repeat without a seam.
uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec2 wind = vec2(-9.0, 0.6);

group_uniforms shape;
// Where the sun stands, in map pixels.
uniform vec2 sun = vec2(210.0, -150.0);
uniform float cloud_size = 1050.0;
// More clouds below 0.5, fewer above.
uniform float clear_above : hint_range(0.0, 1.0) = 0.47;
uniform float raggedness : hint_range(0.0, 0.4) = 0.075;
uniform float hatching : hint_range(0.0, 1.0) = 0.22;

group_uniforms colors;
uniform vec3 high_sky : source_color = vec3(0.45, 0.55, 0.60);
uniform vec3 low_sky : source_color = vec3(0.90, 0.80, 0.66);
uniform vec3 sunlight : source_color = vec3(1.0, 0.84, 0.62);
uniform vec3 cloud_dark : source_color = vec3(0.40, 0.46, 0.51);
uniform vec3 cloud_middle : source_color = vec3(0.60, 0.62, 0.62);
uniform vec3 cloud_lit : source_color = vec3(0.95, 0.86, 0.73);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float thickness(vec2 place, vec2 bend, vec2 drift) {
	float big = texture(noise, (place * vec2(1.0, 2.2) + bend * 190.0 + drift) / cloud_size).r;
	float small = texture(noise, (place * vec2(1.0, 1.9) + bend * 80.0 + drift * 1.7) / (cloud_size * 0.42)).g;
	return big * 0.68 + small * 0.32;
}

// Cuts a value into flat steps.
float flat_steps(float value, float steps) {
	return floor(clamp(value, 0.0, 0.999) * steps) / (steps - 1.0);
}

void fragment() {
	vec2 drift = -wind * TIME;
	vec3 loose = texture(noise, (at + drift * 0.5) / 1700.0).rgb;
	float streaks = texture(noise, at / vec2(420.0, 210.0)).b - 0.5;
	vec2 bend = loose.rg - 0.5;

	float height = clamp((at.y + 620.0) / 640.0, 0.0, 1.0);
	float rough = streaks * raggedness;
	float glow = 1.0 - clamp(length((at - sun) * vec2(0.62, 1.0)) / 430.0, 0.0, 1.0);

	vec3 color = mix(high_sky, low_sky, flat_steps(height * 1.05 + rough + bend.x * 0.25, 9.0));
	color = mix(color, sunlight, flat_steps(glow * glow + rough * 0.8, 6.0) * 0.85);

	float cloud = thickness(at, bend, drift) + rough;
	// Clouds thin out toward the horizon.
	float edge = clear_above + height * height * 0.22;
	float inside = cloud - edge;
	if (inside > 0.0) {
		// Billows are bright where the cloud thins toward the sun, and thick middles are dark.
		vec2 sunward = normalize(sun - at) * 34.0;
		float beyond = texture(noise, ((at + sunward) * vec2(1.0, 2.2) + bend * 190.0 + drift) / cloud_size).r;
		float lit = 0.62 + (cloud - rough - beyond) * 3.2 - inside * 1.9 + (glow - 0.3) * 0.5 + rough * 1.5;
		vec3 paint = mix(cloud_dark, mix(cloud_dark, cloud_middle, 0.4), step(0.12, lit + bend.x * 0.5));
		paint = mix(paint, cloud_middle, step(0.34, lit));
		paint = mix(paint, mix(cloud_middle, cloud_lit, 0.45), step(0.56, lit));
		paint = mix(paint, cloud_lit, step(0.78, lit));
		paint = mix(paint, sunlight, step(0.7, glow + rough) * 0.35);
		float stroke = abs(fract((at.x + at.y * 0.45) * 0.2 + loose.r * 5.0) - 0.5) * 2.0;
		float fold = 1.0 - smoothstep(0.0, 0.10, abs(lit - 0.32));
		paint *= 1.0 - step(stroke, fold * 0.55) * hatching;
		color = mix(color, paint, mix(0.92, 0.55, height));
	}
	// Grit.
	color *= 1.0 + streaks * 0.09 + (loose.b - 0.5) * 0.05;
	COLOR = vec4(color, 1.0);
}
