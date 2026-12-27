#[compute]
#version 450
// What a camera adds: things that move fast are drawn out along their way, and the film has a fine grain.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict image2D picture;
layout(set = 0, binding = 1) uniform sampler2D before;
layout(set = 0, binding = 2) uniform sampler2D moved;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float blur;   // Share of the way of one frame that is drawn out.
	float grain;
	float time;
	float most;   // Longest streak, as a share of the height.
	float step_;  // 0: keep a copy, 1: draw.
	float pad;
} p;

float dice(vec2 at) {
	vec3 q = fract(vec3(at.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 own = textureLod(before, uv, 0.0);
	vec3 sum = own.rgb;
	if (p.blur > 0.0) {
		vec2 way = textureLod(moved, uv, 0.0).xy * p.blur;
		vec2 wide = way * vec2(p.size.x / p.size.y, 1.0);
		float far = length(wide);
		if (far > p.most) way *= p.most / far;
		if (far * p.size.y > 1.0) {
			float shift = dice(vec2(px) + p.time * 61.0) - 0.5;
			float all = 1.0;
			for (int i = 0; i < 8; i++) {
				vec2 at = uv + way * ((float(i) + 0.5 + shift) / 8.0 - 0.5);
				if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) continue;
				// What stands still in the picture (the car one drives, a person one follows) does not smear into what rushes by.
				float also = clamp(length(textureLod(moved, at, 0.0).xy * p.blur) / max(length(way), 1e-6), 0.0, 1.0);
				sum += textureLod(before, at, 0.0).rgb * also;
				all += also;
			}
			sum /= all;
		}
	}
	if (p.grain > 0.0) {
		float light = dot(sum, vec3(0.3, 0.6, 0.1));
		float n = dice(vec2(px) + fract(p.time * 7.13) * 911.0) + dice(vec2(px) * 1.7 + fract(p.time * 3.7) * 577.0) - 1.0;
		sum *= 1.0 + n * p.grain * mix(1.6, 0.7, smoothstep(0.02, 0.6, light));  // It shows most in the dark parts.
	}
	imageStore(picture, px, vec4(sum, own.a));
}
