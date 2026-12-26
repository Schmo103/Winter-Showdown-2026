// How the night of the red moon spreads over the screen, see RedMoon. Everything that takes part includes
// this, so that its edge is one line across all of them.

// Where the moon is on the screen, from 0 to 1.
uniform vec2 night_from = vec2(0.5, 0.26);
// How far the night has come, in heights of the screen. 0 is day.
uniform float night_reach = 0.0;
// The noise of the sky: red is cloudy, blue is streaks.
uniform sampler2D night_noise : repeat_enable, filter_linear;

// From here on it covers the screen, also in the corners of a wide one.
const float NIGHT_IS_FULL = 3.0;
const vec3 EMBER = vec3(1.0, 0.50, 0.33);
const vec3 BLOOD = vec3(0.72, 0.10, 0.13);
const vec3 SCORCH = vec3(0.20, 0.03, 0.08);

// How deep in the night this spot is, in heights of the screen. Below 0 it is still day.
float night_depth(vec2 screen_uv, vec2 pixel_size) {
	if (night_reach >= NIGHT_IS_FULL) {
		return NIGHT_IS_FULL;
	}
	vec2 way = (screen_uv - night_from) * vec2(pixel_size.y / pixel_size.x, 1.0);
	float far = length(way);
	// The moon itself opens as a round disc.
	float wild = smoothstep(0.17, 0.6, night_reach);
	float strays = wild * min(far, 0.9);
	float depth = night_reach - far;
	// Most of the screen is too far from the edge for the noise to matter.
	if (abs(depth) > strays * 0.52 + 0.08) {
		return depth;
	}
	// Tongues that shoot out from the moon, with a torn edge.
	float around = atan(way.y, way.x) / 6.2832;
	float tongues = textureLod(night_noise, vec2(around * 4.0, far * 0.15 - night_reach * 0.2), 0.0).r - 0.5;
	float flames = textureLod(night_noise, vec2(around * 13.0, far * 0.35 - night_reach * 0.5), 0.0).g - 0.5;
	float streaks = textureLod(night_noise, way * vec2(1.6, 3.2), 0.0).b - 0.5;
	depth += (tongues * 0.42 + flames * 0.55 + streaks * 0.05) * strays;
	// The glowing edge is thinner while there is only the moon.
	return depth / mix(0.5, 1.0, wild);
}

// Lays the glowing edge of the night over what is there.
vec3 burn_edge(vec3 color, float depth) {
	color = mix(color, SCORCH, step(-0.035, depth) * (1.0 - step(0.0, depth)) * 0.6);
	float inside = step(0.0, depth);
	color = mix(color, BLOOD, inside * (1.0 - step(0.075, depth)) * 0.55);
	color = mix(color, BLOOD, inside * (1.0 - step(0.040, depth)));
	return mix(color, EMBER, inside * (1.0 - step(0.014, depth)));
}

// The color of something in the arena, which was painted for the day.
vec3 at_night(vec3 color, vec2 screen_uv, vec2 pixel_size) {
	if (night_reach <= 0.0) {
		return color;
	}
	float depth = night_depth(screen_uv, pixel_size);
	if (depth > 0.0) {
		float light = dot(color, vec3(0.30, 0.55, 0.15));
		vec3 paint = mix(vec3(0.030, 0.030, 0.075), vec3(0.145, 0.175, 0.33), smoothstep(0.02, 0.42, light));
		paint = mix(paint, vec3(0.62, 0.47, 0.58), smoothstep(0.38, 0.95, light));
		// Strong colors stay a little.
		color = mix(paint, color * vec3(0.62, 0.50, 0.62), 0.35);
	}
	return burn_edge(color, depth);
}
