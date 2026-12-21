// A festival's far kites, all in one draw call (festival_sky.gd): paper colours from a palette,
// a slow bob and a little roll in the wind.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "festival_bob.gdshaderinc"

// Sets of three: body, top, tail (linear colour).
uniform vec3 palette[24];
uniform vec3 edge_color : source_color = vec3(0.23, 0.19, 0.21);

// The haze they fade into. The scene's own fog would swallow them on a winter afternoon, so
// they get a lighter share of it.
uniform vec3 haze_color : source_color = vec3(0.9, 0.77, 0.61);
uniform float haze = 0.3;

varying flat vec3 paper;

void vertex() {
	vec2 bob = festival_bob(INSTANCE_CUSTOM, TIME);
	float roll = 0.35 * sin(TIME * 0.9 + INSTANCE_CUSTOM.x * 40.0);
	VERTEX.xy = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * VERTEX.xy;
	VERTEX.xy += bob / INSTANCE_CUSTOM.z;
	int part = int(UV.x + 0.5);
	paper = part == 3 ? edge_color : palette[int(INSTANCE_CUSTOM.y + 0.5) * 3 + part];
}

void fragment() {
	ALBEDO = mix(paper, haze_color, haze);
}
