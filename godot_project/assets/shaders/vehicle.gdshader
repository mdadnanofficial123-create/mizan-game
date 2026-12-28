shader_type spatial;
render_mode cull_disabled;
// Every solid part of a vehicle. The colour comes from the corners of the mesh, and its alpha says what the part is made of,
// in the order of KINDS in tools/blender/vehicles.py.
uniform vec3 paint : source_color = vec3(0.3, 0.4, 0.5);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.25;
// The lamps of this one vehicle, see Car.lamps(). x: the headlights, -1 by themselves after dark, 0 off, 1 on. y and z: indicators on
// the left and right, 0 dark, 1 lit, from 2 on they blink by themselves. w: the brakes.
instance uniform vec4 lamps = vec4(-1.0, 0.0, 0.0, 0.0);
instance uniform float amber_from = 0.5;  // How far from the middle the indicators begin; amber parts nearer to it are rails and springs.
varying flat float kind;
varying flat float flash;
varying vec3 tint;
varying vec3 at;
const float ROUGH[11] = float[](0.28, 0.6, 0.16, 0.05, 0.08, 0.12, 0.88, 0.92, 0.15, 0.06, 0.4);
const float METAL[11] = float[](0.0, 0.0, 0.95, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8);

void vertex() {
	kind = floor(COLOR.a * 255.0 / 16.0);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	at = VERTEX;
	flash = VERTEX.x > 0.0 ? lamps.y : lamps.z;
	flash = flash < 2.0 ? flash : step(fract(TIME * 1.4 + flash), 0.53);
	flash *= step(amber_from, abs(VERTEX.x)) * step(VERTEX.y, 1.1);
}

void fragment() {
	int k = clamp(int(kind + 0.5), 0, 10);
	ALBEDO = k == 0 ? tint * paint : tint;
	ROUGHNESS = ROUGH[k];
	METALLIC = METAL[k];
	if (k == 0) {
		// Deep lacquer over fine metal flakes, darker where one looks straight at it.
		float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO *= mix(0.72, 1.0, edge);
		METALLIC = 0.35;
		ROUGHNESS = 0.34;
		CLEARCOAT = 1.0;
		CLEARCOAT_ROUGHNESS = 0.04;
		float bent = clamp((1.0 - min(tint.r, min(tint.g, tint.b))) * 2.2, 0.0, 1.0);  // Folded metal, see _bent in wreck.gd.
		CLEARCOAT = 1.0 - 0.92 * bent;
		ROUGHNESS = mix(0.34, 0.68, bent);
		METALLIC = mix(0.35, 0.1, bent);
	}
	// Smooth parts mirror the street below and the houses around, not only the sky: the dark band that real paint shows.
	if (k == 0 || k == 2 || k == 3 || k == 9) {
		vec3 way = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float roofs = 0.10 + 0.05 * sin(atan(way.x, way.z) * 9.0) + 0.04 * sin(atan(way.x, way.z) * 23.0);
		AO = mix(0.38, 1.0, smoothstep(roofs - 0.05, roofs + 0.05, way.y));
		AO_LIGHT_AFFECT = 0.0;
	}
	// Dust from the road, low on the body.
	float dust = dirt * smoothstep(0.75, 0.1, at.y + 0.06 * sin(at.z * 9.0 + sin(at.z * 23.0))) * step(float(k), 2.5);
	ALBEDO = mix(ALBEDO, vec3(0.24, 0.20, 0.155), dust * 0.6);
	ROUGHNESS = mix(ROUGHNESS, 0.9, dust);
	float on = lamps.x < 0.0 ? night : lamps.x;
	if (k == 4) EMISSION = tint * mix(0.06, 3.2, on);
	if (k == 5) EMISSION = tint * (mix(0.05, 1.8, on) + 4.0 * lamps.w);
	if (k == 8) EMISSION = vec3(1.0, 0.30, 0.0) * 2.8 * flash;
	if (!FRONT_FACING) {
		ALBEDO *= 0.35;
		EMISSION = vec3(0.0);
		CLEARCOAT = 0.0;
		METALLIC = 0.0;
	}
}
