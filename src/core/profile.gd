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
##
## Online account (Sprint 6 D): once an account has logged in here, Player 1's progress is a
## copy of the account's (kept on the server, tools/nakama/modules/ghuri_profile.lua).
## Matches finished while the account can't be reached wait in a queue (QUEUE_PATH) and are
## merged at the next sync (ProgressSync); until then they are played on top of the account's
## copy, so nothing shows as lost. The first account to log in on a PC also takes the
## progress made there before (once). Player 2 stays on this PC.

signal changed

const SAVE_PATH := "user://profile.cfg"
## Matches waiting to reach the online account (queue).
const QUEUE_PATH := "user://offline_queue.cfg"
## Save format. 1 = the Sprint 3B file (one player, sections progress/kites/settings).
const SAVE_VERSION := 2
## Beside each save file: the one before it (a fall-back when the file is broken), a broken
## file kept for a look, and the new file while it is written.
const BACKUP_SUFFIX := ".bak"
const BROKEN_SUFFIX := ".broken"
const NEW_SUFFIX := ".new"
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

## The online account Player 1's progress belongs to ("" until an account logs in here).
var account_id := ""
## True once the progress made on this PC before any account has gone to one (it goes once).
var carried := false
## Player 1 changed kite or spool since the account last heard (the next sync sends it).
var gear_dirty := false
## Matches Player 1 finished that haven't reached their account yet, oldest first: {"id",
## "account", "mode" ("single", "local" or "online"), "outcome" ("win", "draw", "loss" or
## "none"), "cuts", "against", "survival", "early_snaps", "spool"}; or the progress made here
## before there was an account, once: {"id", "account", "kind": "carry", and
## PlayerRecord.carry_totals()}. Saved in QUEUE_PATH.
var queue: Array[Dictionary] = []
## Tests: records and the queue change in memory as in a normal run (no file is written).
var record_in_memory := false

# Settings.
var master_volume := 1.0
var music_volume := 0.8
var ambience_volume := 0.8
var fullscreen := false
var show_hints := true
## Skip the walk to the spot before a match (straight to the gear check).
var skip_walk := false
## Name tags over the kites in the air (KiteTags), so the sides aren't told apart by colour only.
var kite_tags := true
## Story chapters finished on this PC, 0 to the number of chapters (the next one opens in the
## chapter list). This PC's, like the settings: not on the online account.
var story_done := 0
## The neighbourhood rivalry board: each player's area and their numbers this week. This PC's
## only (the online hook is RivalryLeaderboard). Use rivalry_board(), which moves it on to
## the current week first.
var rivalry := RivalryBoard.new()
## Where the profile came from at the start: "file", "backup" (the file was broken) or "none".
var profile_read := ""
## What the last safe_read() read ("file", "backup", "none").
static var last_read := ""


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
	if index == 0 and p.kite_id != k.id:
		gear_dirty = true
	p.kite_id = k.id
	p.mark_seen(k.id)
	save_profile()
	changed.emit()
	return true


## Keep a player's kite workshop build (on this PC only: the online account doesn't hold it).
func set_workshop(build: Dictionary, index := 0) -> void:
	player(index).set_workshop(build)
	save_profile()
	changed.emit()


## Choose a spool for a player. Locked spools can't be chosen.
func select_spool(s: SpoolType, index := 0) -> bool:
	var p := player(index)
	if s == null or not s.is_unlocked(p.xp):
		return false
	if index == 0 and p.spool_id != s.id:
		gear_dirty = true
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
## "old_xp", "new_xp", "old_level", "new_level", "unlocked", "badges", "saved" (false for
## autopilot and test runs, which never touch the profile) and where it went (record_for).
func record_match(result: Match.Result, player_cuts: int, survival: float, early_snaps := 0,
		rival_cuts := 0) -> Dictionary:
	return record_for(0, outcome_for(result, 0), player_cuts, rival_cuts, survival, early_snaps)


## Adds a finished match to one player's record and saves. Player 1's also waits in the queue
## for their online account, once there is one. `mode`: "single", "local", or "online" (an
## online match whose result the server didn't send, `id` its match id). The report says
## where it went: "where" is "queued" (here, and on its way to the account; "entry" is its
## queue id), "pc" (here only) or "none" (not saved; "why" is "autopilot" or "test").
func record_for(index: int, outcome: PlayerRecord.Outcome, my_cuts: int, against: int, survival: float,
		early_snaps := 0, mode := "single", id := "") -> Dictionary:
	var p := player(index)
	var saved := records_change()
	var spool := p.selected_spool()
	var report := p.record(outcome, my_cuts, against, survival, early_snaps, spool, saved)
	report["saved"] = saved
	report["where"] = "pc" if saved else "none"
	report["why"] = "" if saved else ("autopilot" if Game.autopilot else "test")
	report["entry"] = ""
	if saved and index == 0 and account_id != "":
		var entry := {"id": id if id != "" else _new_id("m"), "account": account_id, "mode": mode,
			"outcome": PlayerRecord.OUTCOME_NAMES[outcome], "cuts": my_cuts, "against": against,
			"survival": survival, "early_snaps": early_snaps, "spool": spool.id}
		queue.append(entry)
		_save_queue()
		report["where"] = "queued"
		report["entry"] = entry["id"]
	if saved:
		save_profile()
		changed.emit()
	return report


