// Textured surface for BlockProp: ground, walls, roofs.
// The photo texture is projected from the three world axes (triplanar), so
// boxes of any size tile evenly and neighbouring blocks line up. Its colour is
// divided by its own average and multiplied by the block's palette colour
// (`tint`, set per colour by BlockProp), so the palette stays in charge and the
// texture only adds variation. Walls get dirt at the base, rain streaks under the
// top edge and chipped plaster along it. BlockProp draws a unit mesh scaled to
// the block's size, so the size is read back from the model transform.
shader_type spatial;

#include "res://src/world/cloud_shadow.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Tileable noise, a different pattern per channel (r large, g medium, b fine).
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

// Average colour of albedo_texture (sRGB), so it can be divided out.
uniform vec3 texture_mean : source_color = vec3(0.5);
// Size of one repeat of the texture (width, height), m.
uniform vec2 tile_size = vec2(2.0);
// How much of the texture's own hue to keep (0 = brightness only).
uniform float hue_amount : hint_range(0.0, 1.0) = 0.3;
// Contrast of the texture's variation (1 = as photographed).
uniform float detail : hint_range(0.0, 2.0) = 1.0;
// Detail is reduced to detail_far between these distances, m, so far walls stay calm.
uniform vec2 detail_fade = vec2(25.0, 120.0);
uniform float detail_far : hint_range(0.0, 1.0) = 0.45;
// Turn the texture a quarter on walls (makes horizontal smears run down like rain).
uniform bool rotate_on_walls = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float specular : hint_range(0.0, 1.0) = 0.15;

group_uniforms large_scale;
// Size of the slow light/dark blotches that hide the texture repeat, m.
uniform float macro_metres = 30.0;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.15;
// Patches of a second colour (dry grass, damp, faded paint).
uniform vec3 patch_color : source_color = vec3(0.7, 0.62, 0.42);
uniform float patch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float patch_metres = 12.0;

group_uniforms walls;
// Dark dirt rising from the base of a wall, m.
uniform float grime_height = 0.6;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.0;
// Rain streaks running down from the top edge.
uniform float streak_strength : hint_range(0.0, 1.0) = 0.0;
uniform float streak_length = 2.5;
// Chipped plaster along the top edge of thin walls (parapets), showing chip_color.
uniform vec3 chip_color : source_color = vec3(0.6, 0.38, 0.29);
uniform float chip_amount : hint_range(0.0, 1.0) = 0.0;
uniform float chip_width = 0.12;

// Palette colour of the block (sRGB). Set by BlockProp.
uniform vec3 tint : source_color = vec3(0.8);
// Blocks baked into one mesh (StaticMerge): the tint comes from the vertex colour (rgb, the
// same values `tint` gets) and the thin-wall flag from its alpha; UV2 holds the height above the block's base and below
// its top.
uniform bool merged = false;

