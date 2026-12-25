class_name LookSettings
extends Resource
## How a location looks: sky (an HDRI photo, or a gradient without one), sun and
## fill light, fog, colour grade and fake contact shadows. Colours default to the
## palette in docs/art-direction.md. The sun is placed relative to the wind, so it
## stays beside the player's view.

@export_group("Sky photo")
## Sky-only panorama (equirectangular HDR, CC0 from Poly Haven). Empty = the
## procedural gradient sky. The photo is rotated so its sun lines up with the sun light.
@export var sky_panorama: Texture2D = preload("res://assets/sky/hilly_terrain_01_puresky_2k.hdr")
## Horizontal position (0..1 across the image) of the sun in the panorama.
@export_range(0.0, 1.0, 0.0001) var panorama_sun_u := 0.5999
## Brightness of the photo.
@export_range(0.0, 4.0, 0.01) var panorama_energy := 0.85
## Brightest value kept from the photo; its sun is far brighter than anything else.
@export_range(1.0, 50.0, 0.1) var panorama_clamp := 5.0
## How far the photo is pulled toward the palette gradient, 0 = pure photo.
@export_range(0.0, 1.0, 0.01) var palette_blend := 0.22
## Warm haze laid over the bottom of the sky, 0..1.
@export_range(0.0, 1.0, 0.01) var horizon_haze := 0.55
## How high the horizon haze reaches (fraction of straight up).
@export_range(0.0, 1.0, 0.01) var horizon_haze_height := 0.14

@export_group("Sky")
## Colour at the top of the sky (palette: sky blue).
@export var zenith_color := Color("6a9bc8")
## Colour at the horizon; fog uses it too (palette: horizon haze).
@export var horizon_color := Color("ebc49c")
## Colour of the sun's glow and the warm side of the horizon (palette: sun gold).
@export var sun_glow_color := Color("f2a65a")
## Colour below the horizon (only seen past the edge of the ground).
@export var below_horizon_color := Color("b89a80")
## How high the horizon haze reaches. Lower = haze climbs higher up the sky.
@export_range(0.05, 2.0, 0.01) var haze_curve := 0.45
## How much warmer and brighter the horizon gets on the sun's side, 0..1.
@export_range(0.0, 1.0, 0.01) var sun_side_warmth := 0.45
## Angular radius of the sun disc, degrees.
@export_range(0.1, 10.0, 0.1) var sun_disc_size_deg := 1.6
## Brightness of the sun disc.
@export_range(0.0, 20.0, 0.1) var sun_disc_energy := 3.0
## Angular size of the soft glow around the sun, degrees.
@export_range(1.0, 90.0, 0.5) var sun_glow_size_deg := 14.0
## Strength of the glow around the sun.
@export_range(0.0, 3.0, 0.01) var sun_glow_strength := 0.55
## Overall sky brightness.
@export_range(0.0, 4.0, 0.01) var sky_energy := 1.0

@export_group("Clouds")
## How much of the sky has thin high clouds, 0..1.
@export_range(0.0, 1.0, 0.01) var cloud_amount := 0.32
## How opaque the clouds are, 0..1.
@export_range(0.0, 1.0, 0.01) var cloud_opacity := 0.55
## Cloud colour in shade (palette: lime-wash).
@export var cloud_color := Color("e4daca")
## Size of the cloud pattern. Bigger = smaller, busier clouds.
@export_range(0.05, 4.0, 0.01) var cloud_scale := 0.55
## How much the clouds are stretched into wisps along the wind.
@export_range(1.0, 8.0, 0.1) var cloud_stretch := 3.0
## Random seed for the cloud pattern.
@export var cloud_seed := 3
## How fast the wisps drift along the wind (sky photo only), pattern units per second.
@export_range(0.0, 0.1, 0.0005) var cloud_speed := 0.004

