extends Node
## The player's saved progress and settings (autoload "Profile"): total XP and level,
## match stats, the chosen kite, and the menu settings. Saved to user://profile.cfg.
##
## Menus and the result screen read and change it. Gameplay code only asks which kite the
## player flies (through Game.player_kite()).

signal changed

const SAVE_PATH := "user://profile.cfg"
const PROGRESSION: ProgressionSettings = preload("res://tuning/progression.tres")
const KITES: KiteCatalog = preload("res://tuning/kites.tres")

var xp := 0
var matches := 0
var wins := 0
var losses := 0
var draws := 0
var cuts := 0
## Longest time one match kept your kite up, s.
var best_survival := 0.0
## All the time your kites have been up in fights, s.
var total_survival := 0.0
var kite_id := ""

# Settings.
var master_volume := 1.0
var fullscreen := false
var show_hints := true


func _ready() -> void:
	load_profile()
	if Game.flags.has("dev-xp"):  # dev: pretend to have this much XP (never saved)
		xp = int(Game.flags["dev-xp"])
	apply_settings()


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


func select_kite(k: KiteType) -> bool:
	if k == null or not k.is_unlocked(xp):
		return false
	kite_id = k.id
	save_profile()
	changed.emit()
	return true


## XP a finished match is worth, by part: {"result", "cuts", "survival", "total"}.
func xp_for_match(result: Match.Result, player_cuts: int, survival: float) -> Dictionary:
	var p := PROGRESSION
	var from_result := 0
	match result:
		Match.Result.PLAYER_WIN:
			from_result = p.xp_win
		Match.Result.DRAW:
			from_result = p.xp_draw
		Match.Result.RIVAL_WIN:
			from_result = p.xp_loss
	var from_cuts := player_cuts * p.xp_per_cut
	var from_survival := roundi(survival * p.xp_per_survival_second)
	return {"result": from_result, "cuts": from_cuts, "survival": from_survival,
		"total": from_result + from_cuts + from_survival}


## Adds a finished match to the profile and saves it. Returns the XP breakdown plus
## "old_xp", "new_xp", "old_level", "new_level", "unlocked" (kites newly unlocked) and
## "saved" (false for autopilot and test runs, which never touch the profile).
func record_match(result: Match.Result, player_cuts: int, survival: float) -> Dictionary:
	var report := xp_for_match(result, player_cuts, survival)
	var old_xp := xp
	var saved := can_save()
	report["old_xp"] = old_xp
	report["old_level"] = level()
	report["new_xp"] = old_xp + int(report["total"])
	report["new_level"] = PROGRESSION.level_for_xp(int(report["new_xp"]))
	var unlocked: Array[KiteType] = []
	for k in KITES.kites:
		if not k.is_unlocked(old_xp) and k.is_unlocked(int(report["new_xp"])):
			unlocked.append(k)
	report["unlocked"] = unlocked
	report["saved"] = saved
	if saved:
		xp = int(report["new_xp"])
		matches += 1
		match result:
			Match.Result.PLAYER_WIN:
				wins += 1
			Match.Result.RIVAL_WIN:
				losses += 1
			_:
				draws += 1
		cuts += player_cuts
		best_survival = maxf(best_survival, survival)
		total_survival += survival
		save_profile()
		changed.emit()
	return report


## Autopilot demos, the headless tests and --dev-xp runs never change the saved profile.
func can_save() -> bool:
	return not Game.autopilot and not Game.flags.has("test") and not Game.flags.has("dev-xp")


func reset_progress() -> void:
	xp = 0
	matches = 0
	wins = 0
	losses = 0
	draws = 0
	cuts = 0
	best_survival = 0.0
	total_survival = 0.0
	kite_id = KITES.starter().id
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
		kite_id = KITES.starter().id
		return
	xp = int(cfg.get_value("progress", "xp", 0))
	matches = int(cfg.get_value("progress", "matches", 0))
	wins = int(cfg.get_value("progress", "wins", 0))
	losses = int(cfg.get_value("progress", "losses", 0))
	draws = int(cfg.get_value("progress", "draws", 0))
	cuts = int(cfg.get_value("progress", "cuts", 0))
	best_survival = float(cfg.get_value("progress", "best_survival", 0.0))
	total_survival = float(cfg.get_value("progress", "total_survival", 0.0))
	kite_id = String(cfg.get_value("kites", "selected", KITES.starter().id))
	master_volume = float(cfg.get_value("settings", "master_volume", 1.0))
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	show_hints = bool(cfg.get_value("settings", "show_hints", true))


func save_profile() -> void:
	if not can_save():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "matches", matches)
	cfg.set_value("progress", "wins", wins)
	cfg.set_value("progress", "losses", losses)
	cfg.set_value("progress", "draws", draws)
	cfg.set_value("progress", "cuts", cuts)
	cfg.set_value("progress", "best_survival", best_survival)
	cfg.set_value("progress", "total_survival", total_survival)
	cfg.set_value("kites", "selected", kite_id)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "show_hints", show_hints)
	cfg.save(SAVE_PATH)
