vec3 sky_light(vec3 v, vec3 to_sun, vec3 sunlight) {
	float up = max(v.y, 0.0);
	float side = dot(normalize(v.xz + vec2(0.00001)), normalize(to_sun.xz)) * 0.5 + 0.5;
	vec3 low = mix(vec3(0.5, 0.59, 0.68), vec3(0.92, 0.7, 0.5), side * side);
	vec3 colour = mix(low, vec3(0.23, 0.4, 0.63), smoothstep(0.0, 0.28, up));
	colour = mix(colour, vec3(0.08, 0.2, 0.44), smoothstep(0.2, 0.95, up));
	float glow = max(dot(v, to_sun), 0.0);
	return colour + sunlight * (pow(glow, 6.0) * 0.08 + pow(glow, 60.0) * 0.2);
}

vec3 sea_line(vec3 v, vec3 to_sun, vec3 sunlight) {
	return sky_light(normalize(vec3(v.x, 0.0, v.z)), to_sun, sunlight) * vec3(0.66, 0.74, 0.8);
}
