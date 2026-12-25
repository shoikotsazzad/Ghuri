shader_type spatial;
render_mode cull_disabled;

// A kite in one vertex-coloured surface (KiteModel): the paper, the bamboo, the thread and the
// tail. COLOR.a says how much a part glows when the sun shines through it (paper 1, bamboo and
// thread 0). UV.x is how far down a tail part the vertex is, metres (0 on the sail: no
// flutter), and UV.y that strand's own flutter phase.

global uniform vec4 wind_sway;

uniform float glow = 0.7;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
uniform float flutter = 0.12;
uniform float flutter_speed = 7.0;
uniform float flutter_waves = 2.4;
uniform float phase = 0.0;
// How far a tail trails behind the sail per metre down it (TailSettings.trail_back), and how
// much it lies flat instead (1: the kite is lying on the ground, the tail along the floor).
uniform float trail_back = 0.25;
uniform float lie_flat : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float d = UV.x;
	if (d > 0.0) {
		VERTEX.z += (trail_back * d + 0.004) * lie_flat;
		// Tails swing more along their length (up to a metre or so) and more in a gust.
		float reach = min(d, 1.2) * flutter * (0.75 + 0.5 * wind_sway.w) * (1.0 - 0.8 * lie_flat);
		float p = phase + UV.y;
		VERTEX.x += sin(TIME * flutter_speed - d * flutter_waves + p) * reach;
		VERTEX.z += sin(TIME * flutter_speed * 0.77 - d * flutter_waves * 0.8 + p * 1.7) * reach * 0.6 * (1.0 - lie_flat);
	}
	// Vertex colours are sRGB, as StandardMaterial3D's vertex_color_is_srgb takes them.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)),
			COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	// Thin paper glows a little when backlit by the sky.
	EMISSION = COLOR.rgb * glow * COLOR.a;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.2;
}
