class_name AmbienceLayer
extends Resource
## One looping layer of a location's ambience (wind, birds, people far off).

## When it plays: always, only when no festival is on, or during one festival.
enum When { ALWAYS, NO_FESTIVAL, FESTIVAL }

@export var stream: AudioStream
@export_range(-60.0, 12.0, 0.5) var volume_db := 0.0
## Louder by this much during a festival, dB.
@export_range(-40.0, 40.0, 0.5) var festival_db := 0.0
@export var plays := When.ALWAYS
## With `plays` FESTIVAL: only this festival (its id). Empty: any.
@export var festival := ""
## It rises and falls with the gusts.
@export var is_wind := false
## People: played through the Crowd bus (low-passed, so it stays far off).
@export var is_crowd := false


func plays_during(event: FestivalEvent) -> bool:
	match plays:
		When.NO_FESTIVAL:
			return event == null
		When.FESTIVAL:
			return event != null and (festival == "" or festival == event.id)
	return true
