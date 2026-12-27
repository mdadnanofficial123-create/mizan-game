shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Smoke and fire worked out in Blender (tools/blender/smoke.py): 8 x 8 moving pictures. Every picture knows how light from the right, the left,
// above, below, the front and behind falls on it, so the sun, a street lamp and the fire itself all light the same cloud correctly.

uniform sampler2D light_a : filter_linear_mipmap, repeat_disable;  // right, left, above, how thick
uniform sampler2D light_b : filter_linear_mipmap, repeat_disable;  // below, front, behind, how hot
uniform bool loop = false;
uniform float heat = 0.0;  // How bright what burns is.
uniform float dense = 1.0;  // More makes it harder to look through.
uniform float ember = 0.0;  // An explosion glows from within for a moment.
uniform float round_edge = 0.35;  // Metres over which it thins out before a wall or the ground.
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying flat float turn;
varying flat float at;
varying flat float age;

void vertex() {
	mat4 to = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	turn = INSTANCE_CUSTOM.x;
	age = INSTANCE_CUSTOM.y;
	at = loop ? fract(INSTANCE_CUSTOM.z) * 64.0 : clamp(INSTANCE_CUSTOM.z, 0.0, 1.0) * 62.99;
	if (loop) {  // Flames stand upright.
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 side = normalize(cross(up, to[2].xyz) + vec3(0.0001, 0.0, 0.0));
		to[0].xyz = side;
		to[1].xyz = normalize(mix(up, to[1].xyz, 0.25));
		turn = 0.0;
	}
	mat4 spin = mat4(vec4(cos(turn), sin(turn), 0.0, 0.0), vec4(-sin(turn), cos(turn), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	mat4 size = mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * to * spin * size;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

varying vec4 a;
varying vec4 b;

vec3 burning(float t) {
	return vec3(1.0, 0.36, 0.07) * smoothstep(0.02, 0.5, t) + vec3(0.7, 0.62, 0.22) * smoothstep(0.35, 0.95, t);
}

void fragment() {
	float one = floor(at);
	float two = loop ? mod(one + 1.0, 64.0) : min(one + 1.0, 63.0);
	vec2 u1 = (UV + vec2(mod(one, 8.0), floor(one / 8.0))) / 8.0;
	vec2 u2 = (UV + vec2(mod(two, 8.0), floor(two / 8.0))) / 8.0;
	a = mix(texture(light_a, u1), texture(light_a, u2), fract(at));
	b = mix(texture(light_b, u1), texture(light_b, u2), fract(at));
	float behind = texture(depth_texture, SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, behind, 1.0);
	float soft = clamp((VERTEX.z - p.z / p.w) / round_edge, 0.0, 1.0);
	float hot = b.a * heat;
	float inner = ember * exp(-age * 11.0) * a.a * (1.25 - b.g * 0.75);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = vec3(0.0, 0.0, 1.0);
	EMISSION = burning(b.a) * hot + burning(min(inner, 1.0)) * inner * 3.5;
	float cover = 1.0 - pow(1.0 - min(a.a, 0.999), 1.0 + dense * COLOR.a);
	ALPHA = (1.0 - (1.0 - cover * COLOR.a) * (1.0 - min(b.a * min(heat, 1.0) * COLOR.a * 1.4, 1.0))) * soft;
	AO = 0.35 + 0.65 * a.b;
	AO_LIGHT_AFFECT = 0.0;
}

void light() {
	vec2 l = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * LIGHT.xy;
	vec3 w = vec3(l, LIGHT.z);
	w *= abs(w);  // The squares add up to one, the sign says from which side.
	float lit = (w.x > 0.0 ? w.x * a.r : -w.x * a.g) + (w.y > 0.0 ? w.y * a.b : -w.y * b.r) + (w.z > 0.0 ? w.z * b.g : -w.z * b.b);
	DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR * 0.45;
}
