class_name PlayerRecord
extends RefCounted
## One player's saved progress: XP and level, match stats, the last few matches, badges, the
## chosen kite and spool, which unlocks they have already seen, and a nosedive penalty carried
## into their next match. The Profile autoload keeps two of these (Player 1 and Player 2) in
## one save file.

## NO_CONTEST: an online match called off (the friend left, the link dropped): no result
## XP, but cuts and time up still count.
enum Outcome { WIN, DRAW, LOSS, NO_CONTEST }

const PROGRESSION: ProgressionSettings = preload("res://tuning/progression.tres")
const KITES: KiteCatalog = preload("res://tuning/kites.tres")
const SPOOLS: SpoolCatalog = preload("res://tuning/spools.tres")
## How many recent matches are kept for the profile chart.
const HISTORY_SIZE := 10
## Badges for the profile. "icon" is a file in assets/ui/icons.
const BADGES := [
	{"id": "first_win", "name": "First Win", "about": "Win a match", "icon": "trophy"},
	{"id": "first_cut", "name": "First Cut", "about": "Cut a rival's kite", "icon": "cut"},
	{"id": "hat_trick", "name": "Hat-trick", "about": "Cut 3 kites in one match", "icon": "flame"},
	{"id": "survivor", "name": "Survivor", "about": "Keep your kite up for 90 s in one fight", "icon": "clock"},
	{"id": "regular", "name": "Regular", "about": "Play 10 matches", "icon": "medal"},
	{"id": "collector", "name": "Collector", "about": "Unlock every kite", "icon": "kite"},
]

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
	var unlocked: Array[Resource] = []
	for k in KITES.kites:
		if not k.is_unlocked(old_xp) and k.is_unlocked(new_xp):
			unlocked.append(k)
	for s in SPOOLS.spools:
		if not s.is_unlocked(old_xp) and s.is_unlocked(new_xp):
			unlocked.append(s)
	report["unlocked"] = unlocked
	var earned: Array[Dictionary] = []
	var new_matches := matches + 1
	var new_wins := wins + (1 if outcome == Outcome.WIN else 0)
	var new_cuts := cuts + my_cuts
	var all_kites := true
	for k in KITES.kites:
		all_kites = all_kites and k.is_unlocked(new_xp)
	var checks := {
		"first_win": new_wins >= 1, "first_cut": new_cuts >= 1, "hat_trick": my_cuts >= 3,
		"survivor": survival >= 90.0, "regular": new_matches >= 10, "collector": all_kites}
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


func load_from(cfg: ConfigFile, section: String) -> void:
	xp = int(cfg.get_value(section, "xp", 0))
	matches = int(cfg.get_value(section, "matches", 0))
	wins = int(cfg.get_value(section, "wins", 0))
	losses = int(cfg.get_value(section, "losses", 0))
	draws = int(cfg.get_value(section, "draws", 0))
	cuts = int(cfg.get_value(section, "cuts", 0))
	best_survival = float(cfg.get_value(section, "best_survival", 0.0))
	total_survival = float(cfg.get_value(section, "total_survival", 0.0))
	kite_id = String(cfg.get_value(section, "kite", KITES.starter().id))
	spool_id = String(cfg.get_value(section, "spool", SPOOLS.starter().id))
	history.clear()
	for h in cfg.get_value(section, "history", []):
		if h is Dictionary:
			history.append(h)
	badges.clear()
	for b in cfg.get_value(section, "badges", []):
		badges[String(b)] = true
	seen.clear()
	for s in cfg.get_value(section, "seen", []):
		seen[String(s)] = true
	_mark_unlocked_seen(false)
	nosedive_penalty = float(cfg.get_value(section, "nosedive_penalty", 0.0))


## Everything free from the start counts as seen (only real unlocks get a "NEW" tag). With
## `all` true, everything unlocked right now counts as seen too (a fresh or migrated save).
func _mark_unlocked_seen(all := true) -> void:
	for k in KITES.kites:
		if k.xp_required == 0 or (all and k.is_unlocked(xp)):
			seen[k.id] = true
	for s in SPOOLS.spools:
		if s.xp_required == 0 or (all and s.is_unlocked(xp)):
			seen[s.id] = true
