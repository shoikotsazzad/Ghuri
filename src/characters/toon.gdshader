// Light toon shading for characters: a soft step between the lit and the
// shaded side instead of a smooth falloff, shadows tinted cool (art direction:
// warm sun, cool shadows). Shadows cast on the character use the same shade, so
// a boy standing in a building's shadow looks like his own shaded side.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform vec4 albedo_color : source_color = vec4(1.0);
// Painted cloth folds on the second UV set (a grey multiplier, see
// tools/blender/paint_outfits.py): fold_gain brings its neutral grey back to 1.
uniform sampler2D fold_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float fold_gain : hint_range(0.5, 2.0) = 1.0;
// Width of the soft step between lit and shaded.
uniform float band_softness : hint_range(0.01, 0.6) = 0.14;
// Where the step sits: above 0 shades more of the body.
uniform float band_offset : hint_range(-0.5, 0.5) = 0.05;
// Brightness and tint of the shaded side (direct light only; ambient adds on top).
uniform float shade_floor : hint_range(0.0, 1.0) = 0.28;
uniform vec3 shade_tint : source_color = vec3(0.8, 0.76, 0.92);
// Thin bright rim on the lit side, facing away from the camera.
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	vec4 c = albedo_color;
	if (use_texture) {
		c *= texture(albedo_texture, UV);
	}
	c.rgb *= texture(fold_texture, UV2).rgb * fold_gain;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(band_offset - band_softness, band_offset + band_softness, ndl) * ATTENUATION;
	vec3 tone = mix(shade_tint * shade_floor, vec3(1.0), lit);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * lit * rim_strength;
	SPECULAR_LIGHT += rim * LIGHT_COLOR / PI;
}
