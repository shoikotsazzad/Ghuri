// Light toon shading for characters: a soft step between the lit and the
// shaded side instead of a smooth falloff, shadows tinted cool (art direction:
// warm sun, cool shadows). Shadows cast on the character use the same shade, so
// a boy standing in a building's shadow looks like his own shaded side.
// Bare skin uses its own settings (CharacterModel): a softer step, a warm shade, a
// reddish band where the light turns (light scattering under the skin), no rim and
// almost no shine.
shader_type spatial;

#include "res://src/world/cloud_shadow.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
// Multiply in the vertex colours (meshes built in code with a colour per part, like the
// chase bike). Used raw: the Compatibility renderer doesn't convert them.
uniform bool use_vertex_color = false;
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
// A warm band along the edge between lit and shaded, and how strong it is (0: none).
uniform vec3 terminator_color : source_color = vec3(0.85, 0.36, 0.26);
uniform float terminator_strength : hint_range(0.0, 1.0) = 0.0;
// Shine of the ambient and sky reflections (Godot's SPECULAR; 0.5 is its default).
uniform float specular_amount : hint_range(0.0, 1.0) = 0.5;
// Colour saturation of the albedo (1: as painted; skin uses a little less).
uniform float saturation : hint_range(0.0, 1.5) = 1.0;
// Faces: the lines each expression brings (tools/blender/paint_outfits.py face_lines_*:
// red happy, green focused, blue sad; white where nothing changes), faded in by the
// expression's weight (CharacterModel), and the colour of a full-strength line.
uniform bool use_lines = false;
uniform sampler2D lines_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 expression_lines = vec3(0.0);
uniform vec3 line_tint : source_color = vec3(0.5, 0.38, 0.36);
// The grin in the lines texture's alpha (red there: teeth 1, the inside of the mouth 0),
// shown with the happy weight.
uniform vec3 grin_teeth : source_color = vec3(0.8, 0.76, 0.68);
uniform vec3 grin_mouth : source_color = vec3(0.2, 0.08, 0.08);

varying float v_cloud;

void vertex() {
	v_cloud = cloud_light_vertex((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 c = albedo_color;
	if (use_texture) {
		c *= texture(albedo_texture, UV);
	}
	if (use_vertex_color) {
		c.rgb *= COLOR.rgb;
	}
	c.rgb *= texture(fold_texture, UV2).rgb * fold_gain;
	if (use_lines) {
		vec4 lines = texture(lines_texture, UV);
		vec3 depth = (vec3(1.0) - lines.rgb) * expression_lines;
		depth.r *= 1.0 - lines.a;  // inside the grin red is the grin's own
		float keep = (1.0 - depth.r) * (1.0 - depth.g) * (1.0 - depth.b);
		c.rgb *= mix(line_tint, vec3(1.0), keep);
		c.rgb = mix(c.rgb, mix(grin_mouth, grin_teeth, lines.r), lines.a * expression_lines.x);
	}
	float luma = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
	// Cloud shadows: half as dark as on the ground (people are lit round from the sky too).
	ALBEDO = mix(vec3(luma), c.rgb, saturation) * mix(1.0, v_cloud, 0.6);
	ROUGHNESS = 0.9;
	SPECULAR = specular_amount;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(band_offset - band_softness, band_offset + band_softness, ndl) * ATTENUATION;
	vec3 tone = mix(shade_tint * shade_floor, vec3(1.0), lit);
	tone += terminator_color * (1.0 - abs(lit * 2.0 - 1.0)) * terminator_strength;
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0) * lit * rim_strength;
	SPECULAR_LIGHT += rim * LIGHT_COLOR / PI;
}
