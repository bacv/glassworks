shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

#include "../light.gdshaderinc"

varying vec3 world;
varying vec3 lit;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lit = mix(vec3(0.20, 0.27, 0.24), vec3(0.045, 0.065, 0.045), canopy(world));
}

void fragment() {
	float wave = sin(UV.x * 5.0 - time_of_play * 2.0 + sin(UV.y * 17.0)) * sin(UV.y * 23.0 + UV.x * 1.7);
	float flat_view = 1.0 - max(normalize(CAMERA_POSITION_WORLD - world).y, 0.0);
	ALBEDO = shown(lit * (0.55 + 1.3 * flat_view * flat_view + 0.12 * wave));
	ALPHA = 0.62 + 0.33 * flat_view;
}
