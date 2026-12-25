@tool
class_name SafetySettings
extends Resource
## The kite-safety missions (the Safety tab next to the story) and every number their rules
## use. A mission is optional: it never stands in the way of a match. The first time each is
## done it gives `xp_reward` XP through the profile, as a match does.

## The missions, in the order the Safety tab lists them.
@export var missions: Array[SafetyMission] = []
## XP for doing a mission for the first time (once per mission).
@export_range(0, 500, 1) var xp_reward := 25
## How long the result card waits after the end before it shows, s.
@export_range(0.0, 5.0, 0.1) var result_delay := 1.2

@export_group("Power lines")
## How long the kite must fly (in the air) without coming near the wires, s.
@export_range(5.0, 180.0, 1.0) var power_fly_seconds := 45.0
## The power-line zone: any part of the kite or its line this close to a wire ends the attempt, m.
@export_range(0.5, 10.0, 0.1) var wire_zone_radius := 4.0
## Closer than this, the plate warns that the wires are close, m.
@export_range(1.0, 30.0, 0.5) var wire_warn_distance := 9.0
## The wires hang from the ends of each pole's cross-arm: how far in from each end, m.
@export_range(0.0, 1.0, 0.01) var wire_inset := 0.15
## How far each wire sags in the middle of a span, m.
@export_range(0.0, 3.0, 0.05) var wire_sag := 0.6
## How thick the wires are drawn, m.
@export_range(0.005, 0.1, 0.005) var wire_radius := 0.025
@export var wire_color := Color("2b2a2e")

@export_group("Homes")
## The kite may not fly higher than this above the ground near the homes, m.
@export_range(5.0, 100.0, 0.5) var homes_height_limit := 25.0
## "Near the homes": within this (flat) distance of a house's walls, m.
@export_range(5.0, 100.0, 0.5) var homes_radius := 30.0
## How long the kite must fly near the homes, s.
@export_range(5.0, 180.0, 1.0) var homes_fly_seconds := 30.0
## The plate warns this far below the height limit, m.
@export_range(0.0, 10.0, 0.5) var homes_warn_margin := 3.0

@export_group("Crowd")
## People this close to the flyer count as standing near them, m.
@export_range(5.0, 50.0, 0.5) var crowd_radius := 20.0
## More people than this near the flyer ends the attempt.
@export_range(1, 10) var crowd_limit := 3
## People who come up the stairs, one after another (the neighbour already up there counts too).
@export_range(1, 6) var crowd_visitors := 3
## The first comes up this long after the kite is flying, s.
@export_range(0.0, 120.0, 1.0) var crowd_first_arrival := 12.0
## Then one more every this many seconds, s.
@export_range(1.0, 120.0, 1.0) var crowd_arrival_gap := 12.0
## How fast they walk, m/s.
@export_range(0.3, 3.0, 0.05) var visitor_walk_speed := 1.1
## The kite must have this much line out before it counts as flying, m.
@export_range(0.0, 100.0, 1.0) var crowd_min_line := 20.0

@export_group("Safe landing")
## The kite must have had this much line out before the landing counts, m.
@export_range(5.0, 100.0, 1.0) var landing_min_line := 25.0
## The open area is the roof floor in front of the clothes line, kept this far from walls, m.
@export_range(0.0, 3.0, 0.05) var landing_zone_inset := 1.0
## A touch this close to the roof floor's height counts as on the floor, m.
@export_range(0.05, 3.0, 0.05) var landing_floor_tolerance := 1.2
## The open area's outline on the roof.
@export var zone_color := Color(0.36, 0.78, 0.74, 0.85)
## How wide the outline is drawn, m.
@export_range(0.02, 0.5, 0.01) var zone_line_width := 0.09


## The mission with this id, or null.
func find(mission_id: String) -> SafetyMission:
	for m in missions:
		if m.id == mission_id:
			return m
	return null
