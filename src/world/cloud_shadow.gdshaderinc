// Shadows of drifting clouds, shared by the ground, wall, plant and character shaders.
// Weather (src/world/weather.gd) sets the globals every frame:
//   cloud_shadow: xy = how far the shadows have drifted, z = how dark they are (0 = none),
//                 w = 1 / the size of a cloud's shadow in metres;
//   cloud_cover:  how much of the ground lies in shadow, 0 to 1.
// The ground and walls call cloud_light() per pixel (one lookup of the shared noise texture);
// plants and people, with many small overlapping cards, call cloud_light_vertex() in vertex()
// and pass the result on: a cloud's shadow is tens of metres across, so that loses nothing.
global uniform vec4 cloud_shadow;
global uniform float cloud_cover;
global uniform sampler2D cloud_shadow_noise : filter_linear_mipmap, repeat_enable;

// Light left after the cloud shadows at a world position: 1 in the open, less under a cloud.
float cloud_light(vec3 world) {
	if (cloud_shadow.z <= 0.0) {
		return 1.0;
	}
	vec2 uv = world.xz * cloud_shadow.w + cloud_shadow.xy;
	float n = texture(cloud_shadow_noise, uv).r;
	float edge = 1.0 - cloud_cover;
	return 1.0 - cloud_shadow.z * smoothstep(edge - 0.12, edge + 0.12, n);
}

// The same, for vertex(): a fixed, blurrier mip level (no screen derivatives there).
float cloud_light_vertex(vec3 world) {
	if (cloud_shadow.z <= 0.0) {
		return 1.0;
	}
	vec2 uv = world.xz * cloud_shadow.w + cloud_shadow.xy;
	float n = textureLod(cloud_shadow_noise, uv, 2.0).r;
	float edge = 1.0 - cloud_cover;
	return 1.0 - cloud_shadow.z * smoothstep(edge - 0.12, edge + 0.12, n);
}
