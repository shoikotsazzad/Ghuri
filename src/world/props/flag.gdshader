shader_type spatial;
// A cloth flag on a pole, moved in the vertex shader only (no physics). It turns to the live
// wind's heading (wind_sway.xy), droops when the wind is light, stretches out when it is
// strong (wind_sway.z) and flutters harder in a gust (wind_sway.w). The mesh is a flat grid:
// x from 0 (at the pole) to flag_length, y from 0 (top) down to -flag_height.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

#include "res://src/world/cloud_shadow.gdshaderinc"

global uniform vec4 wind_sway;

uniform float flag_length = 1.2;
uniform float flag_height = 0.72;
// The field and the disc (a disc of radius 0 makes a plain flag).
uniform vec3 field_color : source_color = vec3(0.3, 0.43, 0.35);
uniform vec3 disc_color : source_color = vec3(0.68, 0.29, 0.24);
uniform vec2 disc_center = vec2(0.45, 0.5);
uniform float disc_radius = 0.2;
// Droop from horizontal in no wind and in full wind, radians.
uniform float droop_calm = 1.2;
uniform float droop_full = 0.12;
// Flutter: side swing as a fraction of the length, waves along the cloth, speed.
uniform float flutter = 1.0;
uniform float waves = 2.2;

varying vec3 v_world;
varying float v_fold;

void vertex() {
	float u = VERTEX.x / flag_length;  // 0 at the pole, 1 at the free end
	float y = VERTEX.y;
	// The wind's heading in the flag's own space (rotation only, so the transpose inverts it).
	vec3 wd = transpose(mat3(MODEL_MATRIX)) * vec3(wind_sway.x, 0.0, wind_sway.y);
	wd.y = 0.0;
	wd = length(wd) > 0.001 ? normalize(wd) : vec3(1.0, 0.0, 0.0);
	vec3 side = vec3(-wd.z, 0.0, wd.x);
	float s = clamp(wind_sway.z, 0.0, 1.0);
	float g = clamp(wind_sway.w, 0.0, 1.0);
	float phase = dot(NODE_POSITION_WORLD.xz, vec2(0.37, 0.61));
	float d = mix(droop_calm, droop_full, smoothstep(0.05, 0.85, s));
	// Out along the wind, sagging down by the droop.
	float along = VERTEX.x * cos(d);
	float down = VERTEX.x * sin(d);
	// Waves run from the pole to the free end, faster and bigger in strong wind and gusts.
	float k = waves * 6.2832;
	float speed = mix(3.5, 10.0, s) + 3.0 * g;
	float arg = u * k - TIME * speed + phase + y * 1.3;
	float amp = flag_length * flutter * (0.03 + 0.09 * s + 0.07 * g) * u;
	float wave = sin(arg);
	float swing = amp * wave;
	VERTEX = wd * along + side * swing + vec3(0.0, y - down + amp * 0.25 * cos(arg * 0.7), 0.0);
	// Normal from the slope of the swing along the cloth.
	float slope = flag_length * flutter * (0.03 + 0.09 * s + 0.07 * g) * (wave + u * k * cos(arg)) / flag_length;
	NORMAL = normalize(side - wd * slope);
	v_fold = cos(arg);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = (UV - disc_center) * vec2(flag_length, flag_height);
	float r = disc_radius * flag_length;
	float edge = fwidth(length(p)) + 0.002;
	float disc = 1.0 - smoothstep(r - edge, r + edge, length(p));
	vec3 col = mix(field_color, disc_color, disc);
	// Folds catch and lose the light a little.
	col *= 0.86 + 0.14 * (0.5 + 0.5 * v_fold);
	ALBEDO = col * cloud_light(v_world);
	ROUGHNESS = 1.0;
	// Thin cloth: light through from behind.
	BACKLIGHT = vec3(0.25) * col;
}
