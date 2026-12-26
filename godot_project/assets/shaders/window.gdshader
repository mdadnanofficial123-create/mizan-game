shader_type spatial;
// A window pane. Each has its own random number: by day it varies the glass, by night it decides
// whether somebody is home.
uniform vec3 glass : source_color = vec3(0.3, 0.42, 0.5);
uniform float night : hint_range(0.0, 1.0) = 0.0;
varying flat float mine;

void vertex() {
	mine = INSTANCE_CUSTOM.x;
}

void fragment() {
	float other = fract(mine * 37.7);
	ALBEDO = glass * (0.8 + 0.45 * other);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	float home = step(mine, 0.4) * smoothstep(mine, mine + 0.35, night);
	vec3 lamp = mix(vec3(1.0, 0.58, 0.24), vec3(1.0, 0.78, 0.5), step(0.7, other));
	EMISSION = lamp * home * (0.3 + 0.4 * other);
}
