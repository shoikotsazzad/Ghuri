class_name Weather
extends Node
## The match's weather and kite season (a child of the Match, which adds it):
## - picks clear or cloudy (tuning/weather.tres; --weather= picks one);
## - scales the wind for the weather and for kite season (the festival manager says when);
## - puts the weather on the location's sky, light and fog, before the match is seen;
## - flies a few far kites out of season (a festival flies its own crowd);
## - drifts the cloud shadows (cloud_shadow.gdshaderinc) along the wind;
## - says when the wind is gusty or light, for the HUD's warnings.
## The HUD reads it; nothing in the game waits on it.

const SETTINGS: WeatherSettings = preload("res://tuning/weather.tres")

## The weather of the running match. Null when no match is running.
static var current: Weather

var state: WeatherState
## The look the location had before the weather was put on it (the festival's, in season).
var base_look: LookSettings
## A festival is on (kite season).
var in_season := false
## The wind is gusty or strong now (with a short delay and hold, so it doesn't flicker).
var gusty := false
## The wind is light now.
var light := false
## Seconds the wind has been light without a break (0 when it isn't).
var light_seconds := 0.0
## Light-wind hints given this match (the HUD shows one each time this goes up).
var light_hints := 0

## A light-wind hint is due: once a match, and again each time the wind has stayed light
## for light_repeat_after more seconds.
signal light_hint

var _wind: Wind
var _offset := Vector2.ZERO
var _gusty_for := 0.0
var _calm_for := 0.0
var _light_for := 0.0
var _not_light_for := 0.0
var _next_hint_at := 0.0


## The weather a match gets: --weather= if given, clear when `fixed` (the story and online
## matches, so both PCs fly in the same wind), otherwise cloudy at cloudy_chance.
static func pick(fixed: bool) -> WeatherState:
	if Game.flags.has("weather"):
		var s := SETTINGS.find(String(Game.flags["weather"]))
		if s:
			return s
	if fixed or Game.flags.has("test"):  # tests fly in clear weather unless they set one
		return SETTINGS.clear
	return SETTINGS.cloudy if randf() < SETTINGS.cloudy_chance else SETTINGS.clear


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	RenderingServer.global_shader_parameter_set(&"cloud_shadow", Vector4.ZERO)


## Put `weather` on the location and its wind. `season_wind`: kite season changes the wind (not
## in the story or online).
func setup(location: Location, location_id: String, wind: Wind, weather: WeatherState, season_wind: bool) -> void:
	name = "Weather"
	state = weather
	_wind = wind
	in_season = Festivals.current != null
	var s := SETTINGS
	wind.speed_scale = state.wind_scale
	wind.gust_scale = state.gust_scale
	wind.frequency_scale = state.gust_frequency_scale
	if season_wind:
		if in_season:
			wind.speed_scale *= s.season_wind_scale
			wind.gust_scale *= s.season_gust_scale
			wind.frequency_scale *= s.season_frequency_scale
		else:
			wind.speed_scale *= s.off_season_wind_scale
	var look: LookSettings
	for c in location.get_children():
		if c is Atmosphere:
			var atmosphere := c as Atmosphere
			base_look = atmosphere.settings
			atmosphere.settings = state.dress(atmosphere.settings if atmosphere.settings else LookSettings.new())
			look = atmosphere.settings
	# Out of season: a few far kites. In season the festival has put up its own.
	var count := s.off_season_kites_field if location_id == "field" else s.off_season_kites_rooftop
	if not in_season and count > 0 and not s.off_season_colors.is_empty() and location.player_spot:
		var sky := FestivalSky.new()
		sky.name = "SkyKites"
		location.add_child(sky)
		sky.build(location, s.off_season_colors, count, Festivals.CALENDAR, look)
	_push_shadows()


## Wind speed at the wind's reference height now, m/s (what the warnings go by).
func wind_speed() -> float:
	return _wind.base_speed() * _wind.gust_factor() if _wind and _wind.settings else 0.0


func _process(delta: float) -> void:
	if _wind == null or state == null:
		return
	var dir := _wind.direction()
	var size := maxf(state.cloud_shadow_size, 1.0)
	_offset -= Vector2(dir.x, dir.z) * wind_speed() * state.cloud_shadow_speed * delta / size
	_push_shadows()


func _physics_process(delta: float) -> void:
	if _wind == null or _wind.settings == null:
		return
	var s := SETTINGS
	var speed := wind_speed()
	var rough := _wind.gust_factor() >= s.gusty_factor or speed >= s.strong_wind_speed
	_gusty_for = _gusty_for + delta if rough else 0.0
	_calm_for = 0.0 if rough else _calm_for + delta
	if not gusty and _gusty_for >= s.warn_after:
		gusty = true
	elif gusty and _calm_for >= s.warn_hold:
		gusty = false
	var weak := speed <= s.light_wind_speed
	_light_for = _light_for + delta if weak else 0.0
	_not_light_for = 0.0 if weak else _not_light_for + delta
	if not light and _light_for >= s.warn_after:
		light = true
	elif light and _not_light_for >= s.warn_hold:
		light = false
	light_seconds = _light_for if light else 0.0
	# Warnings only count while kites fly (not on the walk, the gear check or the pack-up).
	if not warnings_active():
		gusty = false
		return
	if light:
		if light_hints == 0 or light_seconds >= _next_hint_at:
			light_hints += 1
			_next_hint_at = light_seconds + s.light_repeat_after
			light_hint.emit()
	elif _not_light_for > 0.0:
		_next_hint_at = s.light_repeat_after


## Whether the wind warnings apply now: in a match's launch, countdown or fight (always when
## there is no match above, as in tests). The story has its own words for the wind.
func warnings_active() -> bool:
	var m := get_parent() as Match
	if m == null:
		return true
	if m.is_story():
		return false
	return m.phase == Match.Phase.LAUNCH or m.phase == Match.Phase.COUNTDOWN or m.phase == Match.Phase.PLAYING


func _push_shadows() -> void:
	if state == null:
		return
	RenderingServer.global_shader_parameter_set(&"cloud_shadow",
		Vector4(_offset.x, _offset.y, state.cloud_shadow_strength, 1.0 / maxf(state.cloud_shadow_size, 1.0)))
	RenderingServer.global_shader_parameter_set(&"cloud_cover", state.cloud_shadow_cover)
