shader_type spatial;
render_mode unshaded, cull_disabled;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D sun_map : source_color, repeat_disable, filter_linear;
uniform sampler2D indirect_map : repeat_disable, filter_linear;
uniform float indoors = 0.0;
global uniform vec3 sun_color;

varying vec3 tone;
varying float shade;
varying float glow;
#ifdef LAMP
varying vec3 place;
varying vec3 side;
#endif

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef LAMP
	place = world;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#endif
	shade = indoors < 0.5 ? canopy(world) : 0.0;
	tone = COLOR.rgb * 2.0 * mix(0.62, 0.80, indoors);
	glow = all(greaterThan(world, focus_low)) && all(lessThan(world, focus_high)) ? 0.15 : 0.0;
}

void fragment() {
	vec3 albedo = seen(texture(albedo_map, UV).rgb) * tone;
	float sun = seen(texture(sun_map, UV2).rrr).r * (1.0 - 0.75 * shade);
	vec3 light = lifted(texture(indirect_map, UV2).rgb);
	light = mix(light, vec3(0.10, 0.15, 0.11), shade);
#ifdef LAMP
	light += torch(place, side);
#endif
	ALBEDO = shown(albedo * (light + sun_color * sun) + vec3(1.0, 0.72, 0.36) * glow * (albedo + 0.05));
}
