@tool
class_name SafetyMission
extends Resource
## One kite-safety mission (tuning/safety.tres): where it is flown, what it asks and what it
## says at the end. The rules for each kind are in SafetyMatch; their numbers are in
## SafetySettings.

enum Kind {
	## Fly for a while without the kite or its line coming near the power lines.
	POWER_LINE,
	## Fly near the homes for a while without the kite going too high.
	LOW_NEAR_HOMES,
	## Land the kite before too many people come up onto the roof.
	CLEAR_ROOF,
	## Let out line, then land in the open part of the roof without touching a roof or wall.
	SAFE_LANDING,
}

## Saved in the profile once the mission is done. Keep it stable once released.
@export var id := ""
## The mission's name (English), on its card and its plate.
@export var title := ""
## One line: what to do.
@export_multiline var goal := ""
@export var kind := Kind.POWER_LINE
## Where it is flown: "rooftop" or "field".
@export var location := "rooftop"
## The wind's heading is turned by this much from the location's own (degrees, positive toward
## the flyer's right as they face downwind), so the hazard lies downwind.
@export_range(-120.0, 120.0, 1.0) var wind_turn_deg := 0.0

@export_group("Messages")
## Said when the mission is done.
@export_multiline var success_text := ""
## Said when the attempt ends on the mission's own rule (the wires, the height, the crowd, a
## roof or wall touched).
@export_multiline var fail_text := ""
## Said when the kite crashes.
@export_multiline var crash_text := "Your kite crashed. Try again."
## Said when the kite comes down in the wrong place (Safe Landing: outside the open area).
@export_multiline var miss_text := ""
