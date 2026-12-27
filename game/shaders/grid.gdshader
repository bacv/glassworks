shader_type spatial;

global uniform float time_of_play;

uniform float strength = 1.0;
uniform vec3 tone : source_color = vec3(0.16, 0.75, 1.0);
uniform vec3 middle = vec3(-577.5, 0.0, 19.6);

varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float line(float v, float wide) {
	float w = max(fwidth(v), 0.0005);
	float d = abs(fract(v - 0.5) - 0.5);
	return 1.0 - smoothstep(wide, wide + w * 1.5, d);
}

void fragment() {
	vec3 a = abs(facing);
	float thin;
	float wide;
	if (a.y > 0.5) {
		thin = max(line(world.x, 0.012), line(world.z, 0.012));
		wide = max(line(world.x, 0.05), line(world.z, 0.05));
	} else {
		float along = a.x > a.z ? world.z : world.x;
		thin = max(line(along / 1.5, 0.007), max(line((world.y - 0.32) / 1.9, 0.006), step(abs(world.y - 0.05), 0.02)));
		wide = max(line(along / 1.5, 0.028), line((world.y - 0.32) / 1.9, 0.022));
	}
	float away = distance(world.xz, middle.xz);
	float wave = smoothstep(0.75, 1.0, sin(away * 0.9 - time_of_play * 1.4) * 0.5 + 0.5);
	float level = a.y > 0.5 ? strength : 0.55;
	ALBEDO = vec3(0.012, 0.014, 0.020);
	ROUGHNESS = 0.28;
	SPECULAR = 0.6;
	EMISSION = tone * level * (thin * (0.9 + 2.0 * wave) + wide * (0.10 + 0.22 * wave));
}
