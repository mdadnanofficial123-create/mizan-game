shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color;
uniform float wind_strength = 0.05;
uniform float wind_speed = 1.8;
uniform vec2 wind_dir = vec2(1.0, 0.3);

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = max(VERTEX.y, 0.0);
	float sway = sin(TIME * wind_speed + world.x * 1.7 + world.z * 1.3);
	float weight = height * height / 0.16; // roots stay fixed
	VERTEX.xz += normalize(wind_dir) * sway * wind_strength * weight;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 0.8;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
