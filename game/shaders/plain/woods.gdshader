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
	float shade = canopy(world);
	float low = 1.0 - smoothstep(13.0, 24.0, world.y);
	vec3 air = mix(vec3(0.19, 0.24, 0.27), mix(vec3(0.050, 0.082, 0.062), vec3(0.30, 0.40, 0.30), smoothstep(9.0, 26.0, world.y)), shade);
	float sun = mix(1.0, 0.3, shade * low);
	lit = air * (0.75 + 0.45 * n.y) + sun_color * sun * max(dot(n, -sun_direction), 0.0) * (1.0 - 0.6 * shade);
#ifdef LAMP
	lit += torch(world, n);
#endif
	lit *= COLOR.rgb * 1.7;
	away = smoothstep(14.0, 95.0, distance(world, CAMERA_POSITION_WORLD)) * 0.55;
}

void fragment() {
	ALBEDO = shown(mix(seen(texture(albedo_map, UV).rgb) * lit, vec3(0.34, 0.42, 0.40), away));
}
