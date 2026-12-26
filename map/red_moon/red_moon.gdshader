shader_type canvas_item;
render_mode unshaded;
// The night itself, instead of everything behind the arena: sky, moon, clouds and land in one go.

#include "res://map/red_moon/night.gdshaderinc"

uniform sampler2D sky : filter_linear;
uniform sampler2D moon : filter_linear;
uniform sampler2D clouds : repeat_enable, filter_linear;
uniform sampler2D land : filter_linear_mipmap;
// Where the moon is in the picture, and its size as a share of it.
uniform vec2 moon_at = vec2(0.5, 0.259);
uniform vec2 moon_size = vec2(0.196, 0.348);
// The share of the height that the clouds take up.
uniform float clouds_end = 0.652;
// How far the clouds have gone, in widths of the picture.
uniform float drift = 0.0;

void fragment() {
	float depth = night_depth(SCREEN_UV, SCREEN_PIXEL_SIZE);
	if (depth < -0.035) {
		discard;
	}
	vec4 ground = texture(land, UV);
	vec3 color = textureLod(sky, UV, 0.0).rgb;
	vec4 disc = textureLod(moon, clamp((UV - moon_at) / moon_size + 0.5, 0.0, 1.0), 0.0);
	color = mix(color, disc.rgb, disc.a);
	vec4 cloud = textureLod(clouds, vec2(UV.x + drift, UV.y / clouds_end), 0.0);
	color = mix(color, cloud.rgb, cloud.a * step(UV.y, clouds_end));
	color = mix(color, ground.rgb, ground.a);
	COLOR = vec4(burn_edge(color, depth), mix(0.6, 1.0, step(0.0, depth)));
}
