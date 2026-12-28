shader_type sky;

void sky() {
	float h = max(EYEDIR.y, 0.0);
	vec3 c = mix(vec3(0.98, 0.98, 0.94), vec3(0.30, 0.52, 0.86), smoothstep(-0.02, 0.5, h));
	float d = max(dot(EYEDIR, normalize(vec3(-0.36, 0.52, 0.74))), 0.0);
	d *= d;
	d *= d;
	d *= d;
	COLOR = c + vec3(1.0, 0.8, 0.5) * (d * 0.5 + smoothstep(0.985, 0.995, d) * 8.0);
}
