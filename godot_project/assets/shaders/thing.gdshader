shader_type spatial;
render_mode cull_disabled;
// Things that are carried, thrown and kicked. As surface.gdshader, but the texture belongs to the thing and moves with it.
// The alpha of a corner is (texture * 12 + slot) / 255: slot 1 has the colour that the game gave (things.gd), slot 2 is wood with the grain lying across.
uniform sampler2DArray skins : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres[16];
uniform float rough = 0.6;
uniform float fine = 2.6; // Small things have a smaller grain.
varying vec3 at;
varying vec3 way;
varying flat float code;
varying vec3 tint;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	code = floor(COLOR.a * 255.0 + 0.5);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
}

void fragment() {
	int k = int(floor(code / 12.0 + 0.01)) - 1;
	bool across = mod(code, 12.0) > 1.5;
	ALBEDO = tint;
	ROUGHNESS = rough;
	if (k == 6) METALLIC = 0.85;
	if (k >= 0) {
		vec3 n = normalize(way);
		vec3 a = abs(n);
		vec3 t = a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 b = vec3(0.0, 1.0, 0.0);
		if (a.y > 0.7) { t = vec3(1.0, 0.0, 0.0); b = vec3(0.0, 0.0, 1.0); }
		if (k == 3 && !across) { vec3 q = t; t = b; b = q; }
		vec4 s = texture(skins, vec3(vec2(dot(at, t), dot(at, b)) * fine / metres[k], float(k)));
		ALBEDO = tint * (s.r * s.r * 2.6 + 0.35);
		ROUGHNESS = clamp(s.a * (0.4 + 0.667 * rough), 0.05, 1.0);
		vec2 slope = (s.gb - 0.5) * 1.4;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * (n + t * slope.x + b * slope.y)), 0.0)).xyz);
		if (!FRONT_FACING) NORMAL = -NORMAL;
	}
}
