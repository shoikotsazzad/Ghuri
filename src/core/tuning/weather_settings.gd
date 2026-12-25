class_name WeatherSettings
extends Resource
## The weather (tuning/weather.tres): the states a match can have and how often each comes,
## what kite season does to the wind and the sky, and when the HUD warns about the wind.

@export_group("States")
## Clear: bright sky, sharp shadows, the location's own wind.
@export var clear: WeatherState
## Cloudy: softer light, drifting clouds with soft shadows, stronger and gustier wind.
@export var cloudy: WeatherState
## Chance a match is cloudy, 0 to 1 (--weather=clear|cloudy picks one).
@export_range(0.0, 1.0, 0.01) var cloudy_chance := 0.35

@export_group("Kite season")
## During a festival (the festival manager's dates): the wind x this ...
@export_range(0.5, 2.0, 0.01) var season_wind_scale := 1.15
## ... the gusts x this ...
@export_range(0.5, 3.0, 0.01) var season_gust_scale := 1.15
## ... and the gusts come this much more often.
@export_range(0.5, 3.0, 0.01) var season_frequency_scale := 1.1
## Out of season the wind is the location's own (x this): calmer than kite season.
@export_range(0.5, 2.0, 0.01) var off_season_wind_scale := 1.0
## Out of season a few far kites still fly (the festival brings dozens).
@export_range(0, 60) var off_season_kites_rooftop := 6
@export_range(0, 60) var off_season_kites_field := 4
## Their paper colours, in threes (body, top, tail): faded everyday kites.
@export var off_season_colors: PackedColorArray = []

@export_group("HUD warnings")
## The gust warning shows when the gust factor (wind now / its base) reaches this ...
@export_range(1.0, 3.0, 0.01) var gusty_factor := 1.3
## ... or the wind reaches this speed, m/s (at the wind's reference height).
@export_range(1.0, 40.0, 0.1) var strong_wind_speed := 12.0
## The light-wind hint shows when the wind is at or below this, m/s.
@export_range(0.0, 20.0, 0.1) var light_wind_speed := 5.0
## Seconds a condition must last before its warning shows (no flicker in a passing puff).
@export_range(0.0, 5.0, 0.05) var warn_after := 0.6
## Seconds the gust warning stays after the gust has passed.
@export_range(0.0, 10.0, 0.1) var warn_hold := 2.5
## The light-wind hint shows once a match, and again only when the wind stays light longer than
## this, s.
@export_range(1.0, 120.0, 1.0) var light_repeat_after := 20.0
## Seconds the light-wind hint stays up.
@export_range(1.0, 20.0, 0.5) var light_hint_seconds := 6.0


## The state with this id, or null.
func find(id: String) -> WeatherState:
	for s in [clear, cloudy]:
		if s and s.id == id:
			return s
	return null
