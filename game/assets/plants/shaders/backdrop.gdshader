shader_type spatial;
render_mode unshaded, cull_disabled;

#include "light.gdshaderinc"

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform float gain = 1.0;

varying vec3 light;

void vertex() {
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	light = (sky_colour * 1.2 + sun_colour * 0.5 * clamp(dot(n, sun_dir) + 0.3, 0.0, 1.0)) * gain;
}

void fragment() {
	vec4 t = texture(albedo_map, UV);
	ALBEDO = shown(seen(t.rgb) * light);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.3;
}
