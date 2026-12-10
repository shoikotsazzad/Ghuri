class_name Hud
extends CanvasLayer
## Match HUD: a scoreboard pill (score and clock, team colours curling round its ends), a
## wind card, your line card (length, segmented tension or reel-speed bar, health, and status
## chips such as HOOKED or SLIPPING), the rival's card with a status chip, banners for the
## launch, countdown, cuts and the result, a fading toast with launch and landing
## prompts, a control-hints toast, and flight warnings (sinking, diving, reeling too
## fast). Styles come from the shared theme. It only reads the match; it never drives
## gameplay.

## How long a banner stays up, s (game time).
@export var banner_seconds := 1.8
## The clock turns red in the last seconds.
@export var clock_warning_seconds := 10.0
## Player text (score, banners): the player kite red, lightened to read on dark panels.
@export var player_color := Color("e15c6d")
## Rival text: the rival kite violet, lightened to read on dark panels.
@export var rival_color := Color("a283db")
## Accent for neutral highlights: FIGHT!, CUT!, crossed lines (theme accent).
@export var accent_color := Color("ef6a3a")
## Main text colour (theme cream).
@export var text_color := Color("f7ecd8")
## How long the prompt toast takes to fade in or out, s.
@export var toast_fade_seconds := 0.25
## How long the control hints stay up at the launch and at FIGHT, s (game time).
## They show only when hints are on in Settings.
@export var hint_seconds := 7.0
## How long the control hints take to fade out, s.
@export var hint_fade_seconds := 0.8
## How faded a kite icon is while that kite isn't flying (0 = invisible, 1 = solid).
@export_range(0.0, 1.0) var grounded_icon_alpha := 0.4

const ICONS := {
	"target": preload("res://assets/ui/icons/target.png"),
	"warning": preload("res://assets/ui/icons/warning.png"),
	"restart": preload("res://assets/ui/icons/restart.png"),
	"play": preload("res://assets/ui/icons/play.png"),
	"info": preload("res://assets/ui/icons/info.png"),
	"locked": preload("res://assets/ui/icons/locked.png"),
	"pause": preload("res://assets/ui/icons/pause.png"),
	"check": preload("res://assets/ui/icons/check.png"),
}

var game: Match

var _banner_tween: Tween
var _status_tween: Tween
var _hint_tween: Tween
var _status_shown := ""
var _last_count := -1
var _nosedived := false

@onready var clock: Label = %Clock
@onready var player_score: Label = %PlayerScore
@onready var rival_score: Label = %RivalScore
@onready var banner: Label = %Banner
@onready var sub_banner: Label = %SubBanner
@onready var banner_box: Control = %BannerBox
@onready var line_label: Label = %LineLength
@onready var tension_bar: SegmentBar = %TensionBar
@onready var tension_title: Label = %TensionTitle
@onready var health_bar: ProgressBar = %HealthBar
@onready var rival_bar: ProgressBar = %RivalHealthBar
@onready var rival_status: StatusChip = %RivalStatus
@onready var chip_a: StatusChip = %ChipA
@onready var chip_b: StatusChip = %ChipB
@onready var wind_arrow: WindArrow = %WindArrow
@onready var wind_label: Label = %WindLabel
@onready var crossed: Label = %Crossed
@onready var status: Label = %Status
@onready var status_toast: Control = %StatusToast
@onready var hints: Label = %Hints
@onready var hint_toast: Control = %HintToast
@onready var player_icon: KiteIcon = %PlayerIcon
@onready var rival_icon: KiteIcon = %RivalIcon


func _ready() -> void:
	# Hook onto the match this HUD belongs to once it's set up (the match itself
	# knows nothing about the HUD).
	var m := get_parent() as Match
	if m:
		m.ready.connect(setup.bind(m), CONNECT_ONE_SHOT)


