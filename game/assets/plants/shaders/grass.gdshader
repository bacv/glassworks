shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_disable, filter_linear_mipmap;
uniform float reach = 50.0;
uniform float gain = 1.35;

varying vec3 baked;
varying float edge;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.z;
	UV.x += INSTANCE_CUSTOM.x * 0.25;
	float far = distance(root, CAMERA_POSITION_WORLD);
	float keep = 1.0 - smoothstep(reach * (0.5 + 0.35 * phase), reach * (0.65 + 0.35 * phase), far);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX * vec3(1.0, keep, 1.0), 1.0)).xyz;
	float above = world.y - root.y;
	float tall = COLOR.g;
	float wave = sin(TIME * 1.4 + root.x * 0.45 + root.z * 0.3 + phase * 6.28) + 0.5 * sin(TIME * 2.3 + root.z * 0.8 + phase * 4.0);
	world.xz += vec2(0.055, 0.035) * wave * tall * tall * above;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec3 view = normalize(world - CAMERA_POSITION_WORLD);
	float through = pow(max(dot(view, sun_dir), 0.0), 2.0);
	vec3 direct = sun_colour * sun_below(world, above) * (0.6 + 0.5 * through) * mix(0.5, 1.0, tall);
	vec3 around = light_on_ground(root.xz) * mix(0.45, 1.0, tall);
	baked = (direct + around) * mix(vec3(0.78, 0.95, 0.5), vec3(1.1, 1.1, 0.66), INSTANCE_CUSTOM.y) * gain;
	edge = mix(0.42, 0.14, smoothstep(6.0, 40.0, far));
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	ALBEDO = t.rgb;
	EMISSION = shown(seen(t.rgb) * baked);
	ROUGHNESS = 1.0;
	NORMAL = normalize(VIEW_MATRIX[1].xyz);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = edge;
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI;
	}
}
