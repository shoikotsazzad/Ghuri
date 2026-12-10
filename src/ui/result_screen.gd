class_name ResultScreen
extends CanvasLayer
## Result screen: when the match ends it records the XP in the Profile at once (so leaving
## early still counts), then after a short delay shows the winner, the final score, the
## time your kite survived, the XP earned and the level bar filling up, with Play Again,
## Change Kite, Main Menu and Quit. Menu code only: it finds its match and only reads it.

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

var game: Match
## What Profile.record_match returned for this match.
var report: Dictionary = {}

var _shown := false

@onready var _root: Control = %Root
@onready var _play_again: Button = %PlayAgainButton


func _ready() -> void:
	_root.visible = false
	game = get_parent() as Match
	if game:
		game.phase_changed.connect(_on_phase_changed)
	_play_again.pressed.connect(Game.restart_match)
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
		show_result()


func _on_phase_changed(phase: Match.Phase) -> void:
	if phase != Match.Phase.FINISHED:
		return
	report = Profile.record_match(game.result, game.player_cuts, game.player_air_time,
		game.player_early_snaps, game.rival_cuts)
	get_tree().create_timer(show_delay).timeout.connect(show_result)


func show_result() -> void:
	if _shown or report.is_empty():
		return
	_shown = true
	_fill()
	_root.visible = true
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.35)
	# The level bar fills from the old XP to the new.
	var bar := %XpBar as ProgressBar
	var p := Profile.PROGRESSION
	var old_xp := int(report["old_xp"])
	var new_xp := int(report["new_xp"])
	var lv := int(report["old_level"])
	_set_bar_level(lv)
	bar.value = old_xp
	var fill := func(x: float) -> void:
		var now := p.level_for_xp(int(x))
		if now != int(bar.get_meta("level", 0)):
			_set_bar_level(now)
		bar.value = x
		%XpText.text = _xp_line(int(x))
	fill.call(float(old_xp))
	tw.tween_interval(0.2)
	tw.tween_method(fill, float(old_xp), float(new_xp), xp_fill_seconds) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_focus_later(_play_again)


func _fill() -> void:
	var pc := game.player_cuts
	var rc := game.rival_cuts
	var title := %Title as Label
	%Trophy.visible = game.result == Match.Result.PLAYER_WIN
	match game.result:
		Match.Result.PLAYER_WIN:
			title.text = "You win!"
			title.add_theme_color_override("font_color", win_color)
			%Winner.text = "You cut the rival's kite %s." % _times(pc) if rc == 0 else "You won the fight %d - %d." % [pc, rc]
		Match.Result.RIVAL_WIN:
			title.text = "You lose"
			title.add_theme_color_override("font_color", loss_color)
			%Winner.text = "The rival won %d - %d. Keep your line out of their way!" % [rc, pc]
		_:
			title.text = "Draw"
			title.add_theme_color_override("font_color", draw_color)
			%Winner.text = "Level at the final whistle: %d - %d." % [pc, rc]
	%PlayerScore.text = str(pc)
	%RivalScore.text = str(rc)
	%PlayerScore.add_theme_color_override("font_color", player_color)
	%RivalScore.add_theme_color_override("font_color", rival_color)
	var survived := game.player_air_time
	%Survived.text = _clock(survived)
	%SurvivedNote.text = "Your kite was up for %s of the fight." % _clock(survived)
	%XpTotal.text = "+%d XP" % int(report["total"])
	var lines: Array[String] = []
	match game.result:
		Match.Result.PLAYER_WIN:
			lines.append("Win  +%d" % int(report["result"]))
		Match.Result.RIVAL_WIN:
			lines.append("Played  +%d" % int(report["result"]))
		_:
			lines.append("Draw  +%d" % int(report["result"]))
	lines.append("%s  +%d" % [_count(pc, "cut"), int(report["cuts"])])
	lines.append("Time up  +%d" % int(report["survival"]))
	if int(report["snaps"]) < 0:
		lines.append("%s too soon (glass manja)  %d" % [_count(game.player_early_snaps, "line"),
			int(report["snaps"])])
	%XpBreakdown.text = "\n".join(lines)
	%News.text = "   ".join(news_lines(report))
	%News.visible = not %News.text.is_empty()
	%NotSaved.visible = not bool(report["saved"])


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


func _set_bar_level(lv: int) -> void:
	var p := Profile.PROGRESSION
	var bar := %XpBar as ProgressBar
	bar.set_meta("level", lv)
	bar.min_value = p.xp_for_level(lv)
	bar.max_value = maxf(p.xp_for_level(lv + 1), bar.min_value + 1.0)
	%LevelLabel.text = "LEVEL %d" % lv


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
