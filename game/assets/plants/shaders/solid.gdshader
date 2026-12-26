shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D blend_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D sun_map : repeat_disable, filter_linear;
uniform sampler2D ind_map : repeat_disable, filter_linear;
uniform float planar = 0.0;
uniform float dirt = 0.0;
uniform float gain = 1.0;
uniform vec3 tint = vec3(1.0);
uniform float glow = 0.0;

varying vec3 world;
varying vec3 facing;
varying float soiled;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	soiled = COLOR.r * dirt;
}

void fragment() {
	vec3 colour = seen(texture(albedo_map, UV).rgb) * gain * tint;
	if (dirt > 0.0) {
		vec3 soil = seen(texture(blend_map, world.xz * 0.31).rgb);
		float grey = dot(colour, vec3(0.33));
		float cover = smoothstep(0.42, 0.72, soiled + (0.22 - grey) * 1.6 + (dot(soil, vec3(0.33)) - 0.12) * 0.8);
		colour = mix(colour * (1.0 - 0.3 * soiled), soil * vec3(0.62, 0.5, 0.36), cover);
	}
	vec3 n = normalize(facing);
	vec3 light;
	if (planar > 0.5) {
		light = sun_colour * sun_on_ground(world.xz) * max(dot(n, sun_dir), 0.0) + light_on_ground(world.xz) * (0.55 + 0.45 * n.y);
	} else {
		float m = texture(sun_map, UV2).r;
		light = sun_colour * m * m + texture(ind_map, UV2).rgb + fill;
	}
	if (glow > 0.0) {
		light = vec3(1.5 + glow * 0.03);
	}
	ALBEDO = shown(colour);
	EMISSION = shown(colour * light);
	ROUGHNESS = 1.0;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
