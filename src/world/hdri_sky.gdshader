// HDRI sky for the late-afternoon look (docs/art-direction.md).
// - A CC0 Poly Haven panorama (sky only), rotated so its sun lines up with the
//   scene's sun light, and its very bright sun pixels clamped.
// - A light blend toward the palette gradient and a warm haze band at the horizon,
//   so the photo sits with the rest of the scene.
// - A layer of thin wisps that drifts slowly with the wind, on top of the photo's
//   own clouds.
// All values come from LookSettings (Atmosphere pushes them in).
shader_type sky;
render_mode use_debanding;

uniform sampler2D panorama : filter_linear, repeat_enable;
// Horizontal texture coordinate (0-1) of the sun in the panorama.
uniform float panorama_sun_u = 0.6;
uniform float panorama_energy = 1.0;
// Brightest value kept from the photo (its sun is thousands of times brighter).
uniform float panorama_clamp = 6.0;
// How far the photo is pulled toward the palette gradient (0 = pure photo).
uniform float palette_blend = 0.2;

uniform vec3 zenith_color : source_color = vec3(0.416, 0.608, 0.784);
uniform vec3 horizon_color : source_color = vec3(0.922, 0.769, 0.612);
uniform vec3 sun_glow_color : source_color = vec3(0.949, 0.651, 0.353);
uniform vec3 below_color : source_color = vec3(0.72, 0.6, 0.5);
uniform vec3 cloud_color : source_color = vec3(0.894, 0.855, 0.792);
uniform float haze_curve = 0.45;
// Warm haze laid over the bottom of the sky, 0-1, and how high it reaches (0-1 of up).
uniform float horizon_haze = 0.45;
uniform float horizon_haze_height = 0.16;
uniform float sun_glow_size = 14.0;
uniform float sun_glow_strength = 0.3;
uniform float sky_energy = 1.0;
uniform float cloud_amount = 0.22;
uniform float cloud_opacity = 0.35;
uniform float cloud_scale = 0.55;
uniform float cloud_stretch = 3.0;
// Drift speed of the wisps along the wind, in cloud-texture units per second.
uniform float cloud_speed = 0.004;
// Horizontal direction the clouds stretch and drift along (the wind).
uniform vec2 cloud_axis = vec2(0.0, -1.0);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

const float TAU_ = 6.28318530718;

vec3 sample_panorama(vec3 dir, vec3 sun) {
	// Rotate about the vertical axis so the photo's sun sits at the light's bearing.
	float sun_az = atan(sun.x, -sun.z);
	float rot = (panorama_sun_u - 0.5) * TAU_ - sun_az;
	float az = atan(dir.x, -dir.z) + rot;
	vec2 uv = vec2(fract(az / TAU_ + 0.5), acos(clamp(dir.y, -1.0, 1.0)) / PI);
	return min(texture(panorama, uv).rgb * panorama_energy, vec3(panorama_clamp));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.6, 0.3, 0.6));
	float up = clamp(dir.y, 0.0, 1.0);

	vec3 photo = sample_panorama(dir, sun);
	vec3 palette = mix(horizon_color, zenith_color, pow(up, haze_curve));
	vec3 col = mix(photo, palette, palette_blend);

	// Thin wisps, projected on a dome, stretched along the wind and drifting with it.
	if (dir.y > 0.0 && !AT_CUBEMAP_PASS) {
		vec2 p = dir.xz / (dir.y + 0.12);
		vec2 axis = normalize(cloud_axis + vec2(1e-5));
		vec2 uv = vec2(dot(p, axis) / cloud_stretch, dot(p, vec2(-axis.y, axis.x))) * cloud_scale * 0.25;
		uv.x -= TIME * cloud_speed;
		float n = texture(cloud_noise, uv).r;
		float cover = smoothstep(1.0 - cloud_amount, 1.0 - cloud_amount * 0.35, n);
		cover *= smoothstep(0.04, 0.25, dir.y);
		float toward_sun = clamp(dot(dir, sun), 0.0, 1.0);
		vec3 lit = mix(cloud_color, sun_glow_color * 1.3, 0.25 + 0.5 * toward_sun * toward_sun);
		col = mix(col, lit * max(dot(col, vec3(0.333)), 0.6), cover * cloud_opacity);
	}

	// Warm haze along the horizon, strongest toward the sun.
	vec2 flat_dir = normalize(dir.xz + vec2(1e-5));
	vec2 flat_sun = normalize(sun.xz + vec2(1e-5));
	float side = dot(flat_dir, flat_sun) * 0.5 + 0.5;
	float haze = horizon_haze * (1.0 - smoothstep(0.0, max(horizon_haze_height, 0.001), up));
	col = mix(col, mix(horizon_color, sun_glow_color, 0.3 * side * side), haze);

	// Soft glow around the sun (the photo's own sun is clamped).
	float ang = degrees(acos(clamp(dot(dir, sun), -1.0, 1.0)));
	col += sun_glow_color * sun_glow_strength * exp(-ang / max(sun_glow_size, 0.01));

	// Below the horizon: fade into a dusty ground colour (the photo has no ground).
	if (dir.y < 0.0) {
		col = mix(horizon_color, below_color, clamp(-dir.y * 5.0, 0.0, 1.0));
	}
	COLOR = col * sky_energy;
}
