class_name RivalryBoard
extends RefCounted
## The neighbourhood rivalry board: this week's most cuts, longest flight, most wins and best
## recovery, area against area. Each player picks an area (Player 1 and Player 2); their own
## numbers this week stand for it. The other areas are AI neighbourhoods, seeded per week from
## the week's start date, and labelled as AI on the board.
##
## A week starts on Monday by this PC's date (with any --date pretend). `roll()` starts a new
## board when the Monday changes: the players' numbers go back to zero and last week's place
## is kept for the "Your area" card. Kept on this PC in the profile's "rivalry" section
## (Profile saves it); the online hook is RivalryLeaderboard.

const SETTINGS: RivalrySettings = preload("res://tuning/rivalry.tres")
const DAY := 86400
## The four boards. `higher`: a bigger number is better. `seconds`: shown as time.
const CATEGORIES := [
	{"id": "cuts", "name": "Most cuts", "higher": true, "seconds": false},
	{"id": "longest_flight", "name": "Longest flight", "higher": true, "seconds": true},
	{"id": "wins", "name": "Most wins", "higher": true, "seconds": false},
	{"id": "best_recovery", "name": "Best recovery", "higher": false, "seconds": true},
]

## The Monday this board is for, "YYYY-MM-DD" ("" before the first roll).
var week_start := ""
## Each player's area ("" = the default from the settings): Player 1, Player 2.
var areas: Array[String] = ["", ""]
## Each player's numbers this week.
var mine: Array[Dictionary] = [_empty(), _empty()]
## Each player's place when last week ended ({} if they have none): week_start, area, rank,
## of, title.
var last_week: Array[Dictionary] = [{}, {}]


## The Monday of the week holding this time (unix seconds, local time), as "YYYY-MM-DD".
static func monday_of(now: float) -> String:
	var day := floori(now / DAY)
	var monday := day - posmod(day + 3, 7)  # 1 January 1970 was a Thursday
	return Time.get_date_string_from_unix_time(monday * DAY)


## How far through its week this time is, 0 (Monday 00:00) to 1 (Sunday 24:00).
static func week_progress(now: float) -> float:
	var day := floori(now / DAY)
	var monday := day - posmod(day + 3, 7)
	return clampf((now - monday * DAY) / (7.0 * DAY), 0.0, 1.0)


## Starts this week's board if the Monday has changed (true when it did). Last week's places
## are kept, with the AI areas as they finished their week.
func roll(now: float) -> bool:
	var monday := monday_of(now)
	if monday == week_start:
		return false
	if week_start != "":
		var old := rows(1.0)
		for slot in 2:
			var st := _standing_in(old, slot)
			last_week[slot] = {} if mine[slot]["matches"] == 0 else {"week_start": week_start,
				"area": st["area"], "rank": st["rank"], "of": st["of"], "title": st["title"]}
	week_start = monday
	mine = [_empty(), _empty()]
	return true


## A player's area (their pick, else the default).
func area_of(slot: int) -> String:
	var a := areas[slot]
	if a != "" and SETTINGS.areas.has(a):
		return a
	var d := SETTINGS.default_areas.x if slot == 0 else SETTINGS.default_areas.y
	return SETTINGS.areas[clampi(d, 0, SETTINGS.areas.size() - 1)] if not SETTINGS.areas.is_empty() else ""


## True once this player picked an area (not the default).
func has_picked(slot: int) -> bool:
	return areas[slot] != "" and SETTINGS.areas.has(areas[slot])


func set_area(slot: int, area: String) -> void:
	if SETTINGS.areas.has(area):
		areas[slot] = area


## Adds one finished match to a player's week.
func add_match(slot: int, cuts: int, won: bool, longest_flight: float, best_recovery: float) -> void:
	var m := mine[slot]
	m["matches"] = int(m["matches"]) + 1
	m["cuts"] = int(m["cuts"]) + cuts
	m["wins"] = int(m["wins"]) + (1 if won else 0)
	m["longest_flight"] = maxf(float(m["longest_flight"]), longest_flight)
	if best_recovery > 0.0 and (float(m["best_recovery"]) < 0.0 or best_recovery < float(m["best_recovery"])):
		m["best_recovery"] = best_recovery


