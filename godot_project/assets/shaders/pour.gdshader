shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Running water: clear in the middle, bright at the rim where it bends the light, never quite still. It gets thinner as it falls.
uniform vec3 tint : source_color = vec3(0.86, 0.93, 0.95);

void vertex() {
	float run = VERTEX.y * 70.0 + TIME * 46.0;
	VERTEX.xz *= 1.0 + 0.10 * sin(run) + 0.08 * sin(run * 0.43 + 1.7);
	VERTEX.x += 0.0008 * sin(run * 0.21);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8);
	ALBEDO = tint;
	ALPHA = mix(0.10, 0.62, rim);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
}
