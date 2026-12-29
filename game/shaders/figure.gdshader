shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

#include "light.gdshaderinc"

uniform vec3 skin : source_color = vec3(0.80, 0.60, 0.46);
uniform vec3 shirt : source_color = vec3(0.62, 0.22, 0.20);
uniform vec3 trousers : source_color = vec3(0.16, 0.20, 0.32);
uniform vec3 leather : source_color = vec3(0.13, 0.11, 0.10);
uniform vec3 hair : source_color = vec3(0.22, 0.12, 0.08);
uniform vec3 trim : source_color = vec3(0.85, 0.84, 0.80);
uniform float highlight = 0.0;
uniform int blobs = 0;
uniform vec3 centre[4];
uniform vec3 radius[4];
uniform mat4 moved[4];
uniform mat4 turned[4];
uniform float ring = 0.0;
uniform float stout = 0.0;
uniform mat4 trunk = mat4(1.0);
uniform float vest = 0.0;
uniform float hat = 0.0;
uniform float overalls = 0.0;
uniform float tailed = 0.0;
uniform mat4 tail = mat4(1.0);
uniform mat4 head = mat4(1.0);

varying vec3 world;
varying vec3 world_normal;
varying float sun;
varying vec3 still;
varying flat int kind;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 a = vec4(hash3(i), hash3(i + vec3(1, 0, 0)), hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)));
	vec4 b = vec4(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)));
	vec4 c = mix(a, b, f.z);
	vec2 d = mix(c.xz, c.yw, f.x);
	return mix(d.x, d.y, f.y);
}

void vertex() {
	kind = int(UV.x + 0.5);
	still = vec3(UV2, UV.y);
	for (int i = 0; i < blobs; i++) {
		float near = 1.0 - smoothstep(0.25, 1.0, length((still - centre[i]) / radius[i]));
		near *= smoothstep(0.02, 0.085, still.z * sign(centre[i].z));
		VERTEX += mat3(turned[i]) * ((moved[i] * vec4(still, 1.0)).xyz - still) * near;
	}
	if (tailed > 0.0 && still.y > 1.3 && (kind == 4 || kind == 1)) {
		float loose = smoothstep(-0.120, -0.150, still.z);
		VERTEX += mat3(head) * ((tail * vec4(still, 1.0)).xyz - still) * loose;
	}
	if (stout > 0.0 && abs(still.x) < 0.24 && still.y > 0.80 && still.y < 1.45 && kind != 4) {
		vec2 out_way = normalize(vec2(still.x * 0.9, still.z + 0.012));
		float high = (still.y - 1.07) / (still.y > 1.07 ? 0.25 : 0.17);
		float round_one = exp(-high * high) * (1.0 - smoothstep(0.17, 0.24, abs(still.x)));
		float much = mix(0.060, 0.215, smoothstep(-0.6, 0.9, out_way.y));
		VERTEX += mat3(trunk) * vec3(out_way.x, -0.10, out_way.y) * round_one * much * stout;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	POSITION = snap(PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0), VIEWPORT_SIZE);
}

void fragment() {
	if (hat > 0.5 && kind == 4 && still.y > 1.715) {
		discard;
	}
	vec3 n = normalize(world_normal);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec3 albedo = seen(skin);
	if (kind == 1) {
		albedo = seen(shirt);
	} else if (kind == 2) {
		albedo = seen(trousers);
	} else if (kind == 3) {
		albedo = seen(leather);
	} else if (kind == 4) {
		albedo = seen(hair);
	} else if (kind == 5) {
		albedo = vec3(0.008);
	} else if (kind == 6) {
		albedo = seen(trim);
	}
	if (ring > 0.0 && kind == 0 && still.z > 0.045 && still.y > 1.5) {
		vec2 at = vec2(abs(still.x), still.y - 1.603);
		float outer = length(at / vec2(0.043, 0.041));
		float inner = length((at - vec2(0.0, 0.003)) / vec2(0.026, 0.0135));
		float hairy = (1.0 - smoothstep(0.96, 1.0, outer)) * smoothstep(1.0, 1.06, inner) * (1.0 - smoothstep(0.024, 0.027, at.y));
		albedo = mix(albedo, seen(hair), hairy);
		float lips = 1.0 - smoothstep(0.9, 1.0, length((at - vec2(0.0, 0.002)) / vec2(0.019, 0.0055)));
		albedo = mix(albedo, albedo * vec3(0.62, 0.36, 0.34), lips);
	}
	float glint = 0.0;
	if (vest > 0.5 && kind == 1 && abs(still.x) < 0.175) {
		albedo = seen(vec3(0.95, 0.36, 0.08));
		float band = max(1.0 - step(0.022, abs(still.y - 1.09)), 1.0 - step(0.022, abs(still.y - 1.21)));
		band = max(band, (1.0 - step(0.018, abs(abs(still.x) - 0.095))) * step(1.21, still.y));
		albedo = mix(albedo, vec3(0.78, 0.80, 0.70), band);
		glint = band * pow(max(dot(n, view), 0.0), 3.0) * 0.25;
		albedo *= still.z > 0.0 ? smoothstep(0.003, 0.006, abs(still.x)) * 0.8 + 0.2 : 1.0;
	}
	if (overalls > 0.5) {
		bool bib = kind == 1 && abs(still.x) < 0.105 && still.y < 1.30 && still.z > 0.0;
		bool strap = kind == 1 && abs(abs(still.x) - 0.085) < 0.020 && still.y > 1.15;
		bool low = kind == 1 && still.y < 1.09 && abs(still.x) < 0.2;
		if (kind == 2 || bib || strap || low) {
			albedo = seen(vec3(0.18, 0.30, 0.52));
			float seam = 1.0 - step(0.0025, abs(abs(still.x) - 0.055)) * step(0.0025, abs(still.y - 1.25));
			albedo *= bib && abs(still.x) < 0.058 && still.y > 1.16 && still.y < 1.253 ? 1.0 - 0.35 * seam : 1.0;
		}
	}
	if (kind == 1 || kind == 2) {
		float soil = noise3(still * 7.0) * 0.6 + noise3(still * 19.0) * 0.4;
		albedo *= mix(vec3(1.0), vec3(0.86, 0.82, 0.76), smoothstep(0.45, 0.80, soil));
		albedo *= 0.90 + 0.20 * noise3(still * 240.0);
	}
	sun = sun_at(world + n * 0.12) * leaf_light(world);
	float rim = pow(1.0 - max(dot(n, view), 0.0), 3.0);
	ALBEDO = shown(albedo);
	EMISSION = shown(albedo * ambient_towards(world, n) + ambient_at(world - view * 1.5) * rim * 0.10 + vec3(1.0, 0.8, 0.45) * highlight * (0.015 + rim * 0.12) + ambient_at(world + view * 1.5) * glint);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * max(dot(NORMAL, LIGHT), 0.0) * (LIGHT_IS_DIRECTIONAL ? sun : 1.0) * ATTENUATION;
}
