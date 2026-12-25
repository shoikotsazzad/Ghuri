// Alpha-cutout leaf cards for trees, palms and bamboo (TreeProp).
// Vertex colour: r = 1 on leaves (flutter), g = random phase per card,
// b = baked ambient occlusion (dark inside the canopy, light outside).
// Normals are baked pointing out of the canopy, so the clump shades as one soft mass.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

#include "res://src/world/props/sway.gdshaderinc"
#include "res://src/world/cloud_shadow.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
// Palette colour the painted leaves are multiplied by.
uniform vec3 tint : source_color = vec3(0.4, 0.43, 0.2);
// Gain on the tint (the texture is painted light).
uniform float tint_gain = 1.8;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
// Leaf flutter along the card normal at full wind, m.
uniform float flutter = 0.05;
// Darkest the inside of the canopy gets, 0..1.
uniform float ao_floor : hint_range(0.0, 1.0) = 0.38;
// Light shining through leaves seen against the sun.
uniform float translucency : hint_range(0.0, 1.0) = 0.3;
// Colour saturation of the leaves (the art direction keeps everything but kites muted).
uniform float saturation : hint_range(0.0, 2.0) = 0.8;
// Keep the baked normal on back faces too (Godot flips it), for cards whose
// normals point up, like grass tufts lit as part of the ground.
uniform bool same_normal_both_sides = false;

varying float v_ao;
varying float v_cloud;

void vertex() {
	VERTEX += sway_offset(MODEL_MATRIX, VERTEX.y, TIME);
	float f = sin(TIME * 6.0 + COLOR.g * 40.0 + MODEL_MATRIX[3].x) * flutter * wind_sway.z * COLOR.r;
	VERTEX += NORMAL * f;
	v_ao = COLOR.b;
	v_cloud = cloud_light_vertex((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	if (same_normal_both_sides && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec4 tex = texture(albedo_texture, UV);
	vec3 col = tex.rgb * tint * tint_gain * mix(ao_floor, 1.0, v_ao);
	ALBEDO = mix(vec3(dot(col, vec3(0.299, 0.587, 0.114))), col, saturation) * v_cloud;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	BACKLIGHT = ALBEDO * translucency;
}
