class_name AudioSettings
extends Resource
## Music and ambience (tuning/audio.tres): which tracks play where, and how loud each one is
## against the others. The player's own volumes are in Settings.

@export_group("Music")
## Menus, the kite shop and the result screen.
@export var menu_music: AudioStream
## The story, the walk to the spot and the gear check.
@export var calm_music: AudioStream
@export_range(-60.0, 6.0, 0.5) var menu_music_db := -14.0
@export_range(-60.0, 6.0, 0.5) var calm_music_db := -14.0
## How much quieter the music gets while a story line is up, dB.
@export_range(0.0, 40.0, 0.5) var talk_duck_db := 7.0
## The music stops for the fight (the wind and the lines are what you listen to).
@export var quiet_fight := true
## Seconds to fade between tracks, or to silence.
@export_range(0.1, 10.0, 0.1) var music_fade := 2.0

@export_group("Ambience")
## The layers over each location; the festival ones only play during a festival.
@export var rooftop: Array[AmbienceLayer] = []
@export var field: Array[AmbienceLayer] = []
## Seconds a layer's end overlaps its next start, so the loop has no seam.
@export_range(0.1, 10.0, 0.1) var loop_overlap := 3.0
## Seconds the ambience takes to come up at the start of a match.
@export_range(0.1, 10.0, 0.1) var ambience_fade := 2.0
## How much louder the wind layers get in a gust that doubles the wind, dB.
@export_range(0.0, 24.0, 0.5) var gust_db := 7.0

@export_group("Crowd at a festival")
## A cheer from the roofs around when a kite is cut.
@export var cheer: AudioStream
@export_range(-60.0, 6.0, 0.5) var cheer_db := -16.0
## Applause when someone wins.
@export var applause: AudioStream
@export_range(-60.0, 6.0, 0.5) var applause_db := -20.0
