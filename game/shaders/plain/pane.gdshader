shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
global uniform vec3 sun_color;
global uniform vec3 sun_direction;

varying vec3 lit;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	n *= sign(dot(n, CAMERA_POSITION_WORLD - world));
	float back = max(dot(-n, -sun_direction), 0.0) * sun_at(world - n * 0.6);
	float front = max(dot(n, -sun_direction), 0.0) * sun_at(world + n * 0.6);
	lit = COLOR.rgb * 2.0 * (ambient_at(world + n * 0.8) * 0.8 + ambient_at(world - n * 1.2) * 0.9 + sun_color * (front * 0.6 + back * 0.25));
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	ALBEDO = shown(seen(t.rgb) * lit);
	ALPHA = t.a;
}
