shader_type spatial;
// People. The colour of each layer is in the vertex colour, and its roughness in the alpha.
render_mode cull_disabled;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = COLOR.a;
	SPECULAR = 0.35;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
