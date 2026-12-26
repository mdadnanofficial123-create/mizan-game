shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;  // With fog the whole sheet would glow as a rectangle.
// The pool of light that two lamps throw on the road. The near end of the sheet is at UV.y = 0.
uniform float night : hint_range(0.0, 1.0) = 0.0;

float one(vec2 p, float x) {
	float wide = 0.35 + p.y * 1.5;
	float d = (p.x - x * (1.0 + p.y * 0.5)) / wide;
	return exp(-d * d * 2.2) * smoothstep(0.0, 0.16, p.y) * pow(max(1.0 - p.y, 0.0001), 1.6);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 11.0, clamp(UV.y, 0.0, 1.0));
	float l = one(p, -0.62) + one(p, 0.62);
	ALBEDO = vec3(1.0, 0.93, 0.78) * l * 0.30 * night * smoothstep(5.4, 2.0, abs(p.x));
}
