// Cheap wind sway shared by plant shaders (foliage, bark, grass).
// wind_sway is a global shader value set by the Wind node every frame:
//   xy = horizontal direction the wind blows toward (world x, z), z = strength 0..1,
//   w = gust 0..1.
global uniform vec4 wind_sway;

// How far the top of the plant leans with the wind at full strength, m.
uniform float sway_amount = 0.25;
// Height of the plant, m: sway grows with (height above the base / plant_height)^2.
uniform float plant_height = 8.0;
// Extra lean in a gust, m at the top (grass and bushes bend hard; trees hardly). The gust
// runs across the ground in waves along the wind.
uniform float gust_lean = 0.0;

// Offset (model space) for a vertex at model-space height `y`.
vec3 sway_offset(mat4 model, float y, float time) {
	vec3 origin = model[3].xyz;
	float h = clamp(y / max(plant_height, 0.1), 0.0, 1.5);
	float phase = origin.x * 0.37 + origin.z * 0.23;
	float s = 0.55 + 0.3 * sin(time * 0.9 + phase) + 0.15 * sin(time * 2.3 + phase * 1.7) + wind_sway.w * 0.35;
	vec3 dir_world = vec3(wind_sway.x, 0.0, wind_sway.y);
	mat3 m = mat3(model);
	// Inverse of a rotation with uniform scale: transpose divided by scale squared.
	vec3 dir_model = transpose(m) * dir_world / max(dot(m[0], m[0]), 1e-4);
	float wave = 0.55 + 0.45 * sin(dot(origin.xz, wind_sway.xy) * 0.35 - time * 2.4);
	float lean = sway_amount * wind_sway.z * s + gust_lean * wind_sway.w * wave;
	return dir_model * lean * h * h;
}
