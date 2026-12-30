global uniform sampler3D sun_volume : repeat_disable, filter_linear;
global uniform sampler3D amb_volume : repeat_disable, filter_linear;
global uniform sampler3D dir_volume : repeat_disable, filter_linear;
global uniform vec3 volume_origin;
global uniform vec3 volume_size;
global uniform float ps1;
global uniform float time_of_play;
global uniform float fill;
global uniform vec3 focus_low;
global uniform vec3 focus_high;

global uniform vec4 site;

global uniform sampler3D deep_lamps : repeat_disable, filter_linear;
global uniform sampler3D deep_rest : repeat_disable, filter_linear;
global uniform sampler3D deep_aim : repeat_disable, filter_linear;
global uniform vec3 deep_low;
global uniform vec3 deep_size;
global uniform float deep_power;

const float DEEP_DOWN = -400.0;

vec3 deep_at(vec3 p) {
	vec3 u = (p - deep_low) / deep_size;
	return textureLod(deep_lamps, u, 0.0).rgb * deep_power + textureLod(deep_rest, u, 0.0).rgb;
}

vec3 deep_towards(vec3 p, vec3 n) {
	vec3 u = (p + n * 0.2 - deep_low) / deep_size;
	vec3 aim = textureLod(deep_aim, u, 0.0).rgb;
	float strong = min(length(aim), 1.0);
	float face = dot(aim / max(strong, 0.001), n);
	return deep_at(p + n * 0.2) * (1.0 - strong + strong * 4.0 * mix(max(face, 0.0), 0.25 + 0.25 * face, 0.25));
}

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen(vec3 colour) {
	return colour * (colour * (colour * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 shown(vec3 light) {
	light = max(light, vec3(0.0));
	vec3 x = max(1.055 * pow(light, vec3(1.0 / 2.4)) - 0.055, light * 12.0 * step(light, vec3(0.002)));
	return x - (seen(x) - light) / (x * (x * 0.915918033 + 1.364342222) + 0.012522878);
}
#else
vec3 seen(vec3 colour) {
	return colour;
}

vec3 shown(vec3 light) {
	return light;
}
#endif

float forest_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float creek_side(vec3 p) {
	float away = max(0.0, max(-44.0 - p.x, p.x - 114.0));
	float y = -27.2 + 1.2 * sin(p.x * 0.12) + 0.6 * sin(p.x * 0.05 + 2.0) - 0.006 * away * away;
	return abs(-p.z - y);
}

vec3 bank(vec3 albedo, vec3 p, float up) {
	float d = creek_side(p);
	if (d > 5.0) {
		return albedo;
	}
	float ragged = (forest_noise(p.xz * 0.8) - 0.5) * 1.5 + (forest_noise(p.xz * 3.7) - 0.5) * 0.6;
	float mud = (1.0 - smoothstep(2.3, 3.5, d + ragged)) * smoothstep(0.3, 0.7, up);
	float damp = 1.0 - smoothstep(-0.42, -0.12, p.y + ragged * 0.10);
	float clod = 0.65 + 0.7 * forest_noise(p.xz * 11.0);
	albedo = mix(albedo, vec3(0.115, 0.082, 0.050) * clod, mud * 0.85);
	return albedo * mix(1.0, 0.42, damp * step(d, 4.0));
}

float beyond_site(vec3 p) {
	return max(max(site.x - p.x, p.x - site.z), max(site.y - p.z, p.z - site.w));
}

float canopy(vec3 p) {
	return smoothstep(0.0, 15.0, beyond_site(p));
}

global uniform sampler2D trail_map : repeat_disable, filter_linear;
global uniform vec4 trail_area;

float trail_away(vec3 p) {
	vec2 u = (p.xz - trail_area.xy) / trail_area.zw;
	return max(abs(u.x - 0.5), abs(u.y - 0.5)) < 0.499 ? textureLod(trail_map, u, 0.0).r * 4.0 : 4.0;
}

vec3 trodden(vec3 albedo, vec3 p, float up) {
	float d = trail_away(p);
	if (d > 1.6 || p.y > 1.6) {
		return albedo;
	}
	float ragged = (forest_noise(p.xz * 1.3) - 0.5) * 0.7 + (forest_noise(p.xz * 5.1) - 0.5) * 0.35;
	float worn = (1.0 - smoothstep(0.35, 0.95, d + ragged)) * mix(0.6, 1.0, forest_noise(p.xz * 0.33 + 9.0)) * smoothstep(0.5, 0.8, up);
	vec3 earth = mix(vec3(0.150, 0.112, 0.072), vec3(0.30, 0.235, 0.16), canopy(p)) * (0.7 + 0.6 * forest_noise(p.xz * 13.0));
	return mix(albedo, earth, worn * mix(0.7, 0.62, canopy(p)));
}

global uniform sampler2D crown_map : repeat_disable, filter_linear;
global uniform sampler2D dapple_map : repeat_enable, filter_linear_mipmap;
global uniform vec4 crown_area;

vec2 along_sun(vec3 p) {
	return p.xz + vec2(0.692, -1.423) * p.y;
}

float crown_cover(vec3 p) {
	vec2 u = (along_sun(p) - crown_area.xy) / crown_area.zw;
	vec2 c = texture(crown_map, u).rg;
	return c.r * step(p.y, c.g * 24.0) * step(max(abs(u.x - 0.5), abs(u.y - 0.5)), 0.5);
}

float dapple(vec3 p) {
	vec2 q = along_sun(p);
	float gust = 0.6 + 0.4 * sin(time_of_play * 0.37 + q.x * 0.05);
	vec2 high = vec2(sin(time_of_play * 0.9 + q.y * 0.31), cos(time_of_play * 0.7 + q.x * 0.27)) * 0.055 * gust;
	vec2 low = vec2(sin(time_of_play * 1.7 + q.x * 0.9), sin(time_of_play * 1.3 + q.y * 1.1)) * 0.022 * gust;
	float clump = textureLod(dapple_map, (q + high * 2.0) * 0.055, 4.5).r;
	float near = texture(dapple_map, (q + high) * 0.25).r;
	float far = texture(dapple_map, (q.yx * vec2(1.0, -1.0) + low) * 0.29 + 0.37).g;
	return near * far * smoothstep(0.42, 0.78, clump);
}

const float OPEN_AIR = 400.0;
const vec3 OPEN_SKY = vec3(0.30, 0.37, 0.46);

float leaf_light(vec3 p) {
	if (p.x > OPEN_AIR) {
		return 1.0;
	}
	float cover = max(crown_cover(p), canopy(p) * (1.0 - smoothstep(13.0, 24.0, p.y)));
	return cover > 0.0 ? mix(1.0, dapple(p), cover) : 1.0;
}

float sunbeam(vec3 p) {
	vec2 q = along_sun(p);
	float gap = forest_noise(q * 0.31) * 0.65 + forest_noise(q * 0.9 + 7.0) * 0.35;
	return smoothstep(0.58, 0.74, gap);
}

vec3 lifted(vec3 light) {
	return light * (1.0 + fill / (1.0 + 14.0 * dot(light, vec3(0.3, 0.6, 0.1))));
}

vec3 volume_uv(vec3 p) {
	vec3 q = vec3(p.x, -p.z, p.y);
	return (q - volume_origin) / volume_size;
}

float sun_at(vec3 p) {
	if (p.x > OPEN_AIR) {
		return 1.0;
	}
	vec3 u = volume_uv(p);
	float inside = step(max(max(abs(u.x - 0.5), abs(u.y - 0.5)), u.z - 0.5), 0.5);
	float sun = mix(1.0, textureLod(sun_volume, u, 0.0).r, inside);
	float shade = canopy(p) * (1.0 - smoothstep(13.0, 24.0, p.y));
	return shade > 0.0 ? sun * mix(1.0, sunbeam(p), shade) : sun;
}

vec3 under_trees(vec3 light, vec3 p) {
	float shade = canopy(p);
	return shade > 0.0 ? mix(light, mix(vec3(0.050, 0.082, 0.062), vec3(0.30, 0.40, 0.30), smoothstep(9.0, 26.0, p.y)), shade) : light;
}

vec3 ambient_at(vec3 p) {
	if (p.x < DEEP_DOWN) {
		return deep_at(p);
	}
	if (p.x > OPEN_AIR) {
		return OPEN_SKY;
	}
	return under_trees(textureLod(amb_volume, volume_uv(p), 0.0).rgb, p);
}

vec4 ambient_and_room(vec3 p) {
	if (p.x < DEEP_DOWN) {
		return vec4(deep_at(p), 1.0);
	}
	vec4 a = textureLod(amb_volume, volume_uv(p), 0.0);
	return vec4(under_trees(a.rgb, p), a.a);
}

vec3 ambient_towards(vec3 p, vec3 n) {
	if (p.x < DEEP_DOWN) {
		return deep_towards(p, n);
	}
	if (p.x > OPEN_AIR) {
		return OPEN_SKY * (0.8 + 0.35 * n.y) + vec3(0.10, 0.085, 0.06) * (0.5 - 0.5 * n.y);
	}
	vec3 u = volume_uv(p + n * 0.35);
	vec3 a = under_trees(textureLod(amb_volume, u, 0.0).rgb, p);
	vec3 d = textureLod(dir_volume, u, 0.0).rgb;
	return lifted(a * max(1.0 + 1.6 * dot(d, n), 0.15));
}

vec4 snap(vec4 clip, vec2 viewport) {
	vec2 grid = viewport * 0.5;
	vec2 s = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	return vec4(mix(clip.xy, s, ps1), clip.zw);
}

global uniform vec4 torch_at;
global uniform vec3 torch_way;

vec3 torch(vec3 p, vec3 n) {
	vec3 way = p - torch_at.xyz;
	float far = length(way);
	if (torch_at.w <= 0.0 || far > 17.0) {
		return vec3(0.0);
	}
	way /= max(far, 0.05);
	float rim = max(1e-4, (1.0 - dot(way, torch_way)) / 0.171);
	if (rim >= 1.0) {
		return vec3(0.0);
	}
	float left = 1.0 - pow(far / 17.0, 4.0);
	float facing = n == vec3(0.0) ? 0.6 : abs(dot(n, way));
	return vec3(1.0, 0.709, 0.342) * torch_at.w * (1.0 - rim * rim * rim) * left * left * pow(max(far, 0.05), -1.1) * facing;
}
