class_name ResultScreen
extends CanvasLayer
## Result screen: when the match ends it records the XP in the Profile at once (so leaving
## early still counts), then after a short delay shows the winner, the final score, the
## time your kite survived, the XP earned and the level bar filling up, with Play Again,
## Change Kite, Main Menu and Quit. In a local two-player match it records both players and
## shows a column for each. Online, Play Again becomes Friends (back to the online screen),
## the friend is named, and a match called off shows "No contest". Menu code only: it finds
## its match and only reads it.
##
## A note under the XP says where it was saved: on the online account, on this PC (and on its
## way to the account), or not at all (demo and test runs). Online the server records the
## match and sends the numbers (RESULT); the screen waits for them a little (result_wait in
## tuning/online.tres), then saves the match on this PC to sync later.

## Seconds after the result before this screen appears (the result banner shows first).
@export var show_delay := 2.2
## How long the XP bar takes to fill, s.
@export var xp_fill_seconds := 1.2
## Seconds after the screen appears before its buttons take the keyboard: a pull (Space or
## Enter, also the menu's accept key) pressed as it appears isn't taken as Play Again.
@export var focus_delay := 1.0
## Win title colour (UI accent), loss title colour (rival violet, lightened), draw colour.
@export var win_color := Color("ef6a3a")
@export var loss_color := Color("a283db")
@export var draw_color := Color("f7ecd8")
@export var player_color := Color("e15c6d")
@export var rival_color := Color("a283db")
## XP figures (teal, as on the single-player XP tile).
@export var xp_color := Color("36c2b0")
## Two-player: the panel is at least this wide, so both players' columns fit side by side.
@export var two_player_width := 980.0

var game: Match
## What Profile.record_match returned for this match (Player 1's in two-player).
var report: Dictionary = {}
## Two-player: what Profile.record_for returned for Player 1 and Player 2.
var reports: Array[Dictionary] = []

var _shown := false
## The show delay has passed: the screen shows as soon as there is a report.
var _due := false
## Two-player columns: {"bar", "level", "xp_text"} for each player.
var _columns: Array[Dictionary] = []

@onready var _root: Control = %Root
@onready var _play_again: Button = %PlayAgainButton


func _ready() -> void:
	_root.visible = false
	game = get_parent() as Match
	if game:
		game.phase_changed.connect(_on_phase_changed)
	if game and game.is_online():
		# No rematch online: back to the friends list.
		_play_again.text = "Friends"
		_play_again.icon = UiFx.framed_icon(_play_again, load("res://assets/ui/icons/online.png"))
		_play_again.pressed.connect(Game.open_online)
		%ChangeKiteButton.visible = false
	else:
		_play_again.pressed.connect(Game.restart_match)
	if game and game.is_two_player():
		# Both players pick again, at the same place.
		%ChangeKiteButton.pressed.connect(Game.open_local_setup.bind(""))
	else:
		%ChangeKiteButton.pressed.connect(Game.open_kite_select.bind(true))
	%MenuButton.pressed.connect(Game.go_to_menu)
	%QuitButton.pressed.connect(get_tree().quit)


func _unhandled_input(event: InputEvent) -> void:
	if game == null or game.phase != Match.Phase.FINISHED or not event.is_action_pressed("menu"):
		return
	get_viewport().set_input_as_handled()
	if _shown:
		Game.go_to_menu()
	else:
		_due = true
		if report.is_empty() and game.is_online():
			_save_here()  # don't keep the player waiting for the server
		show_result()


func _exit_tree() -> void:
	# The game closes before the server's result came: keep the match on this PC.
	if game and game.is_online() and game.phase == Match.Phase.FINISHED and report.is_empty():
		_save_here(false)


