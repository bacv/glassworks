shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float grain = 1.0;
uniform float damp = 0.5;
uniform int kind = 0;

varying vec3 world;
varying vec3 world_normal;
varying vec3 lamps;
varying vec3 rest;
varying vec3 aim;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	lamps = CUSTOM0.rgb;
	rest = CUSTOM1.rgb;
	aim = CUSTOM2.rgb;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec2 at = UV * grain;
	vec3 albedo;
	if (kind == 2 || kind == 0) {
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		albedo = seen(texture(albedo_map, world.zy * grain).rgb) * w.x + seen(texture(albedo_map, world.xz * grain).rgb) * w.y + seen(texture(albedo_map, world.xy * grain).rgb) * w.z;
	} else {
		albedo = seen(texture(albedo_map, at).rgb);
	}
	if (kind == 3) {
		albedo = mix(albedo, seen(textureLod(albedo_map, at, 7.0).rgb), 0.6);
	}
	float high = dot(albedo, vec3(0.3, 0.6, 0.1));
	albedo *= tint;
	float blot = forest_noise(world.xz * 0.55 + world.y * 0.4) * 0.6 + forest_noise(vec2(world.x - world.z, world.y * 1.3) * 1.7) * 0.4;
	float side = world.x * n.z - world.z * n.x;
	float upright = 1.0 - smoothstep(0.35, 0.75, abs(n.y));
	float base = world.z > 38.0 ? -1.6 : 0.0;
	float foot = 1.0 - smoothstep(0.0, 0.35 + blot * 0.9, world.y - base);
	float run = forest_noise(vec2(side * 4.0, world.y * 0.35)) * forest_noise(vec2(side * 1.1 + 4.0, world.y * 0.2));
	float wet = clamp(foot * upright + smoothstep(0.30, 0.55, run) * upright * 0.8, 0.0, 1.0) * damp;
	float level = world.z > 38.0 ? -1.84 : -0.022;
	if (kind == 0) {
		wet = max(wet, 1.0 - smoothstep(0.0, 0.10, world.y - level));
	}
	albedo *= mix(0.72, 1.18, blot);
	if (kind == 1) {
		float lime = smoothstep(0.56, 0.80, forest_noise(vec2(side, world.y) * 1.2 + 3.0) * 0.55 + forest_noise(vec2(side, world.y) * 5.0) * 0.45);
		albedo = mix(albedo, vec3(0.42, 0.38, 0.31) * (0.6 + high), lime * 0.45);
		albedo = mix(albedo, albedo * vec3(0.42, 0.36, 0.32), smoothstep(0.55, 0.85, blot) * 0.6);
	}
	albedo *= mix(1.0, 0.45, wet);

	vec3 across = dFdx(world);
	vec3 along = dFdy(world);
	vec3 r1 = cross(along, n);
	vec3 r2 = cross(n, across);
	float area = dot(across, r1);
	vec3 rough = sign(area) * (dFdx(high) * r1 + dFdy(high) * r2);
	float bump = 0.05 / (1.0 + 0.35 * distance(world, CAMERA_POSITION_WORLD));
	vec3 fine = normalize(abs(area) * n - rough * bump);

	vec3 light = lamps * deep_power + rest;
	float strong = length(aim);
	vec3 from = aim / max(strong, 0.001);
	float flat_face = max(dot(n, from), 0.25);
	float relief = clamp(max(dot(fine, from), 0.0) / flat_face, 0.25, 1.9);
	vec3 shine = light * mix(1.0, relief, strong * 0.8);
	vec3 half_way = normalize(from + view);
	float glint = pow(max(dot(normalize(mix(n, fine, 0.2)), half_way), 0.0), 40.0) * strong * wet * mix(1.3, 0.22, upright);
	float rim = pow(1.0 - max(dot(fine, view), 0.0), 4.0) * wet;
	ALBEDO = shown(albedo);
	EMISSION = shown(albedo * shine + light * glint + deep_at(world + reflect(-view, n) * 1.6) * rim * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(fine, 0.0)).xyz);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? 0.0 : 1.0) * ATTENUATION;
}
