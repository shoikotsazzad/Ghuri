@tool
class_name FestivalCalendar
extends Resource
## Every festival of the year (tuning/festivals.tres). The Festivals autoload reads it.

@export var events: Array[FestivalEvent] = []
## The main menu's banner starts counting down this many days before a festival.
@export_range(0, 60) var announce_days := 14
## The distance of the kites in a festival's sky, m (nearest, farthest).
@export var sky_distance := Vector2(150.0, 300.0)
## How high they fly, degrees above the horizon (lowest, highest).
@export var sky_elevation_deg := Vector2(5.0, 24.0)
## How far to each side of downwind they spread, degrees.
@export_range(10.0, 180.0, 1.0) var sky_spread_deg := 100.0
## Their size on screen: width as a fraction of their distance (smallest, biggest).
@export var sky_size := Vector2(0.012, 0.022)

## How far they fade into the haze: this share of the location's own fog strength.
@export_range(0.0, 1.0, 0.01) var sky_haze := 0.42


func find(id: String) -> FestivalEvent:
	for e in events:
		if e and e.id == id:
			return e
	return null
