shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

#include "../light.gdshaderinc"

uniform float lake = 0.0;

varying vec3 world;
varying vec3 lit;
varying float deep;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	deep = UV.x;
	lit = deep_at(world + vec3(0.0, 0.8, 0.0)) * mix(vec3(0.10, 0.09, 0.08), vec3(0.06, 0.13, 0.14), lake);
}

void fragment() {
	float flat_view = 1.0 - max(normalize(CAMERA_POSITION_WORLD - world).y, 0.0);
	float wave = sin(world.x * 7.0 + time_of_play) * sin(world.z * 9.0 - time_of_play * 0.8);
	ALBEDO = shown(lit * (0.5 + 2.0 * flat_view * flat_view + 0.1 * wave));
	ALPHA = smoothstep(0.0, 0.022, deep) * (0.45 + 0.45 * flat_view);
}
