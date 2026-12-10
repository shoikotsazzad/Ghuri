shader_type spatial;
// Overlay for menu kites (KitePreview): shades the flat paper as if the sail billowed,
// lit from the upper left, with a crease down the spine and along the bow, darker edges and a
// faint paper grain. Multiplies what is under it, so the kite's own colours stay.
render_mode blend_mul, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float half_width = 0.75;
uniform float half_height = 0.78;
uniform vec3 light_dir = vec3(-0.45, 0.6, 0.65);
uniform float strength = 1.0;

varying vec3 local_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float u = local_pos.x / half_width;
	float v = (local_pos.y - 0.02 * half_height) / half_height;
	// The sail cups backwards: the surface faces inwards towards its middle.
	vec3 n = normalize(vec3(u * 0.55, v * 0.45, 1.0));
	float lit = clamp(dot(n, normalize(light_dir)), 0.0, 1.0);
	float shade = 0.7 + 0.3 * lit;
	// Spine crease and bow crease.
	float spine = 1.0 - smoothstep(0.0, 0.035, abs(u)) * 1.0;
	float bow_y = 0.46 - 0.44 * u * u;
	float bow = 1.0 - smoothstep(0.0, 0.05, abs(v - bow_y));
	shade *= 1.0 - 0.1 * spine - 0.07 * bow;
	// Darker towards the edges of the diamond.
	float edge = abs(u) + abs(v) * 0.92;
	shade *= 1.0 - 0.16 * smoothstep(0.62, 1.0, edge);
	// Paper grain.
	vec2 g = floor(local_pos.xy * 260.0);
	shade *= 0.97 + 0.03 * hash(g);
	ALBEDO = vec3(mix(1.0, shade, strength));
}
