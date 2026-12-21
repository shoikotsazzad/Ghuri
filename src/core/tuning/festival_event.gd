@tool
class_name FestivalEvent
extends Resource
## One festival in the calendar (tuning/festivals.tres): when it comes round each year, what
## its banner says, how each location looks while it's on, and the kites in its sky. Its own
## kites are the ones in tuning/kites.tres whose `festival` is this id.

## Kites belong to a festival by this id. Keep it stable once released.
@export var id := ""
## Name on the banner and in the shop (English).
@export var display_name := ""
## One short line under the name on the banner.
@export var tagline := ""

@export_group("Dates")
## The first day (from 00:00 on the player's own clock).
@export_range(1, 12) var start_month := 1
@export_range(1, 31) var start_day := 1
## How many days it lasts, the first day included. It may run over the new year.
@export_range(1, 120) var days := 7

@export_group("Look")
## The banner's accent colour.
@export var color := Color("f2a65a")
## How each location looks during the festival. Empty keeps the usual look.
@export var look_rooftop: LookSettings
@export var look_field: LookSettings

@export_group("Kites in the sky")
## Far kites flying over each location (looks only; they never join the fight).
@export_range(0, 200) var sky_kites_rooftop := 30
@export_range(0, 200) var sky_kites_field := 15
## Their paper colours, in threes: body, top, tail flap, and so on.
@export var sky_colors: PackedColorArray = []


## Unix time (on the player's own clock) of 00:00 on the first day in `year`.
func start_in(year: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict(
		{"year": year, "month": start_month, "day": start_day, "hour": 0, "minute": 0, "second": 0}))


## 00:00 after the last day of the one that starts in `year`.
func end_in(year: int) -> int:
	return start_in(year) + days * 86400


## The start of the festival going on at `now` (own-clock unix time), or -1. One that began
## last year may still be going.
func current_start(now: float) -> int:
	var year: int = Time.get_datetime_dict_from_unix_time(int(now))["year"]
	for y in [year, year - 1]:
		if now >= start_in(y) and now < end_in(y):
			return start_in(y)
	return -1


## The next start after `now`.
func next_start(now: float) -> int:
	var year: int = Time.get_datetime_dict_from_unix_time(int(now))["year"]
	return start_in(year) if now < start_in(year) else start_in(year + 1)


func look_for(location_id: String) -> LookSettings:
	return look_field if location_id == "field" else look_rooftop


func sky_kites_for(location_id: String) -> int:
	return sky_kites_field if location_id == "field" else sky_kites_rooftop