func _on_phase_changed(phase: Match.Phase) -> void:
	if phase != Match.Phase.FINISHED:
		return
	if game.is_online():
		_record_online()
	elif game.is_two_player():
		reports = [
			Profile.record_for(0, Profile.outcome_for(game.result, 0), game.player_cuts,
				game.rival_cuts, game.player_air_time, game.player_early_snaps, "local"),
			Profile.record_for(1, Profile.outcome_for(game.result, 1), game.rival_cuts,
				game.player_cuts, game.rival_air_time, game.rival_early_snaps, "local")]
		report = reports[0]
	else:
		report = Profile.record_match(game.result, game.player_cuts, game.player_air_time,
			game.player_early_snaps, game.rival_cuts)
	if not game.is_online():
		_reach_account()
	_record_rivalry()
	get_tree().create_timer(show_delay).timeout.connect(func() -> void:
		_due = true
		show_result())


## Each player's match on the neighbourhood rivalry board (their cuts, a win, their longest
## flight and best recovery), once the fight began. Online, this PC records yours only.
func _record_rivalry() -> void:
	if not game.fight_started:
		return
	var slots := [0, 1] if game.is_two_player() else [0]
	for slot: int in slots:
		var f: Flyer = game.player if slot == 0 else game.rival
		var cuts: int = game.player_cuts if slot == 0 else game.rival_cuts
		var won := Profile.outcome_for(game.result, slot) == PlayerRecord.Outcome.WIN
		Profile.record_rivalry(slot, cuts, won, float(game.longest_flight.get(f, 0.0)), game.best_recovery(f))


## Online the server records the match on your account and sends the numbers (RESULT). Until
## they come the screen waits, up to result_wait past its delay; then the match is saved on
## this PC with the match id, so the account counts it once whichever way it arrives.
func _record_online() -> void:
	var om := game as OnlineMatch
	if not game.fight_started:
		report = Profile.empty_report("no_fight")
		return
	if not om.server_result.is_empty():
		report = Profile.apply_online_result(om.server_result)
		return
	om.result_saved.connect(_on_result_saved)
	get_tree().create_timer(show_delay + OnlineMatch.SETTINGS.result_wait).timeout.connect(_save_here)


func _on_result_saved() -> void:
	var late := not report.is_empty()
	var from_server := Profile.apply_online_result((game as OnlineMatch).server_result)
	if late:
		# It was saved on this PC first; the account has it now.
		report["where"] = "account"
		if _shown:
			_update_save_note()
		return
	report = from_server
	if _due:
		show_result()


## The server's numbers didn't come: the match goes on this PC and waits for the account.
func _save_here(show := true) -> void:
	if not report.is_empty():
		return
	report = Profile.record_for(0, Profile.outcome_for(game.result, 0), game.player_cuts, game.rival_cuts,
		game.player_air_time, game.player_early_snaps, "online", (game as OnlineMatch).match_id())
	if not show:
		return
	_reach_account()
	if _due:
		show_result()


## Player 1's match is waiting for their account: Online sends it if it can (Profile.changed),
## or logs back in first. The note changes when the account has it.
func _reach_account() -> void:
	if String(report.get("where", "")) != "queued":
		return
	if not Online.progress_synced.is_connected(_on_progress_synced):
		Online.progress_synced.connect(_on_progress_synced)
	if not Online.is_online():
		Online.reconnect()


func _on_progress_synced(ok: bool) -> void:
	if ok and String(report.get("where", "")) == "queued" and not Profile.is_queued(String(report["entry"])):
		report["where"] = "account"
		if _shown:
			_update_save_note()


## Where the XP went, under the XP (both players' in a local match).
func _update_save_note() -> void:
	var note := %SaveNote as Label
	var account: String = (game as OnlineMatch).net.username if game.is_online() else Online.username
	note.text = save_note(report, reports[1] if reports.size() > 1 else {}, account)
	note.visible = note.text != ""


## The note for Player 1's report `r` (and Player 2's `p2` in a local match): saved to the
## online account (named), on this PC and on its way there, on this PC, or not saved and why.
static func save_note(r: Dictionary, p2: Dictionary, account_name: String) -> String:
	var mine := _where_text(r, account_name)
	if p2.is_empty():
		return mine
	var theirs := _where_text(p2, "")
	return mine if mine == theirs else "PLAYER 1: %s   ·   PLAYER 2: %s" % [mine, theirs]


