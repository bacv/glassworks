shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "res://assets/plants/shaders/light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D blend_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float relief = 1.0;
uniform float wood_line = 80.0;

varying vec3 world;
varying vec3 facing;
varying vec3 kind;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	kind = COLOR.rgb;
}

void fragment() {
	vec2 p = world.xz;
	float far = distance(world, CAMERA_POSITION_WORLD);
	vec3 fine = seen(texture(albedo_map, p * 0.42).rgb);
	vec3 wide = seen(texture(albedo_map, p.yx * 0.031 + 0.37).rgb);
	vec3 litter = seen(texture(blend_map, p * 0.3).rgb);
	float broad = seen(texture(blend_map, p.yx * 0.047).rgb).g;
	float grain = litter.g;
	vec3 sand = fine * (0.55 + 0.45 * wide / vec3(0.46, 0.39, 0.29));
	float wood = smoothstep(wood_line - 9.0, wood_line + 7.0, p.y + (broad - 0.24) * 60.0) * (1.0 - kind.b * 0.75);
	float cover = smoothstep(0.2, 0.62, kind.r + ((grain - 0.24) * 1.1 + (broad - 0.24) * 0.9) * smoothstep(0.02, 0.25, kind.r));
	vec3 turf = mix(sand * vec3(0.72, 0.68, 0.56), vec3(0.17, 0.17, 0.085) * (0.2 + 2.6 * grain), 0.74);
	vec3 colour = mix(sand, turf, cover);
	colour = mix(colour, litter * vec3(0.62, 0.52, 0.52), wood * 0.85);
	float wet = 1.0 - smoothstep(0.1, 0.42, world.y + (broad - 0.24) * 0.9);
	float height = world.y + (broad - 0.24) * 1.1;
	float strand = smoothstep(0.42, 0.5, height) * (1.0 - smoothstep(0.54, 0.66, height)) * step(p.y, -40.0);
	float shells = texture(blend_map, p * 0.9).b;
	colour = mix(colour, mix(vec3(0.07, 0.055, 0.035), vec3(0.5, 0.45, 0.38), smoothstep(0.62, 0.7, shells)), strand * smoothstep(0.17, 0.27, grain + (shells - 0.36) * 0.3) * 0.8);
	colour *= mix(1.0, 0.45, wet);

	vec3 n = normalize(facing);
	vec2 ripple = texture(normal_map, p * mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * 0.24).xy * 2.0 - 1.0;
	vec2 dents = texture(normal_map, p.yx * 0.83).xy * 2.0 - 1.0;
	float open = (1.0 - cover * 0.8) * (1.0 - wood * 0.8) * (1.0 - wet * 0.8);
	vec2 tilt = (ripple * (1.0 - kind.b) * 1.1 + dents * (0.3 + 1.3 * kind.b)) * open * relief / (1.0 + far * 0.03);
	vec3 bumped = normalize(n + vec3(tilt.x, 0.0, -tilt.y));
	float plain = max(dot(n, sun_dir), 0.0);
	float lift = max(plain / sun_dir.y, 1.0);
	float shape = clamp(dot(bumped, sun_dir) / max(plain, 0.14), 0.0, 1.9);
	vec3 light = sun_colour * sun_on_ground(p) * sun_dir.y * lift * shape + light_on_ground(p) * (0.85 + 0.15 * bumped.y);

	vec3 v = normalize(world - CAMERA_POSITION_WORLD);
	float shine = wet * pow(1.0 - max(dot(-v, n), 0.0), 4.0) * 0.55;
	ALBEDO = shown(colour);
	EMISSION = shown(mix(colour * light, sky_colour * 1.1, shine));
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
