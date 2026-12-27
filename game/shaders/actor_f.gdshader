shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D paint_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 shirt = vec3(1.0);
uniform vec3 trousers = vec3(1.0);
uniform float highlight = 0.0;
uniform int blobs = 0;
uniform mat4 to_frame = mat4(1.0);
uniform mat4 from_frame = mat4(1.0);
uniform vec3 centre[2];
uniform vec3 radius[2];
uniform mat4 moved[2];
uniform vec3 gate = vec3(0.0);
uniform int links = 0;
uniform mat4 chain[8];

varying vec3 world;
varying vec3 world_normal;
varying float sun;

vec3 bend(vec3 p, float along) {
	if (links > 0 && along > 0.0) {
		int i = min(int(along), links - 2);
		vec4 a = chain[i] * vec4(p, 1.0);
		vec4 b = chain[i + 1] * vec4(p, 1.0);
		return mix(a.xyz, b.xyz, clamp(along - float(i), 0.0, 1.0));
	}
	if (blobs == 0) {
		return p;
	}
	vec3 q = (to_frame * vec4(p, 1.0)).xyz;
	vec3 sum = vec3(0.0);
	float total = 0.0;
	float free = 1.0;
	for (int i = 0; i < blobs; i++) {
		float w = (1.0 - smoothstep(0.22, 1.0, length((q - centre[i]) / radius[i]))) * smoothstep(gate.x, gate.y, q.z * gate.z);
		sum += w * ((moved[i] * vec4(q, 1.0)).xyz - q);
		total += w;
		free *= 1.0 - w;
	}
	q += total > 0.0001 ? sum * (1.0 - free) / total : vec3(0.0);
	return (from_frame * vec4(q, 1.0)).xyz;
}

void vertex() {
	vec3 side = normalize(abs(NORMAL.y) < 0.9 ? cross(vec3(0.0, 1.0, 0.0), NORMAL) : cross(vec3(1.0, 0.0, 0.0), NORMAL));
	vec3 up = cross(NORMAL, side);
	vec3 p = bend(VERTEX, UV2.x);
	if (blobs > 0 || links > 0 && UV2.x > 0.0) {
		vec3 turned = cross(bend(VERTEX + side * 0.003, UV2.x) - p, bend(VERTEX + up * 0.003, UV2.x) - p);
		NORMAL = length(turned) > 0.0000001 ? normalize(turned) : NORMAL;
	}
	VERTEX = p;
	world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(p, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec3 albedo = COLOR.rgb * seen(tint) * seen(texture(paint_map, UV).rgb) * (0.80 + 0.20 * smoothstep(-0.6, 0.8, n.y));
	if (UV.x < 0.5 && UV.y < 0.5 || UV.x > 0.5 && UV.x < 0.656 && UV.y > 0.5 && UV.y < 0.571) {
		albedo *= shirt;
	} else if (UV.x < 0.5 && UV.y < (UV.x < 0.25 ? 0.87 : 0.81)) {
		albedo *= trousers;
	}
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	float rim = pow(1.0 - max(dot(n, view), 0.0), 3.0);
	ALBEDO = shown(albedo);
	EMISSION = shown(albedo * ambient_towards(world, n) + ambient_at(world - view * 1.5) * rim * 0.10 + vec3(1.0, 0.8, 0.45) * highlight * (0.015 + rim * 0.12));
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
