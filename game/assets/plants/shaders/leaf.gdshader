shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_disable, filter_linear_mipmap;
uniform float sway = 1.0;
uniform float cut = 0.4;

varying vec3 baked;
varying float edge;
varying vec3 facing;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float above = world.y - root.y;
	world = swayed(world, above, sway);
	world += vec3(sin(TIME * 2.9 + world.y * 2.1 + COLOR.r * 6.0), sin(TIME * 3.3 + world.x * 1.9), cos(TIME * 2.6 + world.z * 2.2)) * 0.012 * sway * COLOR.b;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	facing = n;
	vec3 view = world - CAMERA_POSITION_WORLD;
	float far = length(view);
	float through = pow(max(dot(view / far, sun_dir), 0.0), 3.0);
	float towards = clamp(dot(n, sun_dir) * 0.5 + 0.5, 0.0, 1.0);
	float open = COLOR.g;
	vec3 direct = sun_colour * sun_at(world, above) * (towards * 0.75 + through * 0.9 * vec3(0.85, 1.0, 0.35)) * mix(0.4, 1.0, open);
	vec3 around = sky_at(world.xz, above) * mix(0.3, 1.0, open);
	baked = (direct + around) * mix(vec3(0.8, 0.9, 0.7), vec3(1.1, 1.03, 0.85), COLOR.r);
	edge = mix(cut, cut * 0.45, smoothstep(12.0, 60.0, far));
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	ALBEDO = t.rgb;
	EMISSION = shown(seen(t.rgb) * baked);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(facing, 0.0)).xyz);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = edge;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
