shader_type canvas_item;
// The wipe between screens: a diagonal slash. A dark panel leaning like the UI's buttons sweeps
// in from the left behind a cream line and two accent bands, covers the screen while the scene
// changes (a kite mark flashes in the middle), then sweeps off to the right.

// 0 = clear, 1 = covered, 2 = clear again (the wipe keeps moving right).
uniform float progress = 0.0;
uniform vec4 fill_top : source_color = vec4(0.106, 0.149, 0.220, 1.0);
uniform vec4 fill_bottom : source_color = vec4(0.067, 0.102, 0.157, 1.0);
uniform vec4 edge_color : source_color = vec4(0.937, 0.416, 0.227, 1.0);
uniform vec4 line_color : source_color = vec4(0.969, 0.925, 0.847, 1.0);
// The lean in screen pixels per pixel of height (the theme's SLANT); the edges lean "/".
uniform float slant = 0.32;
// Width of the edge bands, fraction of the screen width.
uniform float edge_width = 0.05;

float band(float e, float from, float to, float aa) {
	return smoothstep(from - aa, from + aa, e) * (1.0 - smoothstep(to - aa, to + aa, e));
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float s = slant / aspect;
	float x = UV.x + UV.y * s;
	float span = 1.0 + s + edge_width * 2.0;
	float lead = progress <= 1.0 ? progress * span : span + 1.0;
	float tail = progress <= 1.0 ? -1.0 : (progress - 1.0) * span;
	float aa = max(fwidth(x), 0.0005);
	float covered = smoothstep(x - aa, x + aa, lead) * smoothstep(tail - aa, tail + aa, x);
	// Distance in from the moving edge.
	float e = progress <= 1.0 ? lead - x : x - tail;
	float w = edge_width;
	float cream = band(e, 0.0, w * 0.08, aa);
	float accent = band(e, w * 0.08, w * 0.5, aa) + band(e, w * 0.64, w * 0.78, aa);
	vec3 fill = mix(fill_top.rgb, fill_bottom.rgb, UV.y);
	// Faint slanted stripes in the panel.
	fill += vec3(0.012) * step(0.5, fract(x * 46.0));
	// The kite mark: a diamond outline flashing in the middle while the screen is covered.
	vec2 p = (UV - vec2(0.5)) * vec2(aspect, 1.0);
	float d = abs(p.x) / 0.07 + abs(p.y) / 0.095;
	float ring = band(d, 0.82, 1.0, fwidth(d) * 1.5);
	float spar = band(abs(p.x) / 0.07, 0.0, 0.04, fwidth(p.x) * 20.0) * step(d, 1.0);
	float mark = (ring + spar * 0.8) * (1.0 - clamp(abs(progress - 1.0) * 5.0, 0.0, 1.0));
	vec3 c = fill;
	c = mix(c, edge_color.rgb, clamp(accent, 0.0, 1.0));
	c = mix(c, line_color.rgb, cream);
	c = mix(c, edge_color.rgb, clamp(mark, 0.0, 1.0) * (1.0 - clamp(accent + cream, 0.0, 1.0)));
	// The panel trails its bands a little before it turns solid.
	float body = smoothstep(w * 0.78, w * 0.95, e) * 0.92 + 0.08;
	float alpha = covered * max(body, clamp(accent + cream, 0.0, 1.0));
	COLOR = vec4(c, alpha);
}