@export_group("Sun")
## Sun height above the horizon, degrees.
@export_range(2.0, 89.0, 0.5) var sun_elevation_deg := 18.0
## Sun bearing from the downwind (camera) direction, degrees. Positive = to the left.
## 90 = straight to the left, 180 = behind the player.
@export_range(-180.0, 180.0, 1.0) var sun_azimuth_deg := 112.0
## Sunlight colour.
@export var sun_color := Color("ffd8ac")
## Sunlight strength.
@export_range(0.0, 8.0, 0.01) var sun_energy := 1.15
## Shadow softness (PCF blur).
@export_range(0.0, 6.0, 0.05) var shadow_blur := 2.5
## How far from the camera shadows are drawn, m.
@export_range(10.0, 500.0, 1.0) var shadow_distance := 80.0
## Shadow cascades: 2 or 4. Every shadow caster is drawn once per cascade, so 2 costs about half
## the draw calls of 4; near shadows stay as sharp at the shadow_distance used here.
@export_enum("2:2", "4:4") var shadow_splits := 2

@export_group("Fill light")
## Cool fill light colour, from the side away from the sun.
@export var fill_color := Color("9dbbe0")
## Fill light strength (no shadows).
@export_range(0.0, 4.0, 0.01) var fill_energy := 0.25
## Fill light height above the horizon, degrees.
@export_range(2.0, 89.0, 0.5) var fill_elevation_deg := 38.0
## Fill bearing from downwind, degrees. Positive = to the left.
@export_range(-180.0, 180.0, 1.0) var fill_azimuth_deg := -80.0

@export_group("Ambient")
## Ambient (sky) light colour. Shadows take this tint: keep it a lifted blue-violet.
@export var ambient_color := Color("8a8fb4")
## Strength of ambient_color. The sky's share is set by ambient_sky_contribution alone.
@export_range(0.0, 4.0, 0.01) var ambient_energy := 0.38
## How much ambient light comes from the sky gradient, 0..1. Raise it for brighter shadows.
@export_range(0.0, 1.0, 0.01) var ambient_sky_contribution := 0.2

@export_group("Fog")
## Distance where fog starts, m.
@export_range(0.0, 500.0, 1.0) var fog_begin := 20.0
## Distance where fog is at its strongest, m.
@export_range(10.0, 2000.0, 1.0) var fog_end := 360.0
## Fog falloff. Above 1 keeps the middle distance clearer.
@export_range(0.1, 8.0, 0.01) var fog_curve := 1.2
## Fog strength at fog_end, 0..1.
@export_range(0.0, 1.0, 0.01) var fog_max := 0.92
## Fog brightness.
@export_range(0.0, 4.0, 0.01) var fog_energy := 1.0
## Extra warm glow in the fog toward the sun, 0..1.
@export_range(0.0, 1.0, 0.01) var fog_sun_scatter := 0.12
## How much the fog also hazes the sky near the horizon, 0..1.
@export_range(0.0, 1.0, 0.01) var fog_sky_affect := 0.04

@export_group("Colour grade")
## Tone mapping curve.
@export_enum("Linear", "Reinhard", "Filmic", "ACES", "AgX") var tonemap := 2
## Exposure before tone mapping. Lower it if lime-wash roofs blow out to white.
@export_range(0.1, 4.0, 0.01) var exposure := 0.8
## Brightest value that maps to white.
@export_range(1.0, 16.0, 0.1) var white := 4.0
## Overall brightness after tone mapping.
@export_range(0.5, 1.5, 0.01) var brightness := 1.0
## Contrast after tone mapping.
@export_range(0.5, 1.5, 0.01) var contrast := 1.1
## Saturation after tone mapping.
@export_range(0.0, 2.0, 0.01) var saturation := 1.04
## Soft glow around the sun and bright edges.
@export var glow_enabled := true
## Glow strength.
@export_range(0.0, 4.0, 0.01) var glow_intensity := 0.4
## How much of the whole image glows, 0..1. Keep small.
@export_range(0.0, 1.0, 0.01) var glow_bloom := 0.0
## Brightness above which things glow.
@export_range(0.0, 4.0, 0.01) var glow_threshold := 0.95

@export_group("Contact shadows")
## Colour of the soft dark rings under props (palette: dusk shadow).
@export var contact_color := Color("3b3036")
## Strength of contact shadows, 0..1.
@export_range(0.0, 1.0, 0.01) var contact_strength := 0.5
