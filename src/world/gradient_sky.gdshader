// Gradient sky for the late-afternoon look (docs/art-direction.md): sky blue at
// the top fading to warm horizon haze, warmer on the sun's side, a soft sun disc
// with glow, and a few thin wispy clouds. All values come from LookSettings.
shader_type sky;
render_mode use_debanding;

uniform vec3 zenith_color : source_color = vec3(0.416, 0.608, 0.784);
uniform vec3 horizon_color : source_color = vec3(0.922, 0.769, 0.612);
uniform vec3 sun_glow_color : source_color = vec3(0.949, 0.651, 0.353);
uniform vec3 below_color : source_color = vec3(0.72, 0.6, 0.5);
uniform vec3 cloud_color : source_color = vec3(0.894, 0.855, 0.792);
uniform float haze_curve = 0.45;
uniform float sun_side_warmth = 0.45;
uniform float sun_disc_size = 1.6;
uniform float sun_disc_energy = 3.0;
uniform float sun_glow_size = 14.0;
uniform float sun_glow_strength = 0.55;
uniform float sky_energy = 1.0;
uniform float cloud_amount = 0.32;
uniform float cloud_opacity = 0.55;
uniform float cloud_scale = 0.55;
uniform float cloud_stretch = 3.0;
// Horizontal direction the clouds are stretched along (the wind).
uniform vec2 cloud_axis = vec2(0.0, -1.0);
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.6, 0.38, 0.6));

	// Base gradient: haze at the horizon, sky blue overhead.
	float t = pow(up, haze_curve);
	vec3 col = mix(horizon_color, zenith_color, t);

	// The horizon is warmer and brighter on the sun's side.
	vec2 flat_dir = normalize(dir.xz + vec2(1e-5));
	vec2 flat_sun = normalize(sun.xz + vec2(1e-5));
	float side = dot(flat_dir, flat_sun) * 0.5 + 0.5;
	col = mix(col, mix(horizon_color, sun_glow_color, 0.55), sun_side_warmth * side * side * (1.0 - t));

	// Thin high clouds, projected on a dome and stretched along the wind.
	if (dir.y > 0.0) {
		vec2 p = dir.xz / (dir.y + 0.12);
		vec2 axis = normalize(cloud_axis + vec2(1e-5));
		vec2 uv = vec2(dot(p, axis) / cloud_stretch, dot(p, vec2(-axis.y, axis.x))) * cloud_scale * 0.25;
		float n = texture(cloud_noise, uv).r;
		float cover = smoothstep(1.0 - cloud_amount, 1.0 - cloud_amount * 0.35, n);
		cover *= smoothstep(0.03, 0.22, dir.y);
		float toward_sun = clamp(dot(dir, sun), 0.0, 1.0);
		vec3 lit = mix(cloud_color, sun_glow_color * 1.3, 0.25 + 0.5 * toward_sun * toward_sun);
		col = mix(col, lit, cover * cloud_opacity);
	}

	// Soft glow and disc around the sun.
	float ang = degrees(acos(clamp(dot(dir, sun), -1.0, 1.0)));
	col += sun_glow_color * sun_glow_strength * exp(-ang / max(sun_glow_size, 0.01));
	if (!AT_CUBEMAP_PASS) {
		float disc = 1.0 - smoothstep(sun_disc_size * 0.75, sun_disc_size, ang);
		col = mix(col, mix(vec3(1.0, 0.93, 0.8), sun_glow_color, 0.25) * sun_disc_energy, disc);
	}

	// Below the horizon: fade into a dusty ground colour.
	if (dir.y < 0.0) {
		col = mix(horizon_color, below_color, clamp(-dir.y * 5.0, 0.0, 1.0));
	}
	COLOR = col * sky_energy;
}