func setup(m: Match) -> void:
	game = m
	# Hidden while the player walks to the spot and checks their gear (and with --hide-hud,
	# for clean screenshots).
	visible = _wanted()
	m.phase_changed.connect(_on_phase_changed)
	m.scored.connect(_on_scored)
	m.kite_crashed.connect(_on_kite_crashed)
	m.player.nosedive_started.connect(_on_nosedive)
	player_score.add_theme_color_override("font_color", player_color)
	rival_score.add_theme_color_override("font_color", rival_color)
	# Each card's kite icon wears that flyer's paper colours (the chosen kite for you).
	player_icon.body_color = m.player.kite_body_color
	player_icon.top_color = m.player.kite_top_color
	rival_icon.body_color = m.rival.kite_body_color
	rival_icon.top_color = m.rival.kite_top_color
	hints.text = "%s: pull   ·   %s / %s: steer   ·   %s: reel in   ·   %s: helper   ·   %s: restart   ·   %s: pause" % [
		_keys("pull", 1), _keys("steer_left", 1), _keys("steer_right", 1), _keys("reel", 1),
		_keys("helper_launch", 1), _keys("restart", 1), _keys("menu", 1)]
	if Game.autopilot:
		hints.text = "Autopilot: the AI is flying your kite   ·   " + hints.text
	banner_box.modulate.a = 0.0
	status_toast.modulate.a = 0.0
	hint_toast.modulate.a = 0.0
	# The match enters its first phase in its own _ready, before this HUD hooks on,
	# so catch up on it here (LAUNCH banner and control hints).
	if m.phase == Match.Phase.LAUNCH:
		_on_phase_changed(m.phase)


func _process(_delta: float) -> void:
	if game == null:
		return
	var p := game.player
	# Clock and score.
	var t := ceilf(game.time_left)
	clock.text = "%d:%02d" % [int(t) / 60, int(t) % 60]
	var warn := game.phase == Match.Phase.PLAYING and game.time_left <= clock_warning_seconds
	clock.add_theme_color_override("font_color", player_color if warn else text_color)
	player_score.text = str(game.player_cuts)
	rival_score.text = str(game.rival_cuts)

	# Your line. While reeling the bar shows reel speed against the nosedive speed.
	line_label.text = "%d m" % roundi(p.line_length) if p.has_line() else "-"
	if p.reel_speed > 0.0 and p.has_kite_in_air():
		var crank := p.reel_speed + (p.line_settings.pull_speed if p.pull else 0.0)
		var limit := p.launch_settings.nosedive_reel_speed
		tension_title.text = "REEL  %.1f M/S" % crank
		tension_bar.value = crank / limit
		tension_bar.warn_at = p.launch_settings.reel_warn_fraction
		tension_bar.tint = player_color.lightened(0.3) if crank > limit * p.launch_settings.reel_warn_fraction else Color.WHITE
	else:
		tension_title.text = "TENSION"
		tension_bar.value = p.tension / p.line_settings.hand_max_tension if p.has_kite_in_air() else 0.0
		tension_bar.warn_at = 0.9
		tension_bar.tint = Color.WHITE
	health_bar.value = CutManager.line_health(p)
	rival_bar.value = CutManager.line_health(game.rival)
	var rs := _rival_status()
	rival_status.text = rs[0]
	rival_status.icon = ICONS[rs[1]]
	var rival_hooked := game.cuts.is_engaged(game.rival) and game.phase == Match.Phase.PLAYING
	rival_status.kind = StatusChip.Kind.WARN if rival_hooked else StatusChip.Kind.RIVAL
	rival_status.alert = rival_hooked
	_player_chips(p)
	player_icon.modulate.a = 1.0 if p.has_kite_in_air() else grounded_icon_alpha
	rival_icon.modulate.a = 1.0 if game.rival.has_kite_in_air() else grounded_icon_alpha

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
		wind_label.text = "%d m/s" % roundi(speed)

	# Callout: crossed lines first, then flight warnings.
	var engaged := game.cuts.is_engaged(p) and game.phase == Match.Phase.PLAYING
	var warning := _warning_text(p)
	crossed.visible = engaged or warning != ""
	if crossed.visible:
		crossed.text = "LINES CROSSED - PULL!" if engaged else warning
		var c := accent_color if engaged else player_color.lightened(0.15)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		crossed.add_theme_color_override("font_color", c.lightened(0.15 * pulse))
		# A glow in the warning colour round the letters, breathing.
		crossed.add_theme_color_override("font_shadow_color", Color(c, 0.25 + 0.35 * pulse))
		crossed.add_theme_constant_override("shadow_outline_size", roundi(14.0 + 10.0 * pulse))
		crossed.add_theme_constant_override("shadow_offset_y", 0)
		crossed.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.85))
		crossed.add_theme_constant_override("outline_size", 6)
		crossed.pivot_offset = crossed.size * 0.5
		crossed.scale = Vector2.ONE * (1.0 + 0.03 * pulse)
	_set_status(_status_text(p))

	# Countdown numbers.
	if game.phase == Match.Phase.COUNTDOWN:
		var n := ceili(game.settings.countdown - game.phase_time)
		if n != _last_count and n > 0:
			_last_count = n
			_show_banner(str(n), "Kites up - get ready", text_color, 0.85)


