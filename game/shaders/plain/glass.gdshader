shader_type spatial;
render_mode unshaded, cull_back, blend_mix;

#include "../light.gdshaderinc"

varying vec3 lit;
varying float edge;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	edge = 1.0 - max(dot(n, view), 0.0);
	vec3 tint = COLOR.rgb * 2.0;
	tint /= max(max(tint.r, tint.g), max(tint.b, 0.05));
	float near = all(greaterThan(world, focus_low)) && all(lessThan(world, focus_high)) ? 0.12 : 0.0;
	lit = tint * (ambient_at(world + n * 0.3) * 0.9 + 0.02) + vec3(1.0, 0.72, 0.36) * near;
}

void fragment() {
	ALBEDO = shown(lit * (0.7 + 1.2 * edge));
	ALPHA = 0.45 + 0.45 * edge;
}
