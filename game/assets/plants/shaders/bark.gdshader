shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform float sway = 1.0;

varying vec3 baked;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = world.y - root.y;
	world = swayed(world, above, sway);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 direct = sun_colour * sun_at(world, above) * max(dot(n, sun_dir), 0.0);
	vec3 around = (sky_at(world.xz + n.xz * 1.2, above) * mix(0.55, 1.0, COLOR.g) * (0.75 + 0.25 * n.y) + light_on_ground(world.xz + n.xz * 1.2) * 0.5 * max(0.6 - n.y, 0.0)) * 1.5;
	baked = direct + around;
}

void fragment() {
	vec3 colour = texture(albedo_map, UV).rgb;
	ALBEDO = colour;
	EMISSION = shown(seen(colour) * baked);
	ROUGHNESS = 1.0;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
