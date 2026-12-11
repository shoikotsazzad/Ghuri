extends Node
## Saved progress and settings (autoload "Profile"), in user://profile.cfg (Godot's
## ConfigFile). Two player records share the file: Player 1 (the single-player profile) and
## Player 2 (the second player in a local two-player match). Each has XP and level, match
## stats, recent matches, badges, the chosen kite and spool and a nosedive penalty for their
## next match (PlayerRecord). Settings are shared.
##
## The short names (xp, wins, kite_id, selected_kite()...) are Player 1's, so single-player
## code reads the profile as before. Menus and the result screens read and change it.
## Gameplay code only asks which kite and spool a player flies (through Game).

signal changed

const SAVE_PATH := "user://profile.cfg"
## Save format. 1 = the Sprint 3B file (one player, sections progress/kites/settings).
const SAVE_VERSION := 2
const PROGRESSION: ProgressionSettings = preload("res://tuning/progression.tres")
const KITES: KiteCatalog = preload("res://tuning/kites.tres")
const SPOOLS: SpoolCatalog = preload("res://tuning/spools.tres")

var players: Array[PlayerRecord] = [PlayerRecord.new("Player 1"), PlayerRecord.new("Player 2")]

# Player 1, under the names the rest of the game has always used.
var xp: int:
	get: return players[0].xp
	set(v): players[0].xp = v
var matches: int:
	get: return players[0].matches
var wins: int:
	get: return players[0].wins
var losses: int:
	get: return players[0].losses
var draws: int:
	get: return players[0].draws
var cuts: int:
	get: return players[0].cuts
var best_survival: float:
	get: return players[0].best_survival
var total_survival: float:
	get: return players[0].total_survival
var kite_id: String:
	get: return players[0].kite_id
	set(v): players[0].kite_id = v

# Settings.
var master_volume := 1.0
var fullscreen := false
var show_hints := true
## Skip the walk to the spot before a match (straight to the gear check).
var skip_walk := false


func _ready() -> void:
	load_profile()
	if Game.flags.has("dev-xp"):  # dev: pretend to have this much XP (never saved)
		xp = int(Game.flags["dev-xp"])
		players[1].xp = int(Game.flags["dev-xp"])
	apply_settings()


## Player 1 or 2 (index 0 or 1).
func player(index: int) -> PlayerRecord:
	return players[clampi(index, 0, players.size() - 1)]


func level() -> int:
	return players[0].level()


## XP gained since the start of the current level, and the XP the level needs (Player 1).
func level_progress() -> Vector2i:
	return players[0].level_progress()


func selected_kite() -> KiteType:
	return players[0].selected_kite()


func selected_spool() -> SpoolType:
	return players[0].selected_spool()


## Choose a kite for a player. Locked kites can't be chosen.
func select_kite(k: KiteType, index := 0) -> bool:
	var p := player(index)
	if k == null or not k.is_unlocked(p.xp):
		return false
	p.kite_id = k.id
	p.mark_seen(k.id)
	save_profile()
	changed.emit()
	return true


## Choose a spool for a player. Locked spools can't be chosen.
func select_spool(s: SpoolType, index := 0) -> bool:
	var p := player(index)
	if s == null or not s.is_unlocked(p.xp):
		return false
	p.spool_id = s.id
	p.mark_seen(s.id)
	save_profile()
	changed.emit()
	return true


## The player has seen this unlock in the shop (clears its NEW tag).
func mark_seen(id: String, index := 0) -> void:
	var p := player(index)
	if p.is_new(id):
		p.mark_seen(id)
		save_profile()


## XP a finished match is worth to Player 1, by part: {"result", "cuts", "survival", "snaps",
## "total"}.
func xp_for_match(result: Match.Result, player_cuts: int, survival: float, early_snaps := 0) -> Dictionary:
	return players[0].xp_for_match(outcome_for(result, 0), player_cuts, survival, early_snaps, selected_spool())


