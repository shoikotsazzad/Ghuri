// Soft dark ring used for fake contact shadows (see contact_shadow.gd).
// Vertex alpha carries the falloff; it is eased so the edge fades smoothly.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 shadow_color : source_color = vec3(0.231, 0.188, 0.212);
uniform float strength = 0.5;

void fragment() {
	float a = clamp(COLOR.a, 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	ALBEDO = shadow_color;
	ALPHA = a * strength;
}
