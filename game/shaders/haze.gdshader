shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

#include "light.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D blue_noise : repeat_enable, filter_nearest;
uniform float density = 0.011;
uniform int steps = 14;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 hit = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 ray = hit - eye;
	float far = length(ray);
	ray /= far;
	float len = min(far, 26.0);
	float dt = len / float(steps);
	float t = dt * texelFetch(blue_noise, ivec2(FRAGCOORD.xy) % ivec2(64), 0).r;
	vec3 light = vec3(0.0);
	float through = 1.0;
	for (int i = 0; i < steps; i++) {
		vec3 p = eye + ray * t;
		float base = p.z > 38.0 ? -1.6 : 0.0;
		float low = exp(-max(p.y - base, 0.0) * 1.1);
		float curl = forest_noise(p.xz * 0.45 + vec2(time_of_play * 0.05, p.y * 0.6 - time_of_play * 0.02));
		float d = density * (0.55 + 1.5 * low * curl);
		float absorb = exp(-d * dt);
		light += through * (1.0 - absorb) * deep_at(p);
		through *= absorb;
		t += dt;
	}
	ALBEDO = shown(light);
	ALPHA = 1.0 - through;
}
