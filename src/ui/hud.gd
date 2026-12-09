class_name Hud
extends CanvasLayer
## Match HUD: clock, score, your line (length, tension, health), the rival's
## line health, wind, and banners for the countdown, cuts and the result.
## It only reads the match; it never drives gameplay.

## How long a banner stays up, s (game time).
@export var banner_seconds := 1.8
## The clock turns red in the last seconds.
@export var clock_warning_seconds := 10.0
## Player text (score, banners): the player kite red, lightened to read on dark panels.
@export var player_color := Color("e15c6d")
## Rival text: the rival kite violet, lightened to read on dark panels.
@export var rival_color := Color("a283db")
## Accent for neutral highlights: FIGHT!, CUT!, crossed lines (palette: sun gold).
@export var accent_color := Color("f2a65a")
## Main text colour (palette: lime-wash, a little brighter).
@export var text_color := Color("f3ecdf")

var game: Match

var _banner_tween: Tween
var _last_count := -1

@onready var clock: Label = %Clock
@onready var player_score: Label = %PlayerScore
@onready var rival_score: Label = %RivalScore
@onready var banner: Label = %Banner
@onready var sub_banner: Label = %SubBanner
@onready var banner_box: Control = %BannerBox
@onready var line_label: Label = %LineLength
@onready var tension_bar: ProgressBar = %TensionBar
@onready var health_bar: ProgressBar = %HealthBar
@onready var rival_bar: ProgressBar = %RivalHealthBar
@onready var rival_status: Label = %RivalStatus
@onready var wind_arrow: WindArrow = %WindArrow
@onready var wind_label: Label = %WindLabel
@onready var crossed: Label = %Crossed
@onready var status: Label = %Status
@onready var hints: Label = %Hints


func _ready() -> void:
	# Hook onto the match this HUD belongs to once it's set up (the match itself
	# knows nothing about the HUD).
	var m := get_parent() as Match
	if m:
		m.ready.connect(setup.bind(m), CONNECT_ONE_SHOT)


func setup(m: Match) -> void:
	game = m
	m.phase_changed.connect(_on_phase_changed)
	m.scored.connect(_on_scored)
	m.kite_crashed.connect(_on_kite_crashed)
	player_score.add_theme_color_override("font_color", player_color)
	rival_score.add_theme_color_override("font_color", rival_color)
	hints.text = "%s: pull     %s / %s: steer     %s: restart     %s: menu" % [
		_keys("pull"), _keys("steer_left", 1), _keys("steer_right", 1), _keys("restart", 1), _keys("menu", 1)]
	if Game.autopilot:
		hints.text = "Autopilot: the AI is flying your kite     " + hints.text
	banner_box.modulate.a = 0.0


func _process(_delta: float) -> void:
	if game == null:
		return
	var p := game.player
	# Clock and score.
	var t := ceilf(game.time_left)
	clock.text = "%d:%02d" % [int(t) / 60, int(t) % 60]
	var warn := game.phase == Match.Phase.PLAYING and game.time_left <= clock_warning_seconds
	clock.add_theme_color_override("font_color", player_color if warn else text_color)
	player_score.text = "YOU  %d" % game.player_cuts
	rival_score.text = "%d  RIVAL" % game.rival_cuts

	# Your line.
	if p.has_kite_in_air():
		line_label.text = "%d M" % roundi(p.line_length)
		tension_bar.value = p.tension / p.line_settings.hand_max_tension
	else:
		line_label.text = "-"
		tension_bar.value = 0.0
	health_bar.value = CutManager.line_health(p)
	rival_bar.value = CutManager.line_health(game.rival)
	rival_status.text = _rival_status()

	# Wind, relative to where the camera looks.
	var w := Wind.current
	if w:
		var cam := get_viewport().get_camera_3d()
		var dir := w.mean_direction()
		if cam:
			var fwd := -cam.global_basis.z
			var right := cam.global_basis.x
			fwd.y = 0.0
			right.y = 0.0
			wind_arrow.screen_direction = Vector2(dir.dot(right.normalized()), -dir.dot(fwd.normalized()))
		var speed := w.sample(p.hand_position() + Vector3.UP * 20.0).length()
		wind_label.text = "%d M/S" % roundi(speed)

	# Crossed lines, respawn wait.
	var engaged := game.cuts.is_engaged(p) and game.phase == Match.Phase.PLAYING
	crossed.visible = engaged
	if engaged:
		crossed.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
	var wait := game.respawn_in(p)
	status.text = "New kite in %d..." % ceili(wait) if wait > 0.0 else ""

	# Countdown numbers.
	if game.phase == Match.Phase.COUNTDOWN:
		var n := ceili(game.settings.countdown - game.phase_time)
		if n != _last_count and n > 0:
			_last_count = n
			_show_banner(str(n), "Get ready", text_color, 0.85)


