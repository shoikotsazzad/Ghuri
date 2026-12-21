// The strings of a festival's far kites (festival_sky.gd). The top follows its kite.
shader_type spatial;
render_mode unshaded, world_vertex_coords, shadows_disabled, fog_disabled;

#include "festival_bob.gdshaderinc"

uniform vec3 side = vec3(1.0, 0.0, 0.0);
uniform vec4 string_color : source_color = vec4(0.95, 0.92, 0.86, 0.3);

void vertex() {
	vec2 bob = festival_bob(INSTANCE_CUSTOM, TIME) * UV.y;
	VERTEX += side * bob.x + vec3(0.0, bob.y, 0.0);
}

void fragment() {
	ALBEDO = string_color.rgb;
	ALPHA = string_color.a;
}
