class_name PlayerRecord
extends RefCounted
## One player's saved progress: XP and level, match stats, the last few matches, badges, the
## chosen kite and spool, which unlocks they have already seen, and a nosedive penalty carried
## into their next match. The Profile autoload keeps two of these (Player 1 and Player 2) in
## one save file. Player 1's can also come from their online account (apply_account()).

## NO_CONTEST: an online match called off (the friend left, the link dropped): no result
## XP, but cuts and time up still count.
enum Outcome { WIN, DRAW, LOSS, NO_CONTEST }

const PROGRESSION: ProgressionSettings = preload("res://tuning/progression.tres")
const KITES: KiteCatalog = preload("res://tuning/kites.tres")
const SPOOLS: SpoolCatalog = preload("res://tuning/spools.tres")
const WORKSHOP: WorkshopCatalog = preload("res://tuning/workshop.tres")
## How many recent matches are kept for the profile chart.
const HISTORY_SIZE := 10
## Badges for the profile. "icon" is a file in assets/ui/icons. The numbers in "about" come
## from tuning/progression.tres (badge_about()). The server awards the same badges
## (tools/nakama/modules/ghuri_profile.lua, ids in this order).
const BADGES := [
	{"id": "first_win", "name": "First Win", "about": "Win a match", "icon": "trophy"},
	{"id": "first_cut", "name": "First Cut", "about": "Cut a rival's kite", "icon": "cut"},
	{"id": "hat_trick", "name": "Hat-trick", "about": "Cut %d kites in one match", "icon": "flame"},
	{"id": "survivor", "name": "Survivor", "about": "Keep your kite up for %d s in one fight", "icon": "clock"},
	{"id": "regular", "name": "Regular", "about": "Play %d matches", "icon": "medal"},
	{"id": "collector", "name": "Collector", "about": "Unlock every kite", "icon": "kite"},
]
## Outcome names in the online account's records (tools/nakama/modules/ghuri_profile.lua).
const OUTCOME_NAMES := ["win", "draw", "loss", "none"]

var label := "Player 1"
var xp := 0
var matches := 0
var wins := 0
var losses := 0
var draws := 0
var cuts := 0
## Longest time one match kept this player's kite up, s.
var best_survival := 0.0
## All the time this player's kites have been up in fights, s.
var total_survival := 0.0
var kite_id := ""
var spool_id := ""
## Recent matches, oldest first: {"outcome", "cuts", "against", "survival", "xp"}.
var history: Array[Dictionary] = []
## Earned badge ids -> true.
var badges: Dictionary = {}
## Kite and spool ids whose unlock the player has already seen in the shop.
var seen: Dictionary = {}
## Handling lost in this player's next match after a nosedive crash (fraction).
var nosedive_penalty := 0.0
## The kite workshop build ({"frame", "paper", "tail"}; see WorkshopCatalog), put on whichever
## kite this player flies. Kept on this PC only, under the "workshop" key.
var workshop: Dictionary = WorkshopCatalog.STANDARD.duplicate()
## Kite-safety missions done (by id): each gives its XP once.
var missions: Dictionary = {}


func _init(player_label := "Player 1") -> void:
	label = player_label
	kite_id = KITES.starter().id
	spool_id = SPOOLS.starter().id
	_mark_unlocked_seen()


func level() -> int:
	return PROGRESSION.level_for_xp(xp)


## XP gained since the start of the current level, and the XP the level needs.
func level_progress() -> Vector2i:
	var lv := level()
	var start := PROGRESSION.xp_for_level(lv)
	if lv >= PROGRESSION.max_level:
		return Vector2i(1, 1)
	return Vector2i(xp - start, PROGRESSION.xp_for_level(lv + 1) - start)


func selected_kite() -> KiteType:
	var k := KITES.find(kite_id)
	return k if k.is_unlocked(xp) else KITES.starter()


## The kite this player flies: the chosen shop kite with their workshop build on it (the shop
## kite itself when the build changes nothing).
func built_kite() -> KiteType:
	return WORKSHOP.apply(selected_kite(), workshop, KITES, xp)


## Keeps a workshop build (anything unknown or locked goes back to standard).
func set_workshop(build: Dictionary) -> void:
	workshop = WORKSHOP.clean(build, KITES, xp)


func selected_spool() -> SpoolType:
	var s := SPOOLS.find(spool_id)
	return s if s.is_unlocked(xp) else SPOOLS.starter()


