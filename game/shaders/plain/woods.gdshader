shader_type spatial;
render_mode unshaded, cull_back;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
global uniform vec3 sun_color;
global uniform vec3 sun_direction;

varying vec3 lit;
varying float away;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	lit = COLOR.rgb * 1.7 * (ambient_at(world) * (0.75 + 0.45 * n.y) + sun_color * sun_at(world) * max(dot(n, -sun_direction), 0.0) * (1.0 - 0.6 * canopy(world)) + torch(world, n));
	away = smoothstep(14.0, 95.0, distance(world, CAMERA_POSITION_WORLD)) * 0.55;
}

void fragment() {
	ALBEDO = shown(mix(seen(texture(albedo_map, UV).rgb) * lit, vec3(0.34, 0.42, 0.40), away));
}
