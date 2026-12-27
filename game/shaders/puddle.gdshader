shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;

#include "light.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform float lake = 0.0;
uniform vec4 rings[6];
global uniform float mirror;

varying vec3 world;
varying float deep;

vec3 seen_at(vec2 uv, mat4 from_clip, mat4 from_view) {
	float depth = textureLod(depth_map, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 v = from_clip * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return (from_view * vec4(v.xyz / v.w, 1.0)).xyz;
}

float swell(vec2 q) {
	float t = time_of_play;
	return forest_noise(q * 1.7 + vec2(t * 0.10, t * 0.07)) * 0.7 + forest_noise(q * 5.3 - vec2(t * 0.13, t * 0.16)) * 0.3;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	deep = UV.x;
}

void fragment() {
	vec3 toward = world - CAMERA_POSITION_WORLD;
	float away = length(toward);
	vec3 ray = toward / away;
	float e = 0.06;
	vec2 q = world.xz;
	float h = swell(q);
	vec2 slope = vec2(swell(q + vec2(e, 0.0)) - h, swell(q + vec2(0.0, e)) - h) / e * mix(0.010, 0.020, lake);
	for (int i = 0; i < 6; i++) {
		vec2 off = q - rings[i].xy;
		float d = length(off);
		float age = time_of_play - rings[i].z;
		if (age > 0.0 && age < 2.2 && d < 1.6 && d > 0.001) {
			float front = d - age * 0.55;
			slope += off / d * sin(front * 48.0) * exp(-front * front * 55.0) * (1.0 - age / 2.2) * 0.16 * rings[i].w;
		}
	}
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec2 bent = clamp(SCREEN_UV + n.xz * 0.25 / (1.0 + away * 0.2), 0.002, 0.998);
	vec3 bed = seen(textureLod(screen, bent, 0.0).rgb);
	vec3 clear = exp(-deep * vec3(3.2, 2.5, 2.7) * mix(1.6, 1.0, lake));
	vec3 murk = deep_at(world + vec3(0.0, 0.4, 0.0)) * mix(vec3(0.030, 0.024, 0.017), vec3(0.012, 0.034, 0.036), lake);

	vec3 r = reflect(ray, n);
	r.y = max(r.y, 0.02);
	r = normalize(r);
	vec3 mirrored = deep_at(world + r * 1.2) * 0.12 + deep_at(world + r * 3.0) * 0.08;
	mat4 to_clip = PROJECTION_MATRIX * VIEW_MATRIX;
	float width = 0.16;
	float t = 0.08 + width * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	for (int i = 0; i < int(mirror); i++) {
		vec3 p = world + r * t;
		vec4 c = to_clip * vec4(p, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (c.w <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
			break;
		}
		float there = distance(seen_at(uv, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX), CAMERA_POSITION_WORLD);
		float here = distance(p, CAMERA_POSITION_WORLD);
		if (there < here && here - there < width * 2.0 + 0.5) {
			vec2 rim = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(0.0), vec2(0.08), 1.0 - uv);
			mirrored = mix(mirrored, min(seen(textureLod(screen, uv, 0.5).rgb), vec3(2.0)), rim.x * rim.y);
			break;
		}
		width *= 1.2;
		t += width;
	}
	float fresnel = 0.10 + 0.88 * pow(1.0 - max(dot(n, -ray), 0.0), 2.4);
	float cover = smoothstep(0.0, 0.022, deep);
	ALBEDO = shown(mix(bed, (bed * clear * 0.55 + murk) * (1.0 - fresnel) + mirrored * fresnel, cover));
}
