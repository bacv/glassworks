uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_colour = vec3(1.0);
uniform vec3 sky_colour = vec3(0.3);
uniform sampler2D ground_sun : repeat_disable, filter_linear;
uniform sampler2D ground_ind : repeat_disable, filter_linear;
uniform vec4 ground_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D sun_volume : repeat_disable, filter_linear;
uniform vec3 volume_origin = vec3(0.0);
uniform vec3 volume_size = vec3(1.0);
uniform vec3 volume_tiles = vec3(1.0);
uniform vec2 volume_inset = vec2(0.0);
uniform vec3 haze = vec3(0.75);
uniform vec3 zenith = vec3(0.3, 0.45, 0.68);
uniform float haze_density = 0.0;
uniform float haze_end = 500.0;
uniform float fill = 0.0;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen(vec3 colour) {
	return colour * (colour * (colour * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 shown(vec3 light) {
	light = max(light, vec3(0.0));
	return max(1.055 * pow(light, vec3(1.0 / 2.4)) - 0.055, light * 12.92 * step(light, vec3(0.0031308)));
}
#else
vec3 seen(vec3 colour) {
	return colour;
}

vec3 shown(vec3 light) {
	return light;
}
#endif

vec2 ground_uv(vec2 xz) {
	return (xz - ground_rect.xy) * ground_rect.zw;
}

float sun_on_ground(vec2 xz) {
	float m = textureLod(ground_sun, ground_uv(xz), 0.0).r;
	return m * m;
}

vec3 light_on_ground(vec2 xz) {
	return textureLod(ground_ind, ground_uv(xz), 0.0).rgb;
}

float sun_below(vec3 p, float above) {
	return sun_on_ground(p.xz - sun_dir.xz * (max(above, 0.0) / sun_dir.y));
}

float sun_in_volume(vec3 p) {
	float up = p.y - volume_origin.y;
	vec2 s = p.xz - sun_dir.xz * (up / sun_dir.y);
	vec2 uv = clamp((s - volume_origin.xz) / volume_size.xz, volume_inset, 1.0 - volume_inset);
	float layer = clamp(floor(clamp(up / volume_size.y, 0.0, 1.0) * volume_tiles.z), 0.0, volume_tiles.z - 1.0);
	vec2 tile = (vec2(mod(layer, volume_tiles.x), floor(layer / volume_tiles.x)) + uv) / volume_tiles.xy;
	return textureLod(sun_volume, tile, 0.0).r;
}

float sun_at(vec3 p, float above) {
	if (above < 2.5) {
		return sun_below(p, above);
	}
	return sun_in_volume(p);
}

vec3 sky_at(vec2 root, float above) {
	return mix(light_on_ground(root), sky_colour, smoothstep(0.5, 12.0, above) * 0.85);
}

vec3 swayed(vec3 p, float above, float amount) {
	float bend = amount * smoothstep(1.0, 14.0, above);
	p.x += sin(TIME * 0.9 + p.z * 0.35 + p.y * 0.2) * 0.09 * bend;
	p.z += cos(TIME * 0.7 + p.x * 0.31) * 0.09 * bend;
	return p;
}

vec3 haze_toward(vec3 way) {
	float toward = max(dot(normalize(way.xz + vec2(0.00001)), normalize(sun_dir.xz + vec2(0.00001))), 0.0);
	return haze * mix(0.4, 1.0, toward * toward);
}

float haze_at(float far) {
	return max(1.0 - exp(-far * haze_density), smoothstep(haze_end * 0.7, haze_end * 0.98, far));
}

vec3 sun_on_water(vec3 mirrored) {
	float sun = max(dot(mirrored, sun_dir), 0.0);
	return sun_colour * (pow(sun, 420.0) * 14.0 + pow(sun, 40.0) * 0.9);
}