shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;  // Half of them lie there mirrored, see `worn` in street_kit.gd.
// Cracks in the road, from a picture drawn by tools/textures/cracks.py. Red: how deep. Green: tar poured over it. Blue: crumbs.
uniform sampler2D cracks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patches : filter_linear_mipmap, repeat_enable;
uniform int part = 0;
uniform float reach = 38.0;
global uniform float wet;
varying vec3 world;
varying vec3 along;
varying vec3 across;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	across = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (part > 0) {
		float off = distance((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, CAMERA_POSITION_WORLD);
		if ((off < reach) != (part == 1)) v = vec4(0.0);
	}
	v.xyz *= 0.995;  // A little closer to the eye, so that it never sinks into the road.
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 px = 1.0 / vec2(textureSize(cracks, 0));
	vec3 c = texture(cracks, UV).rgb;
	float big = texture(patches, world.xz * 0.21).r;
	float fine = texture(patches, world.xz * 3.1).r;
	// The rim falls away towards the crack, so one side of it catches the light and the other one lies in the shade.
	float l = texture(cracks, UV - vec2(px.x * 2.0, 0.0)).r - texture(cracks, UV + vec2(px.x * 2.0, 0.0)).r;
	float u = texture(cracks, UV - vec2(0.0, px.y * 2.0)).r - texture(cracks, UV + vec2(0.0, px.y * 2.0)).r;
	float tar = smoothstep(0.25, 0.6, c.g);
	float deep = smoothstep(0.03, 0.70, c.r) * (1.0 - tar * 0.8);
	float rim = clamp((abs(l) + abs(u)) * 1.2, 0.0, 1.0) * (1.0 - tar);
	float crumbs = c.b * smoothstep(0.35, 0.65, fine) * (1.0 - tar);
	vec3 col = mix(vec3(0.17, 0.16, 0.145), mix(vec3(0.030, 0.027, 0.023), vec3(0.009, 0.009, 0.009), smoothstep(0.3, 0.7, fine)), max(deep, 0.0));  // Dust and grit lie in it.
	col = mix(col, vec3(0.012, 0.012, 0.014) * (0.7 + 0.6 * big), tar);
	ALBEDO = col * (1.0 - 0.35 * wet);
	ROUGHNESS = mix(mix(0.95, 0.42 + 0.25 * fine, tar), 0.12, wet * max(deep, 0.6));
	SPECULAR = mix(0.12, 0.45, tar);
	AO = 1.0 - deep * 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(0.0, 1.0, 0.0) - (along * l + across * u) * 1.4 + (across + along) * (fine - 0.5) * 0.25 * tar), 0.0)).xyz);
	ALPHA = clamp(max(max(deep * 0.95, tar * (0.86 + 0.14 * big)), max(rim * 0.45, crumbs * 0.5)), 0.0, 1.0);
}
