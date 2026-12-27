shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, depth_draw_never, blend_mix, cull_disabled;

#include "light.gdshaderinc"

uniform vec4 tint : source_color = vec4(1.0);
uniform int style = 0;
uniform float grit = 1.0;
uniform float shine = 1.0;
uniform bool own = false;
uniform vec4 rim : source_color = vec4(0.0);

varying vec3 world;
varying vec3 world_normal;
varying vec2 flat_at;
varying float sun;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	flat_at = VERTEX.xy;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float away = length(UV);
	float edge = UV2.x;
	float blur = max(fwidth(away), 0.0001);
	float cover = 1.0 - smoothstep(edge - blur, edge + blur, away);
	vec2 p = flat_at * grit;
	if (style == 0 || style == 3) {
		float mist = pow(clamp(1.0 - (away - edge) / (1.0 - edge), 0.0, 1.0), 2.2);
		float dots = hash2(floor(flat_at * 420.0)) * 0.55 + hash2(floor(flat_at * 190.0)) * 0.45;
		float near = 1.0 - smoothstep(edge * 0.72, edge * 1.18, away);
		cover = max(near * (0.86 + 0.14 * soft(p * 26.0)), mist * step(1.0 - mist * 0.55, dots) * 0.8);
	} else if (style == 1) {
		cover *= 0.72 + 0.28 * soft(p * 30.0);
	} else {
		float rough = soft(p * 95.0) * 0.55 + soft(p * 38.0) * 0.45;
		cover *= smoothstep(0.24, 0.56, rough + 0.16 * (1.0 - away / edge));
	}
	vec3 colour = seen(tint.rgb);
	if (rim.a > 0.0) {
		float inner = 1.0 - smoothstep(edge * 0.80, edge * 1.10, away);
		float haze = pow(clamp(1.0 - (away - edge) / (1.0 - edge), 0.0, 1.0), 1.3) * rim.a * (0.75 + 0.25 * soft(p * 22.0));
		colour = mix(seen(rim.rgb), colour, inner);
		cover = max(inner * (0.88 + 0.12 * soft(p * 26.0)), haze);
	}
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	if (own) {
		ALBEDO = vec3(0.0);
		EMISSION = shown(colour * shine);
	} else {
		ALBEDO = shown(colour);
		EMISSION = shown(colour * ambient_towards(world, n));
	}
	ALPHA = clamp(cover * tint.a, 0.0, 1.0);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
