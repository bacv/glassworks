shader_type spatial;
render_mode unshaded, cull_disabled;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_disable, filter_linear_mipmap;
global uniform vec3 sun_color;

varying vec3 lit;
varying float away;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lit = COLOR.rgb * 2.0 * (ambient_at(world) * 1.9 + sun_color * mix(0.10, 0.34, sun_at(world)) + torch(world, vec3(0.0)));
	away = smoothstep(14.0, 95.0, distance(world, CAMERA_POSITION_WORLD)) * 0.55;
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	if (t.a < 0.38) {
		discard;
	}
	ALBEDO = shown(mix(seen(t.rgb) * lit, vec3(0.34, 0.42, 0.40), away));
}
