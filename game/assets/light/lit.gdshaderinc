#include "res://assets/plants/shaders/light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float vertex_colour = 0.0;
uniform float ground_on = 0.0;
uniform sampler2D air_map : repeat_disable, filter_linear;
uniform vec3 air_origin = vec3(0.0);
uniform vec3 air_size = vec3(0.0);
uniform vec3 air_tiles = vec3(1.0);
uniform vec2 air_inset = vec2(0.0);
uniform float air_range = 4.0;
instance uniform vec3 hue = vec3(1.0);

varying vec3 around;
varying float sunlit;

vec4 air_layer(vec2 uv, float layer) {
	vec2 tile = (vec2(mod(layer, air_tiles.x), floor(layer / air_tiles.x)) + uv) / air_tiles.xy;
	return textureLod(air_map, tile, 0.0);
}

vec4 light_at(vec3 p) {
	vec4 open = vec4(sky_colour, 1.0);
	if (ground_on > 0.5) {
		open = vec4(light_on_ground(p.xz), sun_in_volume(p));
	}
	if (air_size.x <= 0.0) {
		return open;
	}
	vec3 q = (p - air_origin) / air_size;
	float inside = 1.0;
	if (ground_on > 0.5) {
		vec2 edge = min(q.xz, 1.0 - q.xz) * air_size.xz;
		inside = clamp(min(edge.x, edge.y) * 0.5, 0.0, 1.0);
		if (inside <= 0.0) {
			return open;
		}
	}
	float level = clamp(q.y * air_tiles.z - 0.5, 0.0, air_tiles.z - 1.0);
	float low = floor(level);
	vec2 uv = clamp(q.xz, air_inset, 1.0 - air_inset);
	vec4 air = mix(air_layer(uv, low), air_layer(uv, min(low + 1.0, air_tiles.z - 1.0)), level - low);
	air.rgb = air.rgb * air.rgb * air_range + fill;
	return mix(open, air, inside);
}

void vertex() {
	vec4 here = light_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	around = here.rgb * (0.75 + 0.25 * n.y);
	sunlit = here.a;
}

void fragment() {
	vec3 colour = seen(texture(albedo_map, UV).rgb) * tint * hue * mix(vec3(1.0), COLOR.rgb, vertex_colour);
	ALBEDO = shown(colour);
	EMISSION = shown(colour * around);
	ROUGHNESS = 1.0;
#ifdef SEE_THROUGH
	ALPHA = mix(0.3, 0.8, pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0));
#endif
#ifdef CUT_OUT
	ALPHA = texture(albedo_map, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
#endif
}

void light() {
	float share = LIGHT_IS_DIRECTIONAL ? sunlit : 1.0;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) * share / PI;
}
