shader_type canvas_item;
// Gradient fill for TitleText: top colour to bottom colour down the letters, with a bright
// slanted glint that can sweep across.

uniform vec4 top_color : source_color = vec4(1.0, 0.96, 0.89, 1.0);
uniform vec4 bottom_color : source_color = vec4(1.0, 0.84, 0.54, 1.0);
uniform float y_top = 0.0;
uniform float y_bottom = 100.0;
// Glint centre, local x in pixels (far off-screen = no glint).
uniform float glint = -10000.0;
uniform float glint_width = 40.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float a = texture(TEXTURE, UV).a * COLOR.a;
	float t = clamp((local_pos.y - y_top) / (y_bottom - y_top), 0.0, 1.0);
	vec3 c = mix(top_color.rgb, bottom_color.rgb, t);
	float d = abs(local_pos.x - glint - (y_bottom - local_pos.y) * 0.45);
	c = mix(c, vec3(1.0), 0.7 * (1.0 - smoothstep(0.0, glint_width, d)));
	COLOR = vec4(c, a);
}
