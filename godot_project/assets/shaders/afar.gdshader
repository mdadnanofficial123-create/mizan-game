shader_type spatial;
// People far away, see scripts/world/afar.gd. The walk is a picture: every column a corner of the shape, every two rows a moment (place, light).
render_mode cull_disabled, specular_disabled;

uniform sampler2D walk : filter_nearest, repeat_disable;
uniform float now = 0.0;
uniform int frames = 16;
uniform float metres = 1.3; // Of one double step.
varying flat vec3 skin;
varying flat vec3 under;
varying flat vec3 head;
varying flat float gone;
varying flat float zone;

vec3 unpack(float n, out float more) {
	float r = mod(n, 32.0);
	n = floor(n / 32.0);
	float g = mod(n, 32.0);
	n = floor(n / 32.0);
	float b = mod(n, 32.0);
	more = floor(n / 32.0) / 31.0;
	more *= more;
	vec3 c = vec3(r, g, b) / 31.0;
	return c * c;
}

void vertex() {
	int me = int(UV.x + 0.5);
	zone = UV.y;
	float pace = INSTANCE_CUSTOM.w;
	float far = pace * max(0.0, now - INSTANCE_CUSTOM.z);
	if (pace > 0.0) {
		float at = fract(far / metres + float(INSTANCE_ID) * 0.37) * float(frames);
		int a = int(at);
		int b = (a + 1) % frames;
		VERTEX = mix(texelFetch(walk, ivec2(me, a * 2), 0).xyz, texelFetch(walk, ivec2(me, b * 2), 0).xyz, fract(at));
		NORMAL = normalize(texelFetch(walk, ivec2(me, a * 2 + 1), 0).xyz);
		VERTEX.z += far / length(MODEL_MATRIX[2].xyz);
	} else {
		VERTEX = texelFetch(walk, ivec2(me, frames * 2), 0).xyz;
		NORMAL = normalize(texelFetch(walk, ivec2(me, frames * 2 + 1), 0).xyz);
	}
	float half_red;
	float half_rest;
	under = unpack(INSTANCE_CUSTOM.x, half_rest);
	head = unpack(INSTANCE_CUSTOM.y, half_red);
	skin = vec3(half_red, half_rest * 1.12, half_rest * 0.88);
	gone = COLOR.a > 0.0 ? 1.0 - clamp((COLOR.a - now) / 0.9, 0.0, 1.0) : 0.0;
}

void fragment() {
	if (gone > 0.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < gone) {
		discard;
	}
	vec3 tone = COLOR.rgb;
	if (zone < 0.5) {
		tone = skin;
	} else if (zone > 4.5) {
		tone = vec3(0.03, 0.02, 0.016);
	} else if (zone > 3.5) {
		tone = vec3(0.03);
	} else if (zone > 2.5) {
		tone = head;
	} else if (zone > 1.5) {
		tone = under;
	}
	ALBEDO = tone * 0.8;
	ROUGHNESS = 0.85;
}
