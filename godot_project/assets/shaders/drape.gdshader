shader_type spatial;
render_mode cull_disabled;
// Cloth that has fallen (drape.gd). Its corners wander, so a texture that hangs on their place would swim: only the colour of the corners.
// Pavements are drawn up to three centimetres above the ground that is solid, and thin cloth would be hidden in them.
uniform float lift = 0.04;

void vertex() {
	VERTEX.y += lift;
}

void fragment() {
	ALBEDO = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	ROUGHNESS = 0.95;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
