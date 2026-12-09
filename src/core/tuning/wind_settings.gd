class_name WindSettings
extends Resource
## Wind field for a location. Speed grows with height (power law) and varies
## with gusts, slow direction wander and spatial turbulence.

@export_group("Base")
## Heading the wind blows toward, in degrees. 0 = world -Z (away from the flyer's camera), 90 = +X.
@export_range(-180.0, 180.0, 1.0) var blow_toward_deg := 0.0
## Mean wind speed at the reference height, m/s.
@export_range(0.0, 20.0, 0.1) var base_speed := 6.5
## World height of the ground, m. Height above this drives the speed profile.
@export var ground_height := 0.0

@export_group("Height profile")
## Height where the wind equals base_speed, m.
@export_range(1.0, 100.0, 0.5) var reference_height := 12.0
## Power-law exponent: speed = base * (h / reference)^exponent. ~0.14 open field, ~0.3 dense town.
@export_range(0.0, 0.6, 0.01) var height_exponent := 0.2
## Lowest allowed fraction of base speed near the ground.
@export_range(0.0, 1.0, 0.01) var min_height_factor := 0.35

@export_group("Variation")
## Gust size as a fraction of the speed (0.25 = +/-25%).
@export_range(0.0, 1.0, 0.01) var gust_strength := 0.25
## Typical time between gust peaks, s.
@export_range(0.5, 60.0, 0.5) var gust_period := 6.0
## How far the heading wanders either side, degrees.
@export_range(0.0, 45.0, 0.5) var direction_wander_deg := 8.0
## Typical time for one heading swing, s.
@export_range(1.0, 120.0, 1.0) var direction_wander_period := 25.0
## Spatial turbulence as a fraction of the speed.
@export_range(0.0, 1.0, 0.01) var turbulence := 0.12
## Size of turbulence eddies, m.
@export_range(1.0, 200.0, 1.0) var turbulence_scale := 25.0
## Vertical air movement from turbulence, m/s.
@export_range(0.0, 5.0, 0.05) var vertical_turbulence := 0.4
## Random seed for this location's wind pattern.
@export var noise_seed := 1

@export_group("Visual")
## Wind speed (m/s) at which trees, palms and grass sway at full strength.
@export_range(1.0, 40.0, 0.5) var sway_full_speed := 12.0
