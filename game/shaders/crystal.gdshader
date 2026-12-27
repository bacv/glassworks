shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform vec3 tone : source_color = vec3(1.0);
uniform float strength = 0.2;

varying vec3 world;
varying float up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = UV.y;
}

void fragment() {
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	n *= sign(dot(n, view));
	float edge = pow(1.0 - max(dot(n, view), 0.0), 2.0);
	vec3 bent = refract(-view, n, 0.72);
	float vein = forest_noise(world.xz * 7.0 + bent.xz * 3.0 + world.y * 3.0);
	vec3 through = deep_at(world + bent * 0.7) * 0.6 + deep_at(world + bent * 0.3) * 0.4;
	vec3 deep_tone = tone * tone;
	vec3 mirrored = deep_at(world + reflect(-view, n) * 1.4);
	vec3 own = deep_tone * strength * (0.25 + 0.9 * vein * vein + 0.6 * edge);
	ALBEDO = shown(tone * 0.12);
	EMISSION = shown(own + through * deep_tone * (0.35 + 0.5 * vein) + mirrored * (0.04 + 0.5 * edge));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? 0.0 : 1.0) * ATTENUATION;
}
