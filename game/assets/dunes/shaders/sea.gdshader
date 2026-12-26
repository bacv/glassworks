shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;

#include "res://assets/plants/shaders/light.gdshaderinc"
#include "air.gdshaderinc"

uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sea_haze = 0.0017;

varying vec3 world;
varying float depth;
varying float open;

void vertex() {
	open = COLOR.g;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float swell = (0.045 * sin(TIME * 0.55 + world.x * 0.045) + 0.02 * sin(TIME * 0.9 - world.x * 0.11)) * open;
	world.y += swell;
	depth = COLOR.r * 2.55 + swell;
	VERTEX.y += swell;
}

void fragment() {
	vec3 to = world - CAMERA_POSITION_WORLD;
	float far = length(to);
	vec3 v = to / far;
	vec2 p = world.xz;
	vec2 a = texture(normal_map, p * 0.11 + vec2(0.012, 0.03) * TIME).xy * 2.0 - 1.0;
	vec2 b = texture(normal_map, p.yx * 0.027 + vec2(0.009, -0.006) * TIME).xy * 2.0 - 1.0;
	vec2 slope = (a * 0.55 + b * 0.75) * mix(0.35, 1.0, open) / (1.0 + far * 0.004);
	vec3 n = normalize(vec3(slope.x * 0.34, 1.0, slope.y * 0.34));
	vec3 r = reflect(v, n);
	r.y = abs(r.y);
	float fresnel = 0.03 + 0.97 * pow(1.0 - max(dot(-v, n), 0.0), 5.0);
	fresnel = min(fresnel, 0.72);
	vec3 body = mix(vec3(0.17, 0.25, 0.22), vec3(0.025, 0.095, 0.14), smoothstep(0.1, 1.8, depth));
	vec3 colour = mix(body, sky_light(r, sun_dir, sun_colour), fresnel);
	colour += sun_colour * pow(max(dot(r, sun_dir), 0.0), 260.0) * 2.5;
	float speck = texture(albedo_map, p * 0.23 + vec2(0.0, 0.02) * TIME).r;
	float broad = texture(albedo_map, p * 0.037 - vec2(0.004, 0.01) * TIME).r;
	float wave = sin(depth * 9.0 + TIME * 0.7 + broad * 5.0);
	float foam = smoothstep(0.72, 1.0, wave) * (1.0 - smoothstep(0.25, 1.3, depth)) * smoothstep(0.35, 0.65, speck * 0.6 + broad * 0.5);
	foam = max(foam, (1.0 - smoothstep(0.015, 0.07, depth)) * smoothstep(0.3, 0.6, speck)) * open;
	foam += smoothstep(0.71, 0.8, broad * 0.6 + speck * 0.35) * 0.35 * open * smoothstep(1.0, 2.2, depth) * (1.0 - smoothstep(60.0, 260.0, far));
	colour = mix(colour, sun_colour * 0.35 + sky_colour, clamp(foam, 0.0, 0.85));
	float mist = 1.0 - exp(-far * sea_haze);
	ALBEDO = shown(mix(colour, sea_line(v, sun_dir, sun_colour), mist));
	ALPHA = clamp(max(smoothstep(0.0, 0.75, depth) * 0.95 + 0.05 * step(0.9, depth), foam * smoothstep(0.0, 0.02, depth)), 0.0, 1.0);
}
