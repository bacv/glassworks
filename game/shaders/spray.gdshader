shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, blend_mix, cull_disabled;

#include "light.gdshaderinc"

varying vec3 world;
varying vec3 world_normal;
varying float sun;

float grain(vec3 p) {
	return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float out_there = length(UV);
	float solid = COLOR.a;
	float cover = solid * (1.0 - smoothstep(mix(0.05, 0.72, solid * solid), 1.0, out_there));
	float dots = grain(world * 140.0) * 0.6 + grain(world * 330.0) * 0.4;
	cover *= mix(0.35 + 1.3 * dots, 1.0, solid * solid);
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	ALBEDO = shown(COLOR.rgb);
	EMISSION = shown(COLOR.rgb * ambient_towards(world, n));
	ALPHA = clamp(cover, 0.0, 1.0);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
