shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rust_map : source_color, repeat_enable, filter_linear_mipmap;
uniform float textured = 0.0;
uniform float wear = 0.5;
uniform float grain = 1.6;
uniform float highlight = 0.0;
uniform float plastic = 0.0;
uniform float wood = 0.0;

varying vec3 world;
varying vec3 world_normal;
varying vec3 local;
varying vec3 flat_normal;
varying float sun;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * size + fract(MODEL_MATRIX[3].xyz * vec3(0.37, 0.61, 0.83)) * 3.0;
	flat_normal = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE);
}

vec3 around(sampler2D map, vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	return texture(map, p.zy).rgb * w.x + texture(map, p.xz).rgb * w.y + texture(map, p.xy).rgb * w.z;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec3 rust = seen(around(rust_map, local * grain, flat_normal));
	vec3 broad = seen(around(rust_map, local * grain * 0.23 + 0.37, flat_normal));
	float brown = (rust.r - rust.b) / max(rust.r, 0.004);
	float large = (broad.r - broad.b) / max(broad.r, 0.004);
	float level = dot(rust, vec3(0.4, 0.4, 0.2));
	float bare = smoothstep(1.02 - wear, 1.16 - wear, brown * 0.62 + large * 0.38);
	vec3 paint = seen(tint) * clamp(0.55 + level * 2.2, 0.55, 1.15);
	vec3 worn = mix(paint, mix(vec3(0.085, 0.036, 0.016), rust * 1.5, 0.6), bare);
	vec3 aged = mix(seen(tint), seen(tint) * vec3(1.02, 0.90, 0.62), 0.35 + 0.4 * large) * mix(1.0, 0.45, smoothstep(0.35, 0.8, brown * 0.5 + large * 0.5));
	worn = mix(worn, aged, plastic);
	worn = mix(worn, rust * seen(tint) * 3.2, wood);
	worn *= mix(1.0, 0.62 + 0.38 * smoothstep(-0.6, 0.7, n.y), wear);
	vec3 albedo = mix(worn, COLOR.rgb * seen(tint) * seen(texture(albedo_map, UV).rgb), textured);
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	float rim = pow(1.0 - max(dot(n, view), 0.0), 3.0);
	ALBEDO = shown(albedo);
	EMISSION = shown(albedo * ambient_towards(world, n) + ambient_at(world - view * 1.5) * rim * 0.05 + vec3(1.0, 0.8, 0.45) * highlight * (0.015 + rim * 0.12));
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