varying vec3 v_world;
varying vec3 v_world_normal;
varying vec3 v_local;
varying vec3 v_size;
varying vec4 v_tint;
varying vec2 v_heights;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (merged) {
		v_tint = COLOR;
		v_heights = UV2;
		v_size = vec3(1.0);
		v_local = vec3(0.0);
	} else {
		v_tint = vec4(tint, 0.0);
		v_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		v_local = VERTEX * v_size;
		v_heights = vec2(v_local.y + v_size.y * 0.5, v_size.y * 0.5 - v_local.y);
	}
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// Tangent-space normal from a (possibly two-channel compressed) normal map.
vec3 unpack_normal(vec4 t) {
	vec2 xy = t.xy * 2.0 - 1.0;
	return vec3(xy * normal_strength, sqrt(max(1.0 - dot(xy, xy), 0.0)));
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_world;

	vec3 tex = vec3(0.0);
	vec3 wn = vec3(0.0);
	// Each projection is sampled only where it counts (boxes need just one).
	if (w.x > 0.02) {
		vec2 uv = vec2(-p.z * sign(n.x), -p.y);
		uv = (rotate_on_walls ? vec2(-uv.y, uv.x) : uv) / tile_size;
		tex += texture(albedo_texture, uv).rgb * w.x;
		vec3 t = unpack_normal(texture(normal_texture, uv));
		wn += vec3(t.z * sign(n.x), t.y, -t.x * sign(n.x)) * w.x;
	}
	if (w.y > 0.02) {
		vec2 uv = vec2(p.x, p.z * sign(n.y)) / tile_size;
		tex += texture(albedo_texture, uv).rgb * w.y;
		vec3 t = unpack_normal(texture(normal_texture, uv));
		wn += vec3(t.x, t.z * sign(n.y), -t.y * sign(n.y)) * w.y;
	}
	if (w.z > 0.02) {
		vec2 uv = vec2(p.x * sign(n.z), -p.y);
		uv = (rotate_on_walls ? vec2(-uv.y, uv.x) : uv) / tile_size;
		tex += texture(albedo_texture, uv).rgb * w.z;
		vec3 t = unpack_normal(texture(normal_texture, uv));
		wn += vec3(t.x * sign(n.z), t.y, t.z * sign(n.z)) * w.z;
	}
	// Bend the surface normal by the map's tilt.
	vec3 bent = normalize(n + (wn - n * dot(wn, n)));

	vec3 mean = max(texture_mean, vec3(0.001));
	vec3 variation = mix(vec3(luma(tex) / luma(mean)), tex / mean, hue_amount);
	float far = smoothstep(detail_fade.x, detail_fade.y, length(VERTEX));
	variation = mix(vec3(1.0), variation, detail * mix(1.0, detail_far, far));
	vec3 base = v_tint.rgb;

	vec2 ground_uv = v_world.xz;
	if (patch_amount > 0.0) {
		float pn = texture(noise_texture, ground_uv / patch_metres).g;
		base = mix(base, patch_color, smoothstep(0.62, 0.78, pn) * patch_amount);
	}
	vec3 col = base * variation;
	float macro = texture(noise_texture, ground_uv / macro_metres + v_world.y * 0.01).r;
	col *= 1.0 + (macro - 0.5) * 2.0 * macro_strength;

	// Walls: heights above the block's base and below its top.
	float side = 1.0 - smoothstep(0.4, 0.7, abs(n.y));
	float from_base = v_heights.x;
	float from_top = v_heights.y;
	float along = abs(n.x) > abs(n.z) ? v_world.z : v_world.x;
	if (grime_strength > 0.0) {
		float g = 1.0 - smoothstep(0.0, grime_height, from_base);
		float gn = texture(noise_texture, vec2(along * 0.4, from_base * 0.6)).b;
		col *= 1.0 - grime_strength * g * side * (0.55 + 0.45 * gn);
	}
	if (streak_strength > 0.0) {
		float sn = texture(noise_texture, vec2(along * 0.23, from_top * 0.015)).g;
		float streak = smoothstep(0.5, 0.75, sn) * exp(-from_top / max(streak_length, 0.05));
		float lip = (1.0 - smoothstep(0.0, 0.1, from_top)) * 0.5;
		col *= 1.0 - streak_strength * side * max(streak, lip);
	}
	bool thin = merged ? v_tint.a > 0.5 : min(v_size.x, v_size.z) < 0.6;
	if (chip_amount > 0.0 && thin) {
		// Irregular patches: noise picks where, a second noise varies how far down.
		vec2 cuv = (side > 0.5 ? vec2(along, v_world.y) : v_world.xz + v_world.y) * 0.45;
		float reach = chip_width * (0.4 + 1.2 * texture(noise_texture, cuv * 0.5).r);
		float near = side > 0.5 ? from_top : 0.0;
		float band = 1.0 - smoothstep(reach * 0.7, reach, near);
		float cn = texture(noise_texture, cuv).g;
		float chip = smoothstep(1.0 - chip_amount, 1.04 - chip_amount, cn) * band;
		col = mix(col, chip_color * mix(1.0, luma(variation), 0.6), chip);
	}

	ALBEDO = col * cloud_light(v_world);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
