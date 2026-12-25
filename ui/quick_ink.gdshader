shader_type canvas_item;
// The Heavy Ink of the addon for weak graphics chips: the same lines and flat shadows, but from 9 looks at the
// flat character for each pixel instead of up to 60, and without hatching. It takes the same settings.

#include "res://addons/character_designer/runtime/shaders/packing.gdshaderinc"

uniform sampler2D layers : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 light_direction = vec2(0.55, -0.8);
uniform bool light_follows_facing = true;
uniform float roundness = 11.0;
uniform float cast_length = 4.0;
uniform vec3 ink_color : source_color = vec3(0.045, 0.04, 0.055);
uniform float line_width = 1.0;
uniform vec3 shade_tint : source_color = vec3(0.56, 0.56, 0.66);

const float SAME = 0.5;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

vec3 layer_at(vec2 pixel) {
	return texelFetch(layers, clamp(ivec2(pixel), ivec2(0), textureSize(layers, 0) - 1), 0).rgb;
}

float depth_at(vec2 pixel) {
	return unpack_depth(layer_at(pixel));
}

void fragment() {
	vec2 along = dFdx(at);
	float unit = 1.0 / max(length(along), 0.0001);
	vec2 to_light = normalize(light_direction) * unit;
	if (light_follows_facing && along.x < 0.0) {
		to_light.x = -to_light.x;
	}
	vec3 here = layer_at(FRAGCOORD.xy);
	float own = unpack_depth(here);
	// A line is at least as wide as a pixel, or it would break up.
	float width = max(line_width * unit * 0.6, 0.75);
	float edges = 0.0;
	edges += step(SAME, abs(depth_at(FRAGCOORD.xy + vec2(width, 0.0)) - own));
	edges += step(SAME, abs(depth_at(FRAGCOORD.xy - vec2(width, 0.0)) - own));
	edges += step(SAME, abs(depth_at(FRAGCOORD.xy + vec2(0.0, width)) - own));
	edges += step(SAME, abs(depth_at(FRAGCOORD.xy - vec2(0.0, width)) - own));
	float line = min(edges * 0.5, 1.0);
	if (own <= 0.0) {
		COLOR *= vec4(ink_color, line);
	} else {
		vec3 color = unpack_color(here);
		// In shadow where the part ends soon on the side away from the light, but not on the lit one.
		float dark_near = step(depth_at(FRAGCOORD.xy - to_light * roundness * 0.22), own - SAME);
		float dark_far = step(depth_at(FRAGCOORD.xy - to_light * roundness * 0.5), own - SAME);
		float lit = step(depth_at(FRAGCOORD.xy + to_light * roundness * 0.3), own - SAME);
		float cast = step(own + SAME, depth_at(FRAGCOORD.xy + to_light * cast_length * 0.5));
		float shade = max(dark_far * (1.0 - lit), cast);
		float black = max(dark_near * (1.0 - lit), cast * 0.6);
		color = mix(color, color * shade_tint, shade);
		color = mix(color, ink_color, black * 0.85);
		COLOR *= vec4(mix(color, ink_color, line), 1.0);
	}
}
