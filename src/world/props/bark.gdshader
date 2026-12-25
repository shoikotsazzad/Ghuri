// Trunks, branches and bamboo culms (TreeProp). Sways with the leaves.
// With node_spacing > 0 it draws bamboo nodes (rings) instead of using the texture.
shader_type spatial;
render_mode diffuse_lambert_wrap;

#include "res://src/world/props/sway.gdshaderinc"
#include "res://src/world/cloud_shadow.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = true;
uniform vec3 tint : source_color = vec3(0.42, 0.3, 0.22);
uniform float tint_gain = 1.6;
// Texture repeats per metre around (x) and along (y) the trunk.
uniform vec2 texture_scale = vec2(1.0, 0.5);
// Distance between bamboo nodes along the culm, m (0 = no nodes).
uniform float node_spacing = 0.0;
// Vertex colour b darkens the base and the inside of the crown (baked AO).
uniform float ao_floor : hint_range(0.0, 1.0) = 0.55;

varying float v_ao;
varying float v_cloud;

void vertex() {
	VERTEX += sway_offset(MODEL_MATRIX, VERTEX.y, TIME);
	v_ao = COLOR.b;
	v_cloud = cloud_light_vertex((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 col = tint;
	vec2 uv = UV * texture_scale;
	if (use_texture) {
		col *= texture(albedo_texture, uv).rgb * tint_gain;
		NORMAL_MAP = texture(normal_texture, uv).rgb;
		NORMAL_MAP_DEPTH = 0.8;
	}
	if (node_spacing > 0.0) {
		float k = fract(UV.y / node_spacing);
		float ring = smoothstep(0.0, 0.025, k) * smoothstep(1.0, 0.94, k);
		col *= mix(0.62, 1.0, ring);
		col *= 0.92 + 0.12 * sin(UV.y * 3.1 + UV.x * 0.5);
	}
	ALBEDO = col * mix(ao_floor, 1.0, v_ao) * v_cloud;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
