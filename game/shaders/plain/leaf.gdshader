shader_type spatial;
render_mode unshaded, cull_disabled;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 mown = vec4(0.0);
global uniform vec3 sun_color;

varying vec3 lit;
varying float kept;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bool gone = world.y < 1.6 && abs(world.x - mown.x) < mown.z && abs(world.z - mown.y) < mown.w;
	gone = gone || (world.y < 1.3 && trail_away(world) < 0.55);
	lit = ambient_at(world) * 1.1 + sun_color * sun_at(world) * 0.45;
#ifdef LAMP
	lit += torch(world, vec3(0.0));
#endif
	lit *= COLOR.rgb * 2.0;
	kept = gone ? 0.0 : 1.0;
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	if (kept < 0.5 || t.a < 0.4) {
		discard;
	}
	ALBEDO = shown(seen(t.rgb) * lit);
}