## Player 1's online match as the server recorded it on their account (RESULT): the report
## comes from the server's numbers, and the account's progress becomes Player 1's.
func apply_online_result(r: Dictionary) -> Dictionary:
	var report := {}
	var parts: Variant = r.get("xp", {})
	for k: String in ["result", "cuts", "survival", "snaps", "total"]:
		report[k] = int((parts as Dictionary).get(k, 0)) if parts is Dictionary else 0
	var old_xp := int(r.get("old_xp", xp))
	var new_xp := int(r.get("new_xp", old_xp + int(report["total"])))
	report["old_xp"] = old_xp
	report["new_xp"] = new_xp
	report["old_level"] = PROGRESSION.level_for_xp(old_xp)
	report["new_level"] = PROGRESSION.level_for_xp(new_xp)
	report["unlocked"] = PlayerRecord.unlocks_between(old_xp, new_xp)
	var earned: Array[Dictionary] = []
	var ids: Variant = r.get("badges", [])
	if ids is Array:
		for id: Variant in ids:
			var b := PlayerRecord.badge(String(id))
			if not b.is_empty():
				earned.append(b)
	report["badges"] = earned
	report["saved"] = true
	report["where"] = "account"
	report["why"] = ""
	report["entry"] = String(r.get("match_id", ""))
	drop_queued([report["entry"]])  # saved here first while the result was late
	var progress: Variant = r.get("profile", {})
	if progress is Dictionary and not (progress as Dictionary).is_empty():
		take_account(progress)
	return report


## A match that gives nothing (an online match called off before the fight began).
func empty_report(why: String) -> Dictionary:
	var lv := level()
	return {"result": 0, "cuts": 0, "survival": 0, "snaps": 0, "total": 0, "old_xp": xp, "new_xp": xp,
		"old_level": lv, "new_level": lv, "unlocked": [], "badges": [], "saved": false, "where": "none",
		"why": why, "entry": ""}


# --- The online account ----------------------------------------------------------------

## An account logged in. The first account ever on this PC also gets the progress made here
## before, queued once, when `carry` is true (normal runs; never for test accounts).
func link_account(account: String, carry: bool) -> void:
	if account == account_id:
		return
	if account_id == "" and carry and not carried:
		carried = true
		if players[0].matches > 0 or not players[0].missions.is_empty():
			var c := players[0].carry_totals()
			c["id"] = _new_id("carry")
			c["account"] = account
			c["kind"] = "carry"
			queue.append(c)
			_save_queue()
	if account_id != "":
		gear_dirty = false  # another account: its own kite and spool apply
	account_id = account
	save_profile()


## The online account's progress becomes Player 1's (after a sync or an online match). The
## matches still waiting for that account are played on top, so none of them shows as lost;
## a kite or spool picked since the last sync is kept.
func take_account(progress: Dictionary) -> void:
	var p := players[0]
	var kite := p.kite_id
	var spool := p.spool_id
	p.apply_account(progress)
	if gear_dirty:
		p.kite_id = kite
		p.spool_id = spool
	for e in queued_for(account_id):
		_replay(p, e)
	save_profile()
	changed.emit()


