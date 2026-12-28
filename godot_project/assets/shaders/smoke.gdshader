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
uniform float plume = 0.0;  // 0: the pictures as they are. 1: thin smoke that hangs together, torn by the air, without the outline of a single puff.
uniform sampler3D air : filter_linear_mipmap, repeat_enable;  // How uneven the air is. It lies in the world, so neighbouring puffs are torn alike and run into one another.
instance uniform vec3 drag = vec3(0.0);  // How far the source moves between two puffs: each is drawn out over that way, so that no gaps are left.
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying flat float turn;
varying flat float at;
varying flat float age;
varying flat float big;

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
	big = length(MODEL_MATRIX[0].xyz);
	if (!loop) {
		vec2 flat_ = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (VERTEX.xy * big);
		vec2 way = (VIEW_MATRIX * vec4(drag, 0.0)).xy;
		float far = length(way);
		if (far > 0.001) {
			vec2 d = way / far;
			float half_ = max(length(VERTEX.xy) * big * 0.7071, 0.001);
			flat_ += d * dot(flat_, d) / half_ * far * 0.6;
		}
		VERTEX = vec3(flat_, 0.0);
		vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		MODELVIEW_MATRIX = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), middle);
		MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	} else {
	mat4 spin = mat4(vec4(cos(turn), sin(turn), 0.0, 0.0), vec4(-sin(turn), cos(turn), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	mat4 size = mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * to * spin * size;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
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
	if (plume > 0.0) {
		vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float wide = 0.9 / clamp(big, 0.3, 3.0);
		vec3 rise = vec3(0.13, -0.45, 0.07) * TIME;
		float torn = texture(air, here * wide * 0.55 + rise * 0.25).r * 0.62 + texture(air, here * wide * 1.7 + rise * 0.6).r * 0.38;
		vec2 off = UV * 2.0 - 1.0;
		float edge = 1.0 - dot(off, off);  // Thick in the middle, nothing at the rim.
		float thin = clamp(edge * 1.15 - (1.0 - torn) * mix(0.75, 1.25, age), 0.0, 1.0);
		vec4 soft_a = mix(textureLod(light_a, u1, 3.0), vec4(0.62, 0.62, 0.8, 1.0), 0.6);
		vec4 soft_b = mix(textureLod(light_b, u1, 3.0), vec4(0.4, 0.62, 0.55, 0.0), 0.6);
		float shade = mix(0.78, 1.12, torn);
		a = mix(a, vec4(soft_a.rgb * shade, smoothstep(0.0, 0.62, thin) * 0.9), plume);
		b = mix(b, vec4(soft_b.rgb * shade, 0.0), plume);
	}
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
	vec3 more = lit * ATTENUATION * LIGHT_COLOR * 0.45;
	if (!LIGHT_IS_DIRECTIONAL) {
		// Thin smoke only passes a little of a lamp on. Without a limit a dozen lamps of a street added up to a glowing white ball at night.
		float have = max(DIFFUSE_LIGHT.r, max(DIFFUSE_LIGHT.g, DIFFUSE_LIGHT.b));
		more *= 0.30 / (0.30 + max(more.r, max(more.g, more.b)) + have);
	}
	DIFFUSE_LIGHT += more;
}