static func _where_text(r: Dictionary, account_name: String) -> String:
	match String(r.get("where", "pc")):
		"account":
			return "XP SAVED TO YOUR ONLINE ACCOUNT" + (" (%s)" % account_name.to_upper() if account_name != "" else "")
		"queued":
			return "XP SAVED ON THIS PC: IT SYNCS TO YOUR ACCOUNT WHEN YOU'RE ONLINE"
		"none":
			match String(r.get("why", "")):
				"autopilot":
					return "DEMO MATCH (AUTOPILOT): XP NOT SAVED"
				"no_fight":
					return "THE FIGHT NEVER STARTED: NO XP"
			return "TEST RUN: XP NOT SAVED"
	return "XP SAVED ON THIS PC"


func show_result() -> void:
	if _shown or report.is_empty():
		return
	_shown = true
	if reports.is_empty():
		_fill()
	else:
		_fill_two_players()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.35)
	if reports.is_empty():
		_fill_xp(%XpBar, %LevelLabel, %XpText, report)
	else:
		for i in reports.size():
			_fill_xp(_columns[i]["bar"], _columns[i]["level"], _columns[i]["xp_text"], reports[i])
	_focus_later(_play_again)


## The level bar fills from the report's old XP to the new, after the screen has faded in.
func _fill_xp(bar: ProgressBar, level_label: Label, xp_text: Label, r: Dictionary) -> void:
	var p := Profile.PROGRESSION
	var old_xp := int(r["old_xp"])
	var new_xp := int(r["new_xp"])
	_set_bar_level(bar, level_label, int(r["old_level"]))
	var fill := func(x: float) -> void:
		var now := p.level_for_xp(int(x))
		if now != int(bar.get_meta("level", 0)):
			_set_bar_level(bar, level_label, now)
		bar.value = x
		xp_text.text = _xp_line(int(x))
	fill.call(float(old_xp))
	var tw := create_tween()
	tw.tween_interval(0.55)
	tw.tween_method(fill, float(old_xp), float(new_xp), xp_fill_seconds) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func _fill() -> void:
	var pc := game.player_cuts
	var rc := game.rival_cuts
	var title := %Title as Label
	%Trophy.visible = game.result == Match.Result.PLAYER_WIN
	match game.result:
		Match.Result.PLAYER_WIN:
			title.text = "You win!"
			title.add_theme_color_override("font_color", win_color)
			%Winner.text = ("You cut %s's kite %s." % [game.rival_title(), _times(pc)] if rc == 0
				else "You won the fight %d - %d." % [pc, rc])
		Match.Result.RIVAL_WIN:
			title.text = "You lose"
			title.add_theme_color_override("font_color", loss_color)
			%Winner.text = "%s won %d - %d. Keep your line out of their way!" % [
				_capital(game.rival_title()), rc, pc]
		Match.Result.NONE:
			title.text = "No contest"
			title.add_theme_color_override("font_color", draw_color)
			if game.fight_started:
				%Winner.text = "%s. No result, but your cuts and time up still count." % game.end_reason
			else:
				%Winner.text = "%s. The fight never began, so nothing counts." % game.end_reason
		_:
			title.text = "Draw"
			title.add_theme_color_override("font_color", draw_color)
			%Winner.text = "Level at the final whistle: %d - %d." % [pc, rc]
	%PlayerScore.text = str(pc)
	%RivalScore.text = str(rc)
	%PlayerScore.add_theme_color_override("font_color", player_color)
	%RivalScore.add_theme_color_override("font_color", rival_color)
	if game.is_online():
		var friend := game.rival_title().to_upper()
		(%RivalScore.get_parent().get_node("Rival") as Label).text = friend if friend.length() <= 12 else friend.left(11) + "."
	var survived := game.player_air_time
	%Survived.text = _clock(survived)
	%SurvivedNote.text = ("Your kite was up for %s of the fight." % _clock(survived) if game.fight_started
		else "The fight never began.")
	%XpTotal.text = "+%d XP" % int(report["total"])
	%XpBreakdown.text = "\n".join(breakdown_lines(report, Profile.outcome_for(game.result, 0), pc,
		game.player_early_snaps))
	%News.text = "   ".join(news_lines(report))
	%News.visible = not %News.text.is_empty()
	_update_save_note()