## The queued entries of this account.
func queued_for(account: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in queue:
		if String(e.get("account", "")) == account:
			out.append(e)
	return out


func is_queued(id: String) -> bool:
	for e in queue:
		if String(e.get("id", "")) == id:
			return true
	return false


## The account took these entries (by id): they leave the queue.
func drop_queued(ids: Array) -> void:
	var keep: Array[Dictionary] = []
	for e in queue:
		if not ids.has(String(e.get("id", ""))):
			keep.append(e)
	if keep.size() != queue.size():
		queue = keep
		_save_queue()


## Writes the queue to `path` (QUEUE_PATH, or a test's own file), safely (see safe_write).
func write_queue(path: String) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("queue", "entries", queue)
	return safe_write(cfg, path)


## Reads the queue from `path` (none if there is no file; its backup if it is broken).
func read_queue(path: String) -> void:
	queue.clear()
	var cfg := safe_read(path)
	if cfg == null:
		return
	var entries: Variant = cfg.get_value("queue", "entries", [])
	if entries is Array:
		for e: Variant in entries:
			if e is Dictionary and (e as Dictionary).has("id"):
				queue.append(e)


## Saves `cfg` to `path` so that a crash or a full disk can't leave a half-written file: it
## goes to a new file first, the old file (if it reads back) becomes the backup, then the new
## file takes its place.
static func safe_write(cfg: ConfigFile, path: String) -> Error:
	var err := cfg.save(path + NEW_SUFFIX)
	if err != OK:
		return err
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		if _readable(path) != null:
			if FileAccess.file_exists(path + BACKUP_SUFFIX):
				DirAccess.remove_absolute(full + BACKUP_SUFFIX)
			DirAccess.rename_absolute(full, full + BACKUP_SUFFIX)
		else:
			DirAccess.remove_absolute(full)  # broken: the backup stays the last good one
	return DirAccess.rename_absolute(full + NEW_SUFFIX, full)


## Reads `path`; when it is broken, keeps a copy of it (path.broken) and reads the backup
## instead. Null when there is neither (a first start) or both are broken. `last_read` says
## which: "file", "backup" or "none".
static func safe_read(path: String) -> ConfigFile:
	var cfg := _readable(path)
	if cfg != null:
		last_read = "file"
		return cfg
	var full := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		push_warning("Profile: %s could not be read; kept as %s, using the backup" % [path, path + BROKEN_SUFFIX])
		DirAccess.copy_absolute(full, full + BROKEN_SUFFIX)
	cfg = _readable(path + BACKUP_SUFFIX)
	if cfg != null:
		last_read = "backup"
		return cfg
	last_read = "none"
	return null


## The file at `path` if it is there and reads as a save (at least one section: every save
## has one, and junk can parse as an empty file); else null.
static func _readable(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or cfg.get_sections().is_empty():
		return null
	return cfg


func _save_queue() -> void:
	if can_save():
		write_queue(QUEUE_PATH)


## A queued entry played on Player 1's record, as the server will add it.
func _replay(p: PlayerRecord, e: Dictionary) -> void:
	if String(e.get("kind", "")) == "carry":
		p.add_totals(e)
		return
	if String(e.get("kind", "")) == "mission":
		var safety := load("res://tuning/safety.tres") as SafetySettings
		if safety.find(String(e.get("mission", ""))) != null:
			p.complete_mission(String(e["mission"]), safety.xp_reward)
		return
	var outcome := PlayerRecord.OUTCOME_NAMES.find(String(e.get("outcome", "none")))
	if outcome < 0:
		outcome = PlayerRecord.Outcome.NO_CONTEST
	p.record(outcome as PlayerRecord.Outcome, int(e.get("cuts", 0)), int(e.get("against", 0)),
		float(e.get("survival", 0.0)), int(e.get("early_snaps", 0)), SPOOLS.find(String(e.get("spool", ""))), true)


static func _new_id(prefix: String) -> String:
	return "%s-%s" % [prefix, Crypto.new().generate_random_bytes(12).hex_encode()]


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


## Autopilot demos, the headless tests, --dev-xp and --date runs and --online-login test accounts (two
## game windows on one computer) never change the saved profile.
func can_save() -> bool:
	return (not Game.autopilot and not Game.flags.has("test") and not Game.flags.has("dev-xp")
		and not Game.flags.has("date")
		and not Game.flags.has("online-login"))


## Finished matches change the records (saved or, in tests with record_in_memory, in memory).
func records_change() -> bool:
	return can_save() or record_in_memory


## Erase one player's progress (both with index -1).
func reset_progress(index := -1) -> void:
	for i in players.size():
		if index < 0 or index == i:
			players[i].reset()
			rivalry.mine[i] = RivalryBoard._empty()
			rivalry.last_week[i] = {}
	if index < 0:
		story_done = 0
	save_profile()
	changed.emit()


## The rivalry board, moved on to this week first: a new Monday (by this PC's date) starts a
## new board.
func rivalry_board() -> RivalryBoard:
	if rivalry.roll(Festivals.now()):
		save_profile()
	return rivalry


## How far through the week it is now, 0 (Monday) to 1 (Sunday night): the AI areas' numbers
## grow with it.
func rivalry_progress() -> float:
	return RivalryBoard.week_progress(Festivals.now())


## A player picks their area on the rivalry board.
func set_area(index: int, area: String) -> void:
	rivalry_board().set_area(index, area)
	save_profile()
	changed.emit()


## A finished match goes on the rivalry board for this player's area (only when records change,
## as with XP). Also offered to the online leaderboard hook (a stub until hosted).
func record_rivalry(index: int, my_cuts: int, won: bool, longest_flight: float, best_recovery: float) -> bool:
	if not records_change():
		return false
	var b := rivalry_board()
	b.add_match(index, my_cuts, won, longest_flight, best_recovery)
	RivalryLeaderboard.submit(b, index)
	save_profile()
	changed.emit()
	return true


## True once Player 1 has done this safety mission.
func mission_done(mission_id: String) -> bool:
	return players[0].missions.has(mission_id)


## Player 1 did safety mission `mission_id`: its XP (tuning/safety.tres) the first time, saved
## like a match's and queued for the online account. Returns the XP report (PlayerRecord.
## complete_mission) with "saved", "where", "why" and "entry", as record_for's.
func complete_mission(mission_id: String) -> Dictionary:
	var p := players[0]
	var saved := records_change()
	var reward: int = (load("res://tuning/safety.tres") as SafetySettings).xp_reward
	var report := p.complete_mission(mission_id, reward, saved)
	report["saved"] = saved
	report["where"] = "pc" if saved else "none"
	report["why"] = "" if saved else ("autopilot" if Game.autopilot else "test")
	report["entry"] = ""
	if not saved or bool(report["repeat"]):
		return report
	if account_id != "":
		var entry := {"id": _new_id("s"), "account": account_id, "kind": "mission", "mission": mission_id}
		queue.append(entry)
		_save_queue()
		report["where"] = "queued"
		report["entry"] = entry["id"]
	save_profile()
	changed.emit()
	return report


## Story chapter `n` was finished: the next one opens in the chapter list.
func finish_story_chapter(n: int) -> void:
	if n <= story_done:
		return
	story_done = n
	save_profile()
	changed.emit()


func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	apply_settings()
	save_profile()


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply_settings()
	save_profile()


func set_ambience_volume(v: float) -> void:
	ambience_volume = clampf(v, 0.0, 1.0)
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


func set_kite_tags(on: bool) -> void:
	kite_tags = on
	save_profile()
	changed.emit()


func set_skip_walk(on: bool) -> void:
	skip_walk = on
	save_profile()
	changed.emit()


func apply_settings() -> void:
	for bus: Array in [[&"Master", master_volume], [&"Music", music_volume], [&"Ambience", ambience_volume]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus[0]), linear_to_db(maxf(bus[1], 0.0001)))
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen != full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Loads the profile from `path` (SAVE_PATH; tests use their own). A broken file falls back to
## its backup, and a broken value to its default: a save never stops the game.
func load_profile(path := SAVE_PATH) -> void:
	if path == SAVE_PATH:
		read_queue(QUEUE_PATH)
	var cfg := safe_read(path)
	profile_read = last_read
	if cfg == null:
		return
	var version := PlayerRecord.whole(cfg.get_value("meta", "version", 1), 1)
	if version < 2 and not cfg.has_section("player1"):  # (a broken version field with players in it is read as version 2)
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
	account_id = PlayerRecord.text(cfg.get_value("account", "id", ""))
	carried = PlayerRecord.flag(cfg.get_value("account", "carried", false))
	gear_dirty = PlayerRecord.flag(cfg.get_value("account", "gear_dirty", false))
	master_volume = clampf(PlayerRecord.number(cfg.get_value("settings", "master_volume", 1.0), 1.0), 0.0, 1.0)
	music_volume = clampf(PlayerRecord.number(cfg.get_value("settings", "music_volume", 0.8), 0.8), 0.0, 1.0)
	ambience_volume = clampf(PlayerRecord.number(cfg.get_value("settings", "ambience_volume", 0.8), 0.8), 0.0, 1.0)
	fullscreen = PlayerRecord.flag(cfg.get_value("settings", "fullscreen", false))
	show_hints = PlayerRecord.flag(cfg.get_value("settings", "show_hints", true), true)
	skip_walk = PlayerRecord.flag(cfg.get_value("settings", "skip_walk", false))
	kite_tags = PlayerRecord.flag(cfg.get_value("settings", "kite_tags", true), true)
	story_done = maxi(PlayerRecord.whole(cfg.get_value("story", "done", 0)), 0)
	rivalry.load_from(cfg, "rivalry")


func save_profile() -> void:
	if not can_save():
		return
	write_profile(SAVE_PATH)


## The profile as a ConfigFile, written safely to `path` (see safe_write).
func write_profile(path: String) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	players[0].save_to(cfg, "player1")
	players[1].save_to(cfg, "player2")
	cfg.set_value("account", "id", account_id)
	cfg.set_value("account", "carried", carried)
	cfg.set_value("account", "gear_dirty", gear_dirty)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "ambience_volume", ambience_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "show_hints", show_hints)
	cfg.set_value("settings", "skip_walk", skip_walk)
	cfg.set_value("settings", "kite_tags", kite_tags)
	cfg.set_value("story", "done", story_done)
	rivalry.save_to(cfg, "rivalry")
	return safe_write(cfg, path)
