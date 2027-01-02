shader_type spatial;
render_mode unshaded, cull_disabled;

#include "../light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float grain = 1.0;
uniform float damp = 0.5;
uniform int kind = 0;

varying vec2 at;
varying vec3 light;
#ifdef LAMP
varying vec3 place;
varying vec3 side;
#endif

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
#ifdef LAMP
	place = world;
	side = n;
#endif
	n = abs(n);
	at = UV;
	if (kind == 2 || kind == 0) {
		at = n.y > max(n.x, n.z) ? world.xz : (n.x > n.z ? world.zy : world.xy);
	}
	at *= grain;
	light = (CUSTOM0.rgb * deep_power + CUSTOM1.rgb) * tint * (0.95 - 0.25 * damp);
}

void fragment() {
	vec3 all = light;
#ifdef LAMP
	all += torch(place, side) * tint;
#endif
	ALBEDO = shown(seen(texture(albedo_map, at).rgb) * all);
}