## `s` with a capital first letter (a username can start a sentence).
static func _capital(s: String) -> String:
	return s if s.is_empty() else s[0].to_upper() + s.substr(1)


## Two-player: the winner in their team colour, the score as Player 1 - Player 2, and a column
## for each player (time up, XP earned and how, the level bar, news).
func _fill_two_players() -> void:
	var pc := game.player_cuts
	var rc := game.rival_cuts
	var title := %Title as Label
	%Trophy.visible = game.result != Match.Result.DRAW
	match game.result:
		Match.Result.PLAYER_WIN:
			title.text = "Player 1 wins!"
			title.add_theme_color_override("font_color", player_color)
			%Winner.text = "Player 1 cut Player 2's kite %s." % _times(pc) if rc == 0 \
				else "Player 1 won the fight %d - %d." % [pc, rc]
		Match.Result.RIVAL_WIN:
			title.text = "Player 2 wins!"
			title.add_theme_color_override("font_color", rival_color)
			%Winner.text = "Player 2 cut Player 1's kite %s." % _times(rc) if pc == 0 \
				else "Player 2 won the fight %d - %d." % [rc, pc]
		_:
			title.text = "Draw"
			title.add_theme_color_override("font_color", draw_color)
			%Winner.text = "Level at the final whistle: %d - %d." % [pc, rc]
	%PlayerScore.text = str(pc)
	%RivalScore.text = str(rc)
	%PlayerScore.add_theme_color_override("font_color", player_color)
	%RivalScore.add_theme_color_override("font_color", rival_color)
	(%PlayerScore.get_parent().get_node("You") as Label).text = "PLAYER 1"
	(%RivalScore.get_parent().get_node("Rival") as Label).text = "PLAYER 2"
	var tiles := $Root/Center/Panel/Col/Tiles as Control
	for n: Control in [tiles, $Root/Center/Panel/Col/LevelRow, %XpText, %News]:
		n.visible = false
	var panel := $Root/Center/Panel as Control
	panel.custom_minimum_size.x = maxf(panel.custom_minimum_size.x, two_player_width)
	var row := HBoxContainer.new()
	row.name = "Players"
	row.add_theme_constant_override("separation", 16)
	var col := tiles.get_parent() as Container
	col.add_child(row)
	col.move_child(row, tiles.get_index())
	var flyers: Array[Flyer] = [game.player, game.rival]
	var cuts: Array[int] = [pc, rc]
	var air: Array[float] = [game.player_air_time, game.rival_air_time]
	var snaps: Array[int] = [game.player_early_snaps, game.rival_early_snaps]
	for i in 2:
		row.add_child(_player_column(i, flyers[i], reports[i], cuts[i], air[i], snaps[i]))
	_update_save_note()


## One player's column: their name and kite, time up, XP earned (and how), the level bar
## and any news.
func _player_column(i: int, flyer: Flyer, r: Dictionary, my_cuts: int, air: float, snaps: int) -> Control:
	var team := player_color if i == 0 else rival_color
	var box := PanelContainer.new()
	box.name = "PlayerColumn%d" % (i + 1)
	box.theme_type_variation = &"PlayerOnePanel" if i == 0 else &"PlayerTwoPanel"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	var icon := KiteIcon.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.body_color = flyer.kite_body_color
	icon.top_color = flyer.kite_top_color
	head.add_child(icon)
	var name_label := _label("PLAYER %d" % (i + 1), &"BigCardTitleLabel")
	name_label.add_theme_color_override("font_color", team)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var outcome := Profile.outcome_for(game.result, i)
	var verdict := "DRAW"
	match outcome:
		PlayerRecord.Outcome.WIN:
			verdict = "WINNER"
		PlayerRecord.Outcome.LOSS:
			verdict = "LOST"
	head.add_child(_label(verdict, &"CaptionLabel"))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	v.add_child(stats)
	for pair in [["TIME SURVIVED", _clock(air), false], ["XP EARNED", "+%d XP" % int(r["total"]), true]]:
		var tile := PanelContainer.new()
		tile.theme_type_variation = &"InsetPanel"
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tile.add_child(tv)
		tv.add_child(_label(pair[0], &"CaptionLabel"))
		var value := _label(pair[1], &"BigCardTitleLabel")
		if pair[2]:
			value.add_theme_color_override("font_color", xp_color)
		tv.add_child(value)
		stats.add_child(tile)
	v.add_child(_label("\n".join(breakdown_lines(r, outcome, my_cuts, snaps)), &"DimLabel"))
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 10)
	v.add_child(level_row)
	var level := _label("LEVEL 1", &"CaptionLabel")
	level.custom_minimum_size.x = 80.0
	level_row.add_child(level)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"XpBar"
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.step = 1.0
	bar.show_percentage = false
	level_row.add_child(bar)
	var xp_text := _label("", &"DimLabel")
	xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(xp_text)
	var news := news_lines(r)
	if not news.is_empty():
		var n := _label("\n".join(news), &"TealLabel")
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(n)
	_columns.append({"bar": bar, "level": level, "xp_text": xp_text})
	return box