## The unlocked kite or spool is new to this player (show a "NEW" tag until they look at it).
func is_new(id: String) -> bool:
	return not seen.has(id)


func mark_seen(id: String) -> void:
	seen[id] = true


func has_badge(id: String) -> bool:
	return badges.has(id)


## The badge with this id ({} if there is none).
static func badge(id: String) -> Dictionary:
	for b in BADGES:
		if b["id"] == id:
			return b
	return {}


## A badge's description, with its number from tuning/progression.tres.
static func badge_about(b: Dictionary) -> String:
	var about := String(b.get("about", ""))
	match String(b.get("id", "")):
		"hat_trick":
			return about % PROGRESSION.hat_trick_cuts
		"survivor":
			return about % roundi(PROGRESSION.survivor_seconds)
		"regular":
			return about % PROGRESSION.regular_matches
	return about


## Kites and spools that unlock between these two XP totals.
static func unlocks_between(old_xp: int, new_xp: int) -> Array[Resource]:
	var out: Array[Resource] = []
	for k in KITES.kites:
		if not k.is_unlocked(old_xp) and k.is_unlocked(new_xp):
			out.append(k)
	for s in SPOOLS.spools:
		if not s.is_unlocked(old_xp) and s.is_unlocked(new_xp):
			out.append(s)
	return out


## XP a finished match is worth for this player, by part: {"result", "cuts", "survival",
## "snaps", "total"}. `early_snaps` counts this player's lines cut too soon on a
## glass-coated spool.
func xp_for_match(outcome: Outcome, my_cuts: int, survival: float, early_snaps := 0,
		spool: SpoolType = null) -> Dictionary:
	var p := PROGRESSION
	var from_result := 0
	match outcome:
		Outcome.WIN:
			from_result = p.xp_win
		Outcome.DRAW:
			from_result = p.xp_draw
		Outcome.LOSS:
			from_result = p.xp_loss
	var from_cuts := my_cuts * p.xp_per_cut
	var from_survival := roundi(survival * p.xp_per_survival_second)
	var penalty := early_snaps * (spool.early_snap_xp if spool else 0)
	var total := maxi(from_result + from_cuts + from_survival - penalty, 0)
	return {"result": from_result, "cuts": from_cuts, "survival": from_survival, "snaps": -penalty,
		"total": total}


## Adds a finished match. Returns the XP breakdown plus "old_xp", "new_xp", "old_level",
## "new_level", "unlocked" (kites and spools newly unlocked), "badges" (newly earned badge
## dictionaries). Changes this record only when `apply` is true.
func record(outcome: Outcome, my_cuts: int, against: int, survival: float, early_snaps: int,
		spool: SpoolType, apply: bool) -> Dictionary:
	var report := xp_for_match(outcome, my_cuts, survival, early_snaps, spool)
	var old_xp := xp
	var new_xp := old_xp + int(report["total"])
	report["old_xp"] = old_xp
	report["old_level"] = level()
	report["new_xp"] = new_xp
	report["new_level"] = PROGRESSION.level_for_xp(new_xp)
	report["unlocked"] = unlocks_between(old_xp, new_xp)
	var earned: Array[Dictionary] = []
	var new_matches := matches + 1
	var new_wins := wins + (1 if outcome == Outcome.WIN else 0)
	var new_cuts := cuts + my_cuts
	var all_kites := true
	for k in KITES.regular():
		all_kites = all_kites and k.is_unlocked(new_xp)
	var p := PROGRESSION
	var checks := {
		"first_win": new_wins >= 1, "first_cut": new_cuts >= 1, "hat_trick": my_cuts >= p.hat_trick_cuts,
		"survivor": survival >= p.survivor_seconds, "regular": new_matches >= p.regular_matches,
		"collector": all_kites}
	for b in BADGES:
		if checks.get(b["id"], false) and not badges.has(b["id"]):
			earned.append(b)
	report["badges"] = earned
	if apply:
		xp = new_xp
		matches = new_matches
		wins = new_wins
		match outcome:
			Outcome.LOSS:
				losses += 1
			Outcome.DRAW:
				draws += 1
		cuts = new_cuts
		best_survival = maxf(best_survival, survival)
		total_survival += survival
		history.append({"outcome": int(outcome), "cuts": my_cuts, "against": against,
			"survival": survival, "xp": int(report["total"])})
		while history.size() > HISTORY_SIZE:
			history.pop_front()
		for b in earned:
			badges[b["id"]] = true
	return report


