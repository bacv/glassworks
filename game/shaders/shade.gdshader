shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float soft = 1.0 - smoothstep(0.15, 1.0, length(q));
	ALBEDO = vec3(0.05, 0.045, 0.05);
	ALPHA = soft * 0.55;
}
