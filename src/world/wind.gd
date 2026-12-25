class_name Wind
extends Node
## The match's wind field. Kites and lines call Wind.current.sample(position)
## to get the air velocity (m/s) at a point.

## The active wind (one per match). Null when no match is running.
static var current: Wind

@export var settings: WindSettings

var time := 0.0
## How firmly the story holds the gusts: 0 = the wind's own gusts, 1 = held at
## `gust_hold_value` (the story's lull and steady wind; the normal game never sets it).
var gust_hold := 0.0
## The gust factor the story holds the wind at: 1 = steady, below 1 = a lull.
var gust_hold_value := 1.0
## Set by Weather for the match: the base speed, the gusts (their size and the swells) and how
## often they come, against the location's settings. 1 = as the WindSettings say.
var speed_scale := 1.0
var gust_scale := 1.0
var frequency_scale := 1.0
var _noise := FastNoiseLite.new()


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	if settings == null:
		settings = WindSettings.new()
	apply_settings(settings)


func apply_settings(new_settings: WindSettings) -> void:
	settings = new_settings
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_noise.seed = settings.noise_seed


func _physics_process(delta: float) -> void:
	time += delta
	_update_sway()


## Tell the plant shaders (sway.gdshaderinc) where and how hard the wind blows.
## Visual only: it doesn't affect any physics.
func _update_sway() -> void:
	var dir := direction()
	var gust := gust_factor()
	var strength := clampf(base_speed() * gust / settings.sway_full_speed, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set(&"wind_sway", Vector4(dir.x, dir.z, strength, gust_level()))


## The base speed for this match (the location's, scaled by the weather and the season), m/s.
func base_speed() -> float:
	return settings.base_speed * speed_scale


## Where the gusts are now, 0 (none) to 1 (a full gust), for the plants, the flags and the HUD.
func gust_level() -> float:
	return clampf((gust_factor() - 1.0) / maxf(settings.gust_strength * gust_scale, 0.05), 0.0, 1.0)


## The heading's slow drift over the match so far, degrees (one way, chosen by the seed).
func drift_deg() -> float:
	var way := 1.0 if settings.noise_seed % 2 == 0 else -1.0
	return way * minf(settings.direction_drift_rate * time / 60.0, settings.direction_drift_max)


## Horizontal unit vector the wind blows toward right now (includes the wander and the drift).
func direction() -> Vector3:
	var wander := settings.direction_wander_deg * _noise.get_noise_2d(time / settings.direction_wander_period, 37.0)
	var heading := deg_to_rad(settings.blow_toward_deg + wander + drift_deg())
	return Vector3(sin(heading), 0.0, -cos(heading))


## Mean horizontal heading without wander. Used for spawning and the camera.
func mean_direction() -> Vector3:
	var heading := deg_to_rad(settings.blow_toward_deg)
	return Vector3(sin(heading), 0.0, -cos(heading))


## The wind's strength now against its base speed: 1 = steady, above = a gust, below = a lull.
func gust_factor() -> float:
	var swell := settings.gust_variation * gust_scale * 1.6 * _noise.get_noise_2d(time / settings.gust_period, 0.0)
	var own := 1.0 + swell + gust_at(time)
	return lerpf(own, gust_hold_value, gust_hold) if gust_hold > 0.0 else own


## The gusts alone at time `t`: smooth bumps, gust_frequency a minute on average, each
## gust_duration long. Noise sets when each one comes (within its slot) and how strong it is,
## so they rise and fade smoothly and never jump.
func gust_at(t: float) -> float:
	var per_min := settings.gust_frequency * frequency_scale
	if per_min <= 0.0 or settings.gust_strength <= 0.0:
		return 0.0
	var slot := 60.0 / per_min
	var half := settings.gust_duration * 0.5
	var k := floori(t / slot)
	var out := 0.0
	for i in range(k - 1, k + 2):
		var centre := (i + 0.5 + 0.3 * _noise.get_noise_2d(i * 1.73, 211.0)) * slot
		var x := (t - centre) / half
		if absf(x) < 1.0:
			var size := settings.gust_strength * gust_scale * (0.8 + 0.45 * _noise.get_noise_2d(i * 2.31, 419.0))
			out = maxf(out, maxf(size, 0.0) * 0.5 * (1.0 + cos(PI * x)))
	return out


func height_factor(y: float) -> float:
	var h := maxf(y - settings.ground_height, 0.05)
	return maxf(settings.min_height_factor, pow(h / settings.reference_height, settings.height_exponent))


## Air velocity at a world position, m/s.
func sample(pos: Vector3) -> Vector3:
	var s := settings.turbulence_scale
	var drift := time * 0.35
	var turb := settings.turbulence * _noise.get_noise_3d(pos.x / s + drift, pos.y / s, pos.z / s)
	var speed := maxf(base_speed() * height_factor(pos.y) * (gust_factor() + turb), 0.0)
	var v := direction() * speed
	v.y = settings.vertical_turbulence * _noise.get_noise_3d(pos.x / s, pos.y / s + 100.0, pos.z / s - drift)
	return v


## Air velocity at a position, or zero when no wind exists (safe for tests/editor).
static func sample_at(pos: Vector3) -> Vector3:
	return current.sample(pos) if current else Vector3.ZERO