## Every area on the board: the players' (Player 2's once they picked one or played this
## week; two players in one area count together), then the AI neighbourhoods at `progress`
## through the week. Each row: area, ai, slots, and the four numbers (best_recovery -1: none).
func rows(progress: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_area := {}
	for slot in 2:
		if slot == 1 and not has_picked(1) and int(mine[1]["matches"]) == 0:
			continue
		var a := area_of(slot)
		var m := mine[slot]
		if by_area.has(a):
			var r: Dictionary = by_area[a]
			r["slots"].append(slot)
			r["cuts"] += int(m["cuts"])
			r["wins"] += int(m["wins"])
			r["longest_flight"] = maxf(r["longest_flight"], float(m["longest_flight"]))
			var rec := float(m["best_recovery"])
			if rec > 0.0 and (r["best_recovery"] < 0.0 or rec < r["best_recovery"]):
				r["best_recovery"] = rec
			continue
		var row := {"area": a, "ai": false, "slots": [slot], "cuts": int(m["cuts"]), "wins": int(m["wins"]),
			"longest_flight": float(m["longest_flight"]), "best_recovery": float(m["best_recovery"])}
		by_area[a] = row
		out.append(row)
	for a in SETTINGS.areas:
		if not by_area.has(a):
			out.append(ai_entry(a, week_start, progress))
	return out


## An AI neighbourhood's numbers this week: the same every time for one week and area, the
## cuts and wins growing as the week goes on.
static func ai_entry(area: String, week: String, progress: float) -> Dictionary:
	var s := SETTINGS
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s" % [week, area])
	var share := lerpf(s.ai_monday_share, 1.0, clampf(progress, 0.0, 1.0))
	var cuts := rng.randi_range(s.ai_cuts.x, s.ai_cuts.y)
	var wins := rng.randi_range(s.ai_wins.x, s.ai_wins.y)
	var flight := snappedf(rng.randf_range(s.ai_longest_flight.x, s.ai_longest_flight.y), 0.1)
	var recovery := snappedf(rng.randf_range(s.ai_best_recovery.x, s.ai_best_recovery.y), 0.1)
	var has_recovery := rng.randf() < s.ai_recovery_chance
	return {"area": area, "ai": true, "slots": [], "cuts": roundi(cuts * share), "wins": roundi(wins * share),
		"longest_flight": flight, "best_recovery": recovery if has_recovery else -1.0}


## The rows in order for one category (best first). A row with no number (a recovery that
## never happened) goes last; ties put the players first, then go by name.
static func ranked(list: Array[Dictionary], category: String) -> Array[Dictionary]:
	var higher := true
	for c in CATEGORIES:
		if c["id"] == category:
			higher = c["higher"]
	var out := list.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va := float(a[category])
		var vb := float(b[category])
		var none_a := not higher and va < 0.0
		var none_b := not higher and vb < 0.0
		if none_a != none_b:
			return none_b
		if not is_equal_approx(va, vb) and not none_a:
			return va > vb if higher else va < vb
		if a["ai"] != b["ai"]:
			return not a["ai"]
		return String(a["area"]) < String(b["area"]))
	return out


## Where a player's area stands this week: area, rank (overall, 1 = first), of (areas on the
## board), title, and ranks (its place on each board).
func standing(slot: int, progress: float) -> Dictionary:
	return _standing_in(rows(progress), slot)


func _standing_in(list: Array[Dictionary], slot: int) -> Dictionary:
	var place := {}
	for row in list:
		place[row["area"]] = 0
	var ranks_by_area := {}
	for c in CATEGORIES:
		var order := ranked(list, c["id"])
		for i in order.size():
			var a: String = order[i]["area"]
			place[a] += i + 1
			if not ranks_by_area.has(a):
				ranks_by_area[a] = {}
			ranks_by_area[a][c["id"]] = i + 1
	var overall := list.duplicate()
	overall.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if place[a["area"]] != place[b["area"]]:
			return place[a["area"]] < place[b["area"]]
		if a["cuts"] != b["cuts"]:
			return a["cuts"] > b["cuts"]
		if a["wins"] != b["wins"]:
			return a["wins"] > b["wins"]
		if a["ai"] != b["ai"]:
			return not a["ai"]
		return String(a["area"]) < String(b["area"]))
	var area := area_of(slot)
	var rank := 1
	for i in overall.size():
		if overall[i]["area"] == area:
			rank = i + 1
	return {"area": area, "rank": rank, "of": overall.size(), "title": SETTINGS.title_for(rank),
		"ranks": ranks_by_area.get(area, {})}


func save_to(cfg: ConfigFile, section: String) -> void:
	cfg.set_value(section, "week_start", week_start)
	cfg.set_value(section, "areas", areas)
	cfg.set_value(section, "mine", mine)
	cfg.set_value(section, "last_week", last_week)


func load_from(cfg: ConfigFile, section: String) -> void:
	week_start = PlayerRecord.text(cfg.get_value(section, "week_start", ""))
	var a: Variant = cfg.get_value(section, "areas", [])
	areas = ["", ""]
	if a is Array:
		for i in mini((a as Array).size(), 2):
			areas[i] = PlayerRecord.text(a[i])
	var m: Variant = cfg.get_value(section, "mine", [])
	mine = [_empty(), _empty()]
	if m is Array:
		for i in mini((m as Array).size(), 2):
			if m[i] is Dictionary:
				for k: String in mine[i].keys():
					var v: Variant = (m[i] as Dictionary).get(k, mine[i][k])
					var d: Variant = mine[i][k]
					if typeof(v) == typeof(d):
						mine[i][k] = v
					elif (v is int or v is float) and (d is int or d is float):
						mine[i][k] = int(v) if d is int else float(v)
					# anything else (a broken file) keeps the default
	var l: Variant = cfg.get_value(section, "last_week", [])
	last_week = [{}, {}]
	if l is Array:
		for i in mini((l as Array).size(), 2):
			if l[i] is Dictionary:
				last_week[i] = l[i]


## A value for the board: "12", or a time "1:05" / "9.4 s" ("-" for none).
static func value_text(category: String, v: float) -> String:
	if category == "best_recovery":
		return "-" if v < 0.0 else "%.1f s" % v
	if category == "longest_flight":
		var s := roundi(v)
		return "%d:%02d" % [s / 60, s % 60]
	return str(roundi(v))


static func _empty() -> Dictionary:
	return {"matches": 0, "cuts": 0, "wins": 0, "longest_flight": 0.0, "best_recovery": -1.0}