func _on_phase_changed(phase: Match.Phase) -> void:
	match phase:
		Match.Phase.PLAYING:
			_show_banner("FIGHT!", "Cross their line, then pull to cut", accent_color, banner_seconds)
		Match.Phase.FINISHED:
			var title := "DRAW"
			var c := text_color
			if game.result == Match.Result.PLAYER_WIN:
				title = "YOU WIN!"
				c = accent_color
			elif game.result == Match.Result.RIVAL_WIN:
				title = "YOU LOSE"
				c = rival_color
			var sub := "%d - %d     Press %s to play again, %s for the menu" % [
				game.player_cuts, game.rival_cuts, _keys("restart", 1), _keys("menu", 1)]
			_show_banner(title, sub, c, 0.0)


func _on_scored(attacker: Flyer, _victim: Flyer) -> void:
	if attacker == game.player:
		_show_banner("CUT!", "You cut the rival's kite", accent_color, banner_seconds)
	else:
		_show_banner("CUT!", "Your kite was cut", rival_color, banner_seconds)


func _on_kite_crashed(flyer: Flyer) -> void:
	if flyer == game.player and game.phase == Match.Phase.PLAYING:
		_show_banner("CRASHED", "Your kite hit the ground", text_color, banner_seconds * 0.7)


func _rival_status() -> String:
	if game.phase == Match.Phase.FINISHED:
		return "Match over"
	if game.phase == Match.Phase.COUNTDOWN:
		return "Getting ready"
	if not game.rival.has_kite_in_air():
		var wait := game.respawn_in(game.rival)
		return "New kite in %d..." % ceili(wait) if wait > 0.0 else "No kite"
	var ai := game.rival.get_node_or_null("AIPilot") as AIPilot
	if ai == null:
		return ""
	match ai.state:
		AIPilot.State.APPROACH:
			return "Coming for your line"
		AIPilot.State.ENGAGED:
			return "Lines crossed!"
		AIPilot.State.RECOVER:
			return "Recovering"
		AIPilot.State.CLIMB:
			return "Letting line out"
	return "Watching"


## Show a big centred banner; `seconds` 0 keeps it up.
func _show_banner(text: String, sub: String, c: Color, seconds: float) -> void:
	banner.text = text
	sub_banner.text = sub
	banner.add_theme_color_override("font_color", c)
	if _banner_tween:
		_banner_tween.kill()
	banner_box.modulate.a = 1.0
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(1.25, 1.25)
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if seconds > 0.0:
		_banner_tween.tween_interval(seconds)
		_banner_tween.tween_property(banner_box, "modulate:a", 0.0, 0.35)


## Readable names of an action's first bindings, from the Input Map.
static func _keys(action: String, count := 2) -> String:
	var names: Array[String] = []
	for e in InputMap.action_get_events(action):
		var n := ""
		if e is InputEventKey:
			var k := e as InputEventKey
			n = OS.get_keycode_string(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
		elif e is InputEventMouseButton:
			n = "Left mouse" if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else "Mouse"
		if n != "" and not names.has(n):
			names.append(n)
		if names.size() >= count:
			break
	return " / ".join(names) if not names.is_empty() else action