func _wanted() -> bool:
	return not Game.flags.has("hide-hud") and game.phase != Match.Phase.PREP


func _on_phase_changed(phase: Match.Phase) -> void:
	visible = _wanted()
	match phase:
		Match.Phase.LAUNCH:
			_show_banner("LAUNCH!", "Wind at your back: hold %s to lift the kite, release to let it go" % _keys("pull", 1),
				accent_color, banner_seconds * 1.6)
			_show_hints()
		Match.Phase.PLAYING:
			_show_banner("FIGHT!", "Cross their line, then pull to cut", accent_color, banner_seconds)
			_show_hints()
		Match.Phase.FINISHED:
			var title := "DRAW"
			var c := text_color
			if game.result == Match.Result.PLAYER_WIN:
				title = "YOU WIN!"
				c = accent_color
			elif game.result == Match.Result.RIVAL_WIN:
				title = "YOU LOSE"
				c = rival_color
			# The result screen takes over after this.
			_show_banner(title, "%d - %d" % [game.player_cuts, game.rival_cuts], c, banner_seconds)


func _on_scored(attacker: Flyer, _victim: Flyer) -> void:
	if attacker == game.player:
		_show_banner("CUT!", "You cut the rival's kite", accent_color, banner_seconds)
	else:
		_show_banner("CUT!", "Your kite was cut", rival_color, banner_seconds)


func _on_kite_crashed(flyer: Flyer) -> void:
	if flyer != game.player or game.phase == Match.Phase.FINISHED:
		return
	var sub := "Your kite hit the ground"
	if _nosedived:
		sub = "Reeled in too fast: the kite nosedived (handling -%d%% next match)" % roundi(
			flyer.launch_settings.nosedive_handling_penalty * 100.0)
	_nosedived = false
	_show_banner("CRASHED", sub, text_color, banner_seconds * 1.2)


func _on_nosedive(_flyer: Flyer) -> void:
	_nosedived = true


## Short warning when the kite is in trouble (empty when it isn't).
func _warning_text(p: Flyer) -> String:
	match p.warning:
		Flyer.Warning.REEL_TOO_FAST:
			return "REELING TOO FAST!"
		Flyer.Warning.DIVING:
			return "DIVING - RELEASE TO TURN UP"
		Flyer.Warning.SINKING:
			return "SINKING - PULL TO CLIMB"
		Flyer.Warning.WEAK_WIND:
			return "WIND TOO WEAK" if p.is_launching() else ""
	return ""


## What to do next: launch and landing steps, respawn wait, pack-up.
func _status_text(p: Flyer) -> String:
	var pull := _keys("pull", 1)
	var reel := _keys("reel", 1)
	var helper := _keys("helper_launch", 1)
	if p.packing:
		match p.kite_state:
			Flyer.KiteState.PACKED, Flyer.KiteState.NONE:
				return "Kite packed away"
			Flyer.KiteState.FLYING:
				return "Landing your kite..."
		return "Winding the line onto the spool..."
	var wait := game.respawn_in(p)
	if wait > 0.0:
		return "New kite in %d..." % ceili(wait)
	var penalty := ""
	if p.handling < 0.999 and game.phase == Match.Phase.LAUNCH:
		penalty = "   (bent spar from your nosedive: handling -%d%% this match)" % roundi((1.0 - p.handling) * 100.0)
	match p.kite_state:
		Flyer.KiteState.GROUNDED:
			if p.kite_in_reach():
				return "Hold %s to lift your kite, or %s for a helper launch" % [pull, helper] + penalty
			return "Tap %s to tug it up, or hold %s to reel it in" % [pull, reel]
		Flyer.KiteState.HELD:
			return "Release %s to let the wind take it" % pull if p.lift_amount() > 0.0 else ""
		Flyer.KiteState.HELPER:
			if p.helper_ready():
				return "Tap %s to tug the line - your helper lets go" % pull
			return "Your helper is taking the kite out..."
		Flyer.KiteState.FLYING:
			if p.is_launching():
				if p.line_length < p.launch_settings.min_climb_line:
					return "Letting line out..."
				return "Enough line out: pull to climb, release to let more out"
			if p.reel_speed > 0.0:
				return "Reeling in to land - keep the nose up"
	return ""


