class_name WeatherState
extends Resource
## One weather (clear or cloudy): how it changes the wind, the sky, the light and the fog of a
## location. Every value works on top of the location's own LookSettings and WindSettings (or
## the festival's), as a scale or an amount added, so one state suits both places.

## Saved with a match's record and read by --weather=. Keep it stable.
@export var id := "clear"
## Shown on the HUD's weather card (English).
@export var display_name := "Clear"
## The weather card's icon (a plain white glyph from assets/ui/icons/).
@export var icon: Texture2D

@export_group("Wind")
## Base wind speed x this.
@export_range(0.3, 2.0, 0.01) var wind_scale := 1.0
## Gust size and the swells between gusts x this ("more gust variation").
@export_range(0.3, 3.0, 0.01) var gust_scale := 1.0
## How often gusts come x this.
@export_range(0.3, 3.0, 0.01) var gust_frequency_scale := 1.0

@export_group("Sky")
## Cloud cover in the sky shader (0 = none, 1 = overcast). Below 0: keep the location's own.
@export_range(-1.0, 1.0, 0.01) var cloud_amount := -1.0
## How solid the clouds look. Below 0: keep the location's own.
@export_range(-1.0, 1.0, 0.01) var cloud_opacity := -1.0
## Cloud colour x this (greyer, darker clouds).
@export var cloud_tint := Color.WHITE
## How fast the clouds drift, x the location's.
@export_range(0.0, 10.0, 0.05) var cloud_speed_scale := 1.0
## The sky's top colour x this.
@export var zenith_tint := Color.WHITE
## Sky brightness x this.
@export_range(0.1, 2.0, 0.01) var sky_energy_scale := 1.0
## The photo sky's brightness x this.
@export_range(0.1, 2.0, 0.01) var panorama_energy_scale := 1.0
## The sun disc and its glow x this (a sun behind cloud shows less).
@export_range(0.0, 2.0, 0.01) var sun_glow_scale := 1.0
## Added to the horizon haze.
@export_range(-0.5, 0.5, 0.01) var horizon_haze_add := 0.0

@export_group("Light")
## Sun brightness x this.
@export_range(0.0, 2.0, 0.01) var sun_energy_scale := 1.0
## Sun colour x this.
@export var sun_tint := Color.WHITE
## Shadow softness x this (below 1 = sharper).
@export_range(0.1, 6.0, 0.05) var shadow_blur_scale := 1.0
## Fill light x this.
@export_range(0.0, 4.0, 0.01) var fill_energy_scale := 1.0
## Ambient light x this.
@export_range(0.0, 4.0, 0.01) var ambient_energy_scale := 1.0
## Added to the sky's share of the ambient.
@export_range(-0.5, 0.5, 0.01) var ambient_sky_add := 0.0

@export_group("Fog")
## Where the fog is thickest x this (below 1 = closer, denser fog).
@export_range(0.2, 3.0, 0.01) var fog_end_scale := 1.0
## Added to the fog's thickest amount (its density).
@export_range(-0.5, 0.5, 0.01) var fog_density_add := 0.0

@export_group("Grade")
@export_range(0.3, 1.5, 0.01) var saturation_scale := 1.0
@export_range(0.5, 1.5, 0.01) var contrast_scale := 1.0
@export_range(0.3, 2.0, 0.01) var exposure_scale := 1.0

@export_group("Cloud shadows")
## How much a cloud's shadow darkens the ground, plants and people (0 = no shadows).
@export_range(0.0, 1.0, 0.01) var cloud_shadow_strength := 0.0
## How much of the ground lies in cloud shadow, 0 to 1.
@export_range(0.0, 1.0, 0.01) var cloud_shadow_cover := 0.3
## Size of a cloud's shadow, m.
@export_range(5.0, 500.0, 1.0) var cloud_shadow_size := 80.0
## How fast the shadows drift, as a fraction of the wind speed.
@export_range(0.0, 2.0, 0.01) var cloud_shadow_speed := 0.4


## `look` with this weather on it. `look` itself is left as it was.
func dress(look: LookSettings) -> LookSettings:
	var l := look.duplicate() as LookSettings
	if cloud_amount >= 0.0:
		l.cloud_amount = cloud_amount
	if cloud_opacity >= 0.0:
		l.cloud_opacity = cloud_opacity
	l.cloud_color *= cloud_tint
	l.cloud_speed *= cloud_speed_scale
	l.zenith_color *= zenith_tint
	l.sky_energy *= sky_energy_scale
	l.panorama_energy *= panorama_energy_scale
	l.sun_disc_energy *= sun_glow_scale
	l.sun_glow_strength *= sun_glow_scale
	l.horizon_haze = clampf(l.horizon_haze + horizon_haze_add, 0.0, 1.0)
	l.sun_energy *= sun_energy_scale
	l.sun_color *= sun_tint
	l.shadow_blur *= shadow_blur_scale
	l.fill_energy *= fill_energy_scale
	l.ambient_energy *= ambient_energy_scale
	l.ambient_sky_contribution = clampf(l.ambient_sky_contribution + ambient_sky_add, 0.0, 1.0)
	l.fog_end = maxf(l.fog_end * fog_end_scale, l.fog_begin + 5.0)
	l.fog_max = clampf(l.fog_max + fog_density_add, 0.0, 1.0)
	l.saturation *= saturation_scale
	l.contrast *= contrast_scale
	l.exposure *= exposure_scale
	return l