func _label(text: String, variation: StringName) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	return l


## How a player's XP was made up, one line each: the result, cuts, time up and any glass
## manja penalty.
static func breakdown_lines(r: Dictionary, outcome: PlayerRecord.Outcome, my_cuts: int, snaps: int) -> Array[String]:
	var lines: Array[String] = []
	match outcome:
		PlayerRecord.Outcome.WIN:
			lines.append("Win  +%d" % int(r["result"]))
		PlayerRecord.Outcome.LOSS:
			lines.append("Played  +%d" % int(r["result"]))
		PlayerRecord.Outcome.NO_CONTEST:
			lines.append("No contest  +%d" % int(r["result"]))
		_:
			lines.append("Draw  +%d" % int(r["result"]))
	lines.append("%s  +%d" % [_count(my_cuts, "cut"), int(r["cuts"])])
	lines.append("Time up  +%d" % int(r["survival"]))
	if int(r["snaps"]) < 0:
		lines.append("%s too soon (glass manja)  %d" % [_count(snaps, "line"), int(r["snaps"])])
	return lines


## Level-ups, unlocked kites and spools, and badges earned, from a match report.
static func news_lines(r: Dictionary) -> Array[String]:
	var news: Array[String] = []
	if int(r["new_level"]) > int(r["old_level"]):
		news.append("LEVEL UP! Level %d." % int(r["new_level"]))
	for item: Resource in r["unlocked"]:
		if item is KiteType:
			news.append("New kite: %s" % (item as KiteType).display_name)
		elif item is SpoolType:
			news.append("New spool: %s" % (item as SpoolType).display_name)
	for b: Dictionary in r["badges"]:
		news.append("Badge: %s" % b["name"])
	return news


func _set_bar_level(bar: ProgressBar, level_label: Label, lv: int) -> void:
	var p := Profile.PROGRESSION
	bar.set_meta("level", lv)
	bar.min_value = p.xp_for_level(lv)
	bar.max_value = maxf(p.xp_for_level(lv + 1), bar.min_value + 1.0)
	level_label.text = "LEVEL %d" % lv


func _xp_line(xp: int) -> String:
	var p := Profile.PROGRESSION
	var lv := p.level_for_xp(xp)
	if lv >= p.max_level:
		return "%d XP  -  top level" % xp
	return "%d XP  -  %d to level %d" % [xp, p.xp_for_level(lv + 1) - xp, lv + 1]


static func _clock(seconds: float) -> String:
	var s := roundi(seconds)
	return "%d:%02d" % [s / 60, s % 60]


static func _times(n: int) -> String:
	return "once" if n == 1 else "%d times" % n


static func _count(n: int, word: String) -> String:
	return "%d %s%s" % [n, word, "" if n == 1 else "s"]


## Give `c` the keyboard focus after focus_delay (nothing has it until then).
func _focus_later(c: Control) -> void:
	get_viewport().gui_release_focus()
	get_tree().create_timer(focus_delay, true).timeout.connect(func() -> void:
		if _root.visible and is_instance_valid(c) and get_viewport().gui_get_focus_owner() == null:
			c.grab_focus())
