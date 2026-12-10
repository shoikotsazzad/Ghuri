shader_type canvas_item;
// The wipe between screens: a slanted panel slides across from the left with an accent
// stripe on its edge, covers the screen while the scene changes, then slides off to the right.

// 0 = clear, 1 = covered, 2 = clear again (the wipe keeps moving right).
uniform float progress = 0.0;
uniform vec4 fill_top : source_color = vec4(0.106, 0.149, 0.220, 1.0);
uniform vec4 fill_bottom : source_color = vec4(0.067, 0.102, 0.157, 1.0);
uniform vec4 edge_color : source_color = vec4(0.937, 0.416, 0.227, 1.0);
uniform float slant = 0.3;
uniform float edge_width = 0.03;

void fragment() {
	float x = UV.x + (1.0 - UV.y) * slant;
	float span = 1.0 + slant + edge_width * 2.0;
	float lead = progress <= 1.0 ? progress * span : span + 1.0;
	float tail = progress <= 1.0 ? -1.0 : (progress - 1.0) * span;
	float aa = max(fwidth(x), 0.0005);
	float covered = smoothstep(x - aa, x + aa, lead) * smoothstep(tail - aa, tail + aa, x);
	float e = progress <= 1.0 ? lead - x : x - tail;
	float stripe = 1.0 - smoothstep(edge_width * 0.55, edge_width * 0.55 + aa * 2.0, e);
	float thin = 1.0 - smoothstep(edge_width * 0.85, edge_width * 0.85 + aa * 2.0, e);
	vec3 fill = mix(fill_top.rgb, fill_bottom.rgb, UV.y);
	vec3 c = mix(fill, edge_color.rgb, stripe);
	c = mix(c, vec3(0.97, 0.93, 0.85), (thin - stripe) * 0.9);
	COLOR = vec4(c, covered);
}