## The rival's state for its chip: [words, icon name].
func _rival_status() -> Array:
	if game.phase == Match.Phase.FINISHED:
		return ["Packed up", "check"] if game.rival.kite_state == Flyer.KiteState.PACKED else ["Packing up", "restart"]
	if game.phase == Match.Phase.COUNTDOWN:
		return ["Getting ready", "pause"]
	if not game.rival.has_kite_in_air():
		var wait := game.respawn_in(game.rival)
		if wait > 0.0:
			return ["New kite in %d" % ceili(wait), "restart"]
		return ["Launching", "play"] if game.rival.has_kite() else ["No kite", "info"]
	if game.rival.is_launching() or game.phase == Match.Phase.LAUNCH:
		return ["Launching", "play"]
	var ai := game.rival.get_node_or_null("AIPilot") as AIPilot
	if ai == null:
		return ["", "info"]
	match ai.state:
		AIPilot.State.APPROACH:
			return ["Coming for your line", "target"]
		AIPilot.State.ENGAGED:
			return ["Lines crossed!", "warning"]
		AIPilot.State.RECOVER:
			return ["Recovering", "restart"]
		AIPilot.State.CLIMB:
			return ["Letting line out", "play"]
	return ["Watching", "info"]


## Up to two chips on your line card: what your line is doing right now.
func _player_chips(p: Flyer) -> void:
	var chips: Array = []
	var playing := game.phase == Match.Phase.PLAYING
	if game.cuts.is_engaged(p) and playing:
		chips.append(["Hooked", "target", StatusChip.Kind.WARN, true])
	if p.has_kite_in_air() and p.pull and p.tension >= p.line_settings.hand_max_tension * 0.97 and p.line_rate > 0.05:
		chips.append(["Slipping", "warning", StatusChip.Kind.DANGER, true])
	if p.ratchet_engaged:
		chips.append(["Ratchet locked", "locked", StatusChip.Kind.INFO, false])
	if p.has_kite_in_air() and not p.pull and p.line_rate > 0.3 and chips.size() < 2:
		chips.append(["Letting out", "play", StatusChip.Kind.INFO, false])
	if p.reel_speed > 0.0 and p.has_kite_in_air() and chips.size() < 2:
		chips.append(["Reeling in", "restart", StatusChip.Kind.INFO, false])
	if p.handling < 0.999 and game.phase == Match.Phase.LAUNCH and chips.size() < 2:
		chips.append(["Bent spar -%d%%" % roundi((1.0 - p.handling) * 100.0), "warning", StatusChip.Kind.DANGER, false])
	for i in 2:
		var chip: StatusChip = [chip_a, chip_b][i]
		if i < chips.size():
			chip.text = chips[i][0]
			chip.icon = ICONS[chips[i][1]]
			chip.kind = chips[i][2]
			chip.alert = chips[i][3]
		else:
			chip.text = ""
			chip.alert = false


## Put a prompt in the toast: it fades in when there is something to say and out
## when there isn't. Same text again changes nothing.
func _set_status(text: String) -> void:
	if text == _status_shown:
		return
	_status_shown = text
	if text != "":
		status.text = text  # keep the old words while fading out
	if _status_tween:
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_property(status_toast, "modulate:a", 1.0 if text != "" else 0.0, toast_fade_seconds)


## Show the control hints for a while, then fade them (only when hints are on).
func _show_hints() -> void:
	if not Profile.show_hints:
		return
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_toast, "modulate:a", 1.0, toast_fade_seconds)
	_hint_tween.tween_interval(hint_seconds)
	_hint_tween.tween_property(hint_toast, "modulate:a", 0.0, hint_fade_seconds)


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
			# Player 2's right Shift is not player 1's left one.
			if k.location == KEY_LOCATION_RIGHT:
				n = "Right " + n
			elif k.location == KEY_LOCATION_LEFT:
				n = "Left " + n
		elif e is InputEventMouseButton:
			n = "Left mouse" if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT else "Mouse"
		if n != "" and not names.has(n):
			names.append(n)
		if names.size() >= count:
			break
	return " / ".join(names) if not names.is_empty() else action
