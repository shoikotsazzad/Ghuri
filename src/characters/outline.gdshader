// Inverted-hull outline: the mesh drawn again, pushed out along its normals,
// back faces only, in one flat dark colour. Used as the next pass of the toon
// material. The width grows a little with distance so far figures keep it.
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.231, 0.188, 0.212, 1.0);
// Width up close, m, and how much it grows per metre of distance.
uniform float width = 0.006;
uniform float width_per_metre = 0.0005;
uniform float max_width = 0.03;

void vertex() {
	float dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	VERTEX += NORMAL * min(width + width_per_metre * max(dist, 0.0), max_width);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
