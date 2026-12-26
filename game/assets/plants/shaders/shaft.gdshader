shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

#include "light.gdshaderinc"

uniform float strength = 0.065;

varying float glow;

void vertex() {
	vec3 axis = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 view = axis - CAMERA_POSITION_WORLD;
	float far = length(view);
	view /= far;
	vec3 across = normalize(cross(sun_dir, view));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(axis + across * UV.x * COLOR.r, 1.0);
	float toward = max(dot(view, sun_dir), 0.0);
	float drift = 0.75 + 0.25 * sin(TIME * 0.5 + COLOR.g * 40.0);
	glow = strength * (0.1 + 0.9 * toward * toward) * smoothstep(1.5, 7.0, far) * (1.0 - smoothstep(40.0, 65.0, far)) * drift;
}

void fragment() {
	float across = 1.0 - UV.x * UV.x;
	float ends = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.4, 1.0, UV.y));
	float lit = glow * across * across * ends;
	if (OUTPUT_IS_SRGB) {
		lit *= 6.0;
	}
	ALBEDO = sun_colour * lit;
}
