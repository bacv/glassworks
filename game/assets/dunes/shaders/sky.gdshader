shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

#include "res://assets/plants/shaders/light.gdshaderinc"
#include "air.gdshaderinc"

uniform sampler2D albedo_map : repeat_enable, filter_linear_mipmap;

varying vec3 way;

void vertex() {
	way = VERTEX;
	VERTEX = CAMERA_POSITION_WORLD + VERTEX;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec3 v = normalize(way);
	vec3 colour;
	if (v.y < 0.0) {
		colour = sea_line(v, sun_dir, sun_colour);
	} else {
		colour = sky_light(v, sun_dir, sun_colour);
		vec2 p = v.xz / (v.y + 0.12);
		float veil = texture(albedo_map, p * 0.075 + vec2(TIME * 0.0006, 0.0)).r;
		float wisps = texture(albedo_map, p.yx * 0.19 + vec2(0.3, TIME * 0.0011)).r;
		float cloud = smoothstep(0.5, 0.95, veil * 0.75 + wisps * 0.35) * smoothstep(0.02, 0.2, v.y);
		float toward = pow(max(dot(v, sun_dir), 0.0), 3.0);
		colour = mix(colour, mix(vec3(0.66, 0.69, 0.74), vec3(1.1, 0.86, 0.64), toward), cloud * 0.6);
		colour += sun_colour * smoothstep(0.99985, 0.99995, dot(v, sun_dir)) * 6.0;
	}
	ALBEDO = shown(colour);
}
