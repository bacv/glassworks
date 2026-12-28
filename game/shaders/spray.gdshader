shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, blend_mix, cull_disabled;

#include "light.gdshaderinc"

varying vec3 world;
varying vec3 world_normal;
varying vec2 flat_at;
varying float sun;

vec4 dice(vec2 p) {
	vec4 q = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	q += dot(q, q.wzxy + 33.33);
	return fract((q.xxyz + q.yzzw) * q.zywx);
}

float drops(vec2 at, float size, float many) {
	vec2 p = at / size;
	vec4 h = dice(floor(p) + 517.0);
	float round_one = mix(0.14, 0.42, h.z * h.z);
	float away = length(fract(p) - mix(vec2(round_one), vec2(1.0 - round_one), h.xy));
	float soft = fwidth(p.x) + fwidth(p.y);
	return step(h.w, many) * (1.0 - smoothstep(round_one - soft * 0.5, round_one + soft * 0.5 + 0.02, away)) * clamp(1.6 - soft, 0.35, 1.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 side = normalize(cross(world_normal, abs(world_normal.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	flat_at = vec2(dot(world, side), dot(world, cross(side, world_normal))) + UV2.y * vec2(3.7, 5.3);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float out_there = length(UV);
	if (out_there > 1.0) {
		discard;
	}
	float mist = UV2.x;
	float inside = 1.0 - out_there * out_there;
	float line = 1.0 - smoothstep(0.55, 1.0, out_there);
	float cover = line * COLOR.a * (1.0 - mist);
	if (mist > 0.01) {
		float many = inside * inside * mix(1.0, 0.6, mist) * mix(0.35, 1.0, COLOR.a);
		float spots = max(drops(flat_at, 0.008, many * 1.4), max(drops(flat_at.yx + 3.1, 0.015, many * 0.8), drops(flat_at + 7.7, 0.03, many * 0.2)));
		cover = max(cover, max(spots * mist * mix(0.45, 1.0, COLOR.a), inside * inside * 0.10 * COLOR.a * mist));
	}
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	ALBEDO = shown(COLOR.rgb);
	EMISSION = shown(COLOR.rgb * ambient_towards(world, n));
	ALPHA = clamp(cover, 0.0, 1.0);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