## A match result seen by one player (index 0 = the player / player 1).
static func outcome_for(result: Match.Result, index: int) -> PlayerRecord.Outcome:
	match result:
		Match.Result.PLAYER_WIN:
			return PlayerRecord.Outcome.WIN if index == 0 else PlayerRecord.Outcome.LOSS
		Match.Result.RIVAL_WIN:
			return PlayerRecord.Outcome.LOSS if index == 0 else PlayerRecord.Outcome.WIN
		Match.Result.NONE:
			return PlayerRecord.Outcome.NO_CONTEST  # an online match called off
	return PlayerRecord.Outcome.DRAW


## Adds a finished single-player match to Player 1 and saves. Returns the XP breakdown plus
## "old_xp", "new_xp", "old_level", "new_level", "unlocked", "badges" and "saved" (false for
## autopilot and test runs, which never touch the profile).
func record_match(result: Match.Result, player_cuts: int, survival: float, early_snaps := 0,
		rival_cuts := 0) -> Dictionary:
	return record_for(0, outcome_for(result, 0), player_cuts, rival_cuts, survival, early_snaps)


## Adds a finished match to one player's record and saves.
func record_for(index: int, outcome: PlayerRecord.Outcome, my_cuts: int, against: int, survival: float,
		early_snaps := 0) -> Dictionary:
	var p := player(index)
	var saved := can_save()
	var report := p.record(outcome, my_cuts, against, survival, early_snaps, p.selected_spool(), saved)
	report["saved"] = saved
	if saved:
		save_profile()
		changed.emit()
	return report


## A nosedive crash: this player handles worse in their next match (the bigger penalty wins).
func add_penalty(index: int, amount: float) -> void:
	var p := player(index)
	p.nosedive_penalty = maxf(p.nosedive_penalty, amount)
	save_profile()


## The penalty this player carries into the match starting now (cleared once taken).
func take_penalty(index: int) -> float:
	var p := player(index)
	var amount := p.nosedive_penalty
	if amount > 0.0:
		p.nosedive_penalty = 0.0
		save_profile()
	return amount


## Autopilot demos, the headless tests, --dev-xp runs and --online-login test accounts (two
## game windows on one computer) never change the saved profile.
func can_save() -> bool:
	return (not Game.autopilot and not Game.flags.has("test") and not Game.flags.has("dev-xp")
		and not Game.flags.has("online-login"))


## Erase one player's progress (both with index -1).
func reset_progress(index := -1) -> void:
	for i in players.size():
		if index < 0 or index == i:
			players[i].reset()
	save_profile()
	changed.emit()


func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply_settings()
	save_profile()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_settings()
	save_profile()


func set_show_hints(on: bool) -> void:
	show_hints = on
	save_profile()
	changed.emit()


func set_skip_walk(on: bool) -> void:
	skip_walk = on
	save_profile()
	changed.emit()


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var version := int(cfg.get_value("meta", "version", 1))
	if version < 2:
		# Sprint 3B file: one player in "progress" and "kites".
		var p := players[0]
		for key in ["xp", "matches", "wins", "losses", "draws", "cuts", "best_survival", "total_survival"]:
			cfg.set_value("player1", key, cfg.get_value("progress", key, 0))
		cfg.set_value("player1", "kite", cfg.get_value("kites", "selected", KITES.starter().id))
		p.load_from(cfg, "player1")
		p.seen.clear()
		p._mark_unlocked_seen(true)
	else:
		players[0].load_from(cfg, "player1")
		players[1].load_from(cfg, "player2")
	master_volume = float(cfg.get_value("settings", "master_volume", 1.0))
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	show_hints = bool(cfg.get_value("settings", "show_hints", true))
	skip_walk = bool(cfg.get_value("settings", "skip_walk", false))


func save_profile() -> void:
	if not can_save():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	players[0].save_to(cfg, "player1")
	players[1].save_to(cfg, "player2")
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "show_hints", show_hints)
	cfg.set_value("settings", "skip_walk", skip_walk)
	cfg.save(SAVE_PATH)