## A safety mission done: `reward` XP the first time (none again). Returns {"total", "old_xp",
## "new_xp", "old_level", "new_level", "unlocked", "badges", "repeat"}. `apply` false only
## works it out.
func complete_mission(mission_id: String, reward: int, apply := true) -> Dictionary:
	var repeat := missions.has(mission_id)
	var gain := 0 if repeat else maxi(reward, 0)
	var old_xp := xp
	var no_badges: Array[Dictionary] = []
	var report := {"total": gain, "old_xp": old_xp, "new_xp": old_xp + gain, "old_level": level(),
		"new_level": PROGRESSION.level_for_xp(old_xp + gain), "unlocked": unlocks_between(old_xp, old_xp + gain),
		"badges": no_badges, "repeat": repeat}
	if apply and not repeat:
		xp += gain
		missions[mission_id] = true
	return report


## This player's totals, for an online account that takes over the matches played on this
## PC before there was one (a "carry" entry, sent once).
func carry_totals() -> Dictionary:
	return {"xp": xp, "matches": matches, "wins": wins, "losses": losses, "draws": draws, "cuts": cuts,
		"best_survival": best_survival, "total_survival": total_survival, "badges": badges.keys(),
		"missions": missions.keys()}


## Adds totals carried from another record (carry_totals()) as the server does: the counts add
## up, the best time is the better one, the badges join.
func add_totals(c: Dictionary) -> void:
	xp += int(c.get("xp", 0))
	matches += int(c.get("matches", 0))
	wins += int(c.get("wins", 0))
	losses += int(c.get("losses", 0))
	draws += int(c.get("draws", 0))
	cuts += int(c.get("cuts", 0))
	best_survival = maxf(best_survival, float(c.get("best_survival", 0.0)))
	total_survival += float(c.get("total_survival", 0.0))
	var b: Variant = c.get("badges", [])
	if b is Array:
		for id in b:
			badges[String(id)] = true
	var m: Variant = c.get("missions", [])
	if m is Array:
		for id in m:
			missions[str(id)] = true


## Takes over the progress kept on the online account (the server's profile/progress): XP,
## stats, recent matches, badges and the chosen kite and spool. What only matters on this PC
## stays: which unlocks have been seen, a nosedive penalty for the next match and the workshop
## build. (An empty
## list can arrive from the server as {}.)
func apply_account(d: Dictionary) -> void:
	xp = maxi(int(d.get("xp", 0)), 0)
	matches = int(d.get("matches", 0))
	wins = int(d.get("wins", 0))
	losses = int(d.get("losses", 0))
	draws = int(d.get("draws", 0))
	cuts = int(d.get("cuts", 0))
	best_survival = float(d.get("best_survival", 0.0))
	total_survival = number(d.get("total_survival", 0.0))
	kite_id = text(d.get("kite", KITES.starter().id), KITES.starter().id)
	spool_id = text(d.get("spool", SPOOLS.starter().id), SPOOLS.starter().id)
	history.clear()
	var h: Variant = d.get("history", [])
	if h is Array:
		for e: Variant in h:
			if e is Dictionary:
				history.append(history_entry(e))
	badges.clear()
	var b: Variant = d.get("badges", [])
	if b is Array:
		for id: Variant in b:
			badges[String(id)] = true
	missions.clear()
	var m: Variant = d.get("missions", [])
	if m is Array:
		for id: Variant in m:
			missions[str(id)] = true
	_mark_unlocked_seen(false)


func reset() -> void:
	xp = 0
	matches = 0
	wins = 0
	losses = 0
	draws = 0
	cuts = 0
	best_survival = 0.0
	total_survival = 0.0
	kite_id = KITES.starter().id
	spool_id = SPOOLS.starter().id
	history.clear()
	badges.clear()
	seen.clear()
	nosedive_penalty = 0.0
	workshop = WorkshopCatalog.STANDARD.duplicate()
	missions.clear()
	_mark_unlocked_seen()


func save_to(cfg: ConfigFile, section: String) -> void:
	cfg.set_value(section, "xp", xp)
	cfg.set_value(section, "matches", matches)
	cfg.set_value(section, "wins", wins)
	cfg.set_value(section, "losses", losses)
	cfg.set_value(section, "draws", draws)
	cfg.set_value(section, "cuts", cuts)
	cfg.set_value(section, "best_survival", best_survival)
	cfg.set_value(section, "total_survival", total_survival)
	cfg.set_value(section, "kite", kite_id)
	cfg.set_value(section, "spool", spool_id)
	cfg.set_value(section, "history", history)
	cfg.set_value(section, "badges", badges.keys())
	cfg.set_value(section, "seen", seen.keys())
	cfg.set_value(section, "nosedive_penalty", nosedive_penalty)
	cfg.set_value(section, "workshop", workshop)
	cfg.set_value(section, "missions", missions.keys())


