shader_type spatial;
// Paint on the road, worn through where tyres run, with the tar showing. Tar patches and cracks use it too.
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform int part = 0;
uniform float reach = 38.0;
global uniform float wet;
varying flat float kind;
varying vec3 tint;
varying vec3 world;

void vertex() {
	kind = floor(COLOR.a * 255.0 / 16.0);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (part > 0) {
		float off = distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
		if ((off < reach) != (part == 1)) VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 s = texture(skins, vec3(world.xz / 1.7, 8.0));
	float big = texture(patches, world.xz * 0.09).r;
	float fine = texture(patches, world.xz * 2.7 + 0.3).r;
	vec3 up = vec3(0.0, 1.0, 0.0);
	float near = 1.0 - smoothstep(18.0, 45.0, -VERTEX.z);
	if (kind > 10.5) {
		// The hollows between the stones keep their paint longest away, the tops lose it first.
		float left = 0.56 + (big - 0.5) * 0.9 + (fine - 0.5) * 0.75 + (0.5 - s.r) * 1.1 * near;
		if (left < 0.30) discard;
		// The rim runs out softly into the tar, wider the farther away: a hard one shimmers when one walks.
		float rim = smoothstep(0.30, 0.36 + min(fwidth(left) * 1.5, 0.25), left);
		vec3 paint = tint * (0.62 + 0.45 * smoothstep(0.3, 0.75, left)) * (0.85 + 0.3 * s.r);
		ALBEDO = mix(vec3(0.082, 0.082, 0.086) * (s.r * s.r * 2.2 + 0.4), paint, rim);
		ROUGHNESS = 0.62;
	} else {
		ALBEDO = tint * (s.r * s.r * 2.2 + 0.4) * (0.85 + 0.3 * big);
		ROUGHNESS = mix(0.8, 0.42, smoothstep(0.05, 0.02, tint.r));
	}
	ALBEDO *= 1.0 - 0.3 * wet;
	ROUGHNESS = mix(ROUGHNESS, 0.25, wet * 0.8);
	vec2 slope = (s.gb - 0.5) * 1.4 * near;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + vec3(slope.x, 0.0, slope.y)), 0.0)).xyz);
}
