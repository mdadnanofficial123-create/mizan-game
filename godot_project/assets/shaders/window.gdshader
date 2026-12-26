shader_type spatial;
// A window pane with a room behind it. Each has its own random number: it decides the curtains, the colour of the
// room, and by night whether somebody is home. The room is only calculated, there is nothing behind the glass.
uniform float night : hint_range(0.0, 1.0) = 0.0;
varying flat float mine;
varying vec3 at;
varying vec3 eye;

void vertex() {
	mine = INSTANCE_CUSTOM.x;
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float rnd(float n) {
	return fract(sin(mine * 91.7 + n * 37.3) * 43758.5);
}

void fragment() {
	vec3 ray = normalize(at - eye);
	ray.z = min(ray.z, -0.02);
	// Where the look meets the walls of a room 2.6 m wide and high, and 3.2 m deep.
	vec3 lo = vec3(-1.3, -1.35, -3.2);
	vec3 hi = vec3(1.3, 1.25, 0.0);
	vec3 safe = ray + vec3(equal(ray, vec3(0.0))) * 1e-5;
	vec3 t = max((lo - at) / safe, (hi - at) / safe);
	float d = min(t.x, min(t.y, t.z));
	vec3 p = at + ray * d;
	vec3 paint = mix(vec3(0.62, 0.55, 0.44), mix(vec3(0.42, 0.5, 0.5), vec3(0.6, 0.45, 0.36), rnd(1.0)), rnd(2.0));
	vec3 room = paint * 0.8;
	if (d == t.y) {
		room = ray.y > 0.0 ? vec3(0.72) : vec3(0.22, 0.14, 0.09);
	} else if (d == t.z) {
		room = paint;
		vec2 q = p.xy - vec2(rnd(3.0) - 0.5, 0.25);
		if (max(abs(q.x) * 0.8, abs(q.y)) < 0.32) room = mix(vec3(0.12, 0.2, 0.26), vec3(0.45, 0.25, 0.12), rnd(4.0));
		if (p.y < -0.55 && abs(p.x + 0.3) < 0.8) room = mix(vec3(0.2, 0.1, 0.07), vec3(0.1, 0.16, 0.2), rnd(5.0));
	}
	float deep = clamp(-p.z / 3.2, 0.0, 1.0);
	float daylight = mix(0.17, 0.03, deep);
	// Curtains just behind the glass.
	vec3 c = at + ray * (0.12 / -ray.z);
	float open = mix(0.02, 0.62, rnd(6.0));
	float drawn = step(rnd(7.0), 0.78);
	float away = fwidth(at.x) + 0.002;
	float cloth = drawn * smoothstep(open - away, open + away, abs(c.x)) * step(abs(c.x), 0.75);
	// Far away the folds are finer than a dot of the screen: there they melt into one tone, or they would flicker.
	float fine = 1.0 - smoothstep(0.6, 2.2, fwidth(at.x) * 58.0);
	float folds = 0.72 + 0.28 * fine * sin(c.x * 58.0 + sin(c.y * 2.0 + mine * 20.0));
	vec3 fabric = mix(vec3(0.78, 0.74, 0.66), mix(vec3(0.55, 0.22, 0.2), vec3(0.25, 0.4, 0.42), rnd(8.0)), step(0.6, rnd(9.0)));
	vec3 seen = mix(room * daylight, fabric * folds * 0.24, cloth);
	float home = step(mine, 0.4) * smoothstep(mine, mine + 0.35, night);
	vec3 lamp = mix(vec3(1.0, 0.58, 0.24), vec3(1.0, 0.78, 0.5), step(0.7, rnd(10.0)));
	vec3 lit = mix(room * (1.25 - 0.5 * deep), fabric * folds * 0.55, cloth) * lamp;
	float face = clamp(-ray.z, 0.0, 1.0);
	float mirror = 0.06 + 0.75 * pow(1.0 - face, 3.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.75;
	ROUGHNESS = 0.05;
	METALLIC = 0.0;
	EMISSION = seen * (1.0 - night) * (1.0 - mirror) + lit * home * (0.75 + 0.5 * rnd(11.0));
	// The sky in the glass. Clouds pass over it with the place on the wall.
	EMISSION += mix(vec3(0.42, 0.55, 0.68), vec3(0.75, 0.83, 0.9), clamp(at.y * 0.4 + 0.5 + rnd(12.0) * 0.2, 0.0, 1.0)) * mirror * (1.0 - night) * 0.45;
	// The frame, for when the real one is too far away to be drawn.
	float rim = max(abs(at.x) / 0.7, abs(at.y) / 0.75);
	float soft = max(fwidth(rim), 0.001);
	float edge = smoothstep(0.945 - soft, 0.945 + soft, rim);
	ALBEDO = vec3(0.45, 0.45, 0.44) * edge;
	EMISSION *= 1.0 - edge;
	ROUGHNESS = mix(0.05, 0.7, edge);
}