func load_from(cfg: ConfigFile, section: String) -> void:
	xp = maxi(whole(cfg.get_value(section, "xp", 0)), 0)
	matches = maxi(whole(cfg.get_value(section, "matches", 0)), 0)
	wins = maxi(whole(cfg.get_value(section, "wins", 0)), 0)
	losses = maxi(whole(cfg.get_value(section, "losses", 0)), 0)
	draws = maxi(whole(cfg.get_value(section, "draws", 0)), 0)
	cuts = maxi(whole(cfg.get_value(section, "cuts", 0)), 0)
	best_survival = maxf(number(cfg.get_value(section, "best_survival", 0.0)), 0.0)
	total_survival = maxf(number(cfg.get_value(section, "total_survival", 0.0)), 0.0)
	kite_id = text(cfg.get_value(section, "kite", KITES.starter().id), KITES.starter().id)
	spool_id = text(cfg.get_value(section, "spool", SPOOLS.starter().id), SPOOLS.starter().id)
	history.clear()
	var h_list: Variant = cfg.get_value(section, "history", [])
	if h_list is Array:
		for h: Variant in h_list:
			if h is Dictionary:
				history.append(history_entry(h))
	badges.clear()
	var b_list: Variant = cfg.get_value(section, "badges", [])
	if b_list is Array:
		for b: Variant in b_list:
			badges[str(b)] = true
	seen.clear()
	var s_list: Variant = cfg.get_value(section, "seen", [])
	if s_list is Array:
		for s: Variant in s_list:
			seen[str(s)] = true
	_mark_unlocked_seen(false)
	nosedive_penalty = clampf(number(cfg.get_value(section, "nosedive_penalty", 0.0)), 0.0, 1.0)
	var w: Variant = cfg.get_value(section, "workshop", {})
	workshop = w.duplicate() if w is Dictionary else WorkshopCatalog.STANDARD.duplicate()
	for key: String in WorkshopCatalog.STANDARD:
		var fallback: Variant = WorkshopCatalog.STANDARD[key]
		if fallback is int:
			workshop[key] = whole(workshop.get(key, fallback), fallback)
		elif fallback is float:
			workshop[key] = number(workshop.get(key, fallback), fallback)
		else:
			workshop[key] = text(workshop.get(key, ""), fallback)
	missions.clear()
	var m: Variant = cfg.get_value(section, "missions", [])
	if m is Array:
		for id: Variant in m:
			missions[str(id)] = true


## A saved whole number, or `fallback` when the save holds something else (a broken or
## hand-edited file never stops the load).
static func whole(v: Variant, fallback := 0) -> int:
	if v is int or v is float:
		return int(v)
	if v is String and (v as String).is_valid_int():
		return (v as String).to_int()
	return fallback


## A saved number, or `fallback` (see whole()).
static func number(v: Variant, fallback := 0.0) -> float:
	if v is int or v is float:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return fallback


## A saved true or false, or `fallback` (see whole()).
static func flag(v: Variant, fallback := false) -> bool:
	return bool(v) if v is bool or v is int else fallback


## One match of the history with every field there and of its type (a broken file, or the
## server's copy).
static func history_entry(e: Dictionary) -> Dictionary:
	return {"outcome": whole(e.get("outcome", 0)), "cuts": whole(e.get("cuts", 0)),
		"against": whole(e.get("against", 0)), "survival": number(e.get("survival", 0.0)),
		"xp": whole(e.get("xp", 0))}


## A saved text value, or `fallback` when it is something else (a broken file).
static func text(v: Variant, fallback := "") -> String:
	return String(v) if v is String or v is StringName else fallback


## Everything free from the start counts as seen (only real unlocks get a "NEW" tag). With
## `all` true, everything unlocked right now counts as seen too (a fresh or migrated save).
func _mark_unlocked_seen(all := true) -> void:
	for k in KITES.kites:
		if k.festival != "":
			continue  # a festival's kites are NEW the first time they open
		if k.xp_required == 0 or (all and k.is_unlocked(xp)):
			seen[k.id] = true
	for s in SPOOLS.spools:
		if s.xp_required == 0 or (all and s.is_unlocked(xp)):
			seen[s.id] = true
