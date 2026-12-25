class_name Hud
extends CanvasLayer
## Match HUD: a slanted scoreboard (score and clock, team-colour blocks at its ends; the
## scorer's number jumps on each point), a wind card (dial, speed and a chip: steady, gust,
## lull, too weak), your line card (length, segmented tension or reel-speed bar, health, and
## status chips such as HOOKED or SLIPPING), the rival's card with a status chip, banners on a
## slanted band for the launch, countdown, cuts and the result, a fading toast with launch and
## landing prompts, a control-hints toast, and a warning plate that slides in from the side
## (lines crossed, sinking, diving, reeling too fast, wind too weak). In a local two-player match the scoreboard names PLAYER 1 and PLAYER 2 with their
## kite icons, player 1's line card sits bottom left and player 2's bottom right (no rival
## card), each player's prompts and warnings sit by their own card, and their control hints
## show at their own launch. Styles come from the shared theme. It only reads the match; it
## never drives gameplay.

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
## The warning plate's bottom edge above the screen's bottom, px (single player).
@export var callout_bottom := 116.0
## The warning plate's top below the screen's top, px (two players: under the scoreboard).
@export var callout_top_two_players := 96.0
## How far the warning plate slides in from the right (and out to the left), px.
@export var callout_slide := 240.0
## The wind chip says GUST or LULL when the wind's gust factor is this far above or below 1.
@export_range(0.0, 0.5, 0.01) var gust_chip_level := 0.12

const ICONS := {
	"target": preload("res://assets/ui/icons/target.png"),
	"warning": preload("res://assets/ui/icons/warning.png"),
	"restart": preload("res://assets/ui/icons/restart.png"),
	"info": preload("res://assets/ui/icons/info.png"),
	"check": preload("res://assets/ui/icons/check.png"),
	"hooked": preload("res://assets/ui/icons/hooked.png"),
	"let_out": preload("res://assets/ui/icons/let_out.png"),
	"reel_in": preload("res://assets/ui/icons/reel_in.png"),
	"ratchet": preload("res://assets/ui/icons/ratchet.png"),
	"eye": preload("res://assets/ui/icons/eye.png"),
	"kite": preload("res://assets/ui/icons/kite.png"),
	"clock": preload("res://assets/ui/icons/clock.png"),
	"wind": preload("res://assets/ui/icons/wind.png"),
	"signal": preload("res://assets/ui/icons/signal.png"),
	"sun": preload("res://assets/ui/icons/sun.png"),
	"cloud": preload("res://assets/ui/icons/cloud.png"),
	"gust": preload("res://assets/ui/icons/gust.png"),
}

var game: Match

var _banner_tween: Tween
var _status_tween: Tween
var _hint_tween: Tween
var _status_shown := ""
var _last_count := -1
var _nosedived := false
var _callout_text := ""
var _callout_slide := 0.0
var _callout_tween: Tween
## Two players put the warning plate under the scoreboard.
var _callout_on_top := false
## Local two-player: one entry per player with their flyer, input prefix, card widgets
## (icon, line, tension_title, tension_bar, health, chips), prompt toast (toast, status,
## shown, tween), hint toast (hint_toast, hints, hint_tween) and "nosedived".
var _cards: Array[Dictionary] = []
## Online: the connection chip under the friend's card (round trip, or "connection lost").
var _net_chip: StatusChip
## The weather card in the wind panel: clear or cloudy icon and a small gust bar.
var _weather_icon: TextureRect
var _gust_bar: SegmentBar
## The gust warning plate (slides in from the left under the wind card) and the light-wind
## hint toast under it.
var _gust_plate: PanelContainer
var _gust_shown := false
var _gust_slide := 0.0
var _gust_tween: Tween
var _light_toast: PanelContainer
var _light_tween: Tween
## The message after a launch about the tail and the wind (single player; two-player has one
## by each card).
var _tail_toast: PanelContainer
var _tail_tween: Tween
## Flyers already told about their tail this match.
var _tail_told := {}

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
@onready var callout: PanelContainer = %Callout
@onready var callout_icon: TextureRect = %CalloutIcon
@onready var crossed: Label = %Crossed
@onready var wind_chip: StatusChip = %WindChip
@onready var banner_plate: Panel = %BannerPlate
@onready var top_panel: Control = $Root/ScoreCenter/TopPanel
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
	# The story has no clock: one cut ends its fight. A safety mission has no score or rival.
	clock.visible = not m.is_story()
	if m.is_mission():
		top_panel.visible = false
		($Root/RivalPanel as Control).visible = false
	# Each card's kite icon wears that flyer's paper colours (the chosen kite for you).
	player_icon.body_color = m.player.kite_body_color
	player_icon.top_color = m.player.kite_top_color
	rival_icon.body_color = m.rival.kite_body_color
	rival_icon.top_color = m.rival.kite_top_color
	var keys := ["%s: pull" % _keys("pull", 1), "%s / %s: steer" % [_keys("steer_left", 1), _keys("steer_right", 1)],
		"%s: reel in" % _keys("reel", 1), "%s: helper" % _keys("helper_launch", 1)]
	if m.can_restart():  # no restart online
		keys.append("%s: restart" % _keys("restart", 1))
	keys.append("%s: pause" % _keys("menu", 1))
	hints.text = "   ·   ".join(keys)
	if Game.autopilot:
		hints.text = "Autopilot: the AI is flying your kite   ·   " + hints.text
	banner_box.modulate.a = 0.0
	status_toast.modulate.a = 0.0
	hint_toast.modulate.a = 0.0
	_build_weather()
	_build_chase()
	_build_tags()
	if m.is_two_player():
		_setup_two_players()
	elif m.is_online():
		_setup_online()
	for f: Flyer in ([m.player, m.rival] if m.is_two_player() else [m.player]):
		f.kite_launched.connect(_on_tail_launch)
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
	# The banner's band follows its words (the first banner is shown before any layout).
	if banner_box.modulate.a > 0.0:
		_fit_banner_plate()
	var warn := game.phase == Match.Phase.PLAYING and game.time_left <= clock_warning_seconds
	clock.add_theme_color_override("font_color", player_color if warn else text_color)
	player_score.text = str(game.player_cuts)
	rival_score.text = str(game.rival_cuts)
	if _net_chip:
		_update_connection()
	if not _cards.is_empty():
		_process_two_players()
		return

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

	_update_wind(p)

	# Warning plate: crossed lines first, then flight warnings.
	if game.cuts.is_engaged(p) and game.phase == Match.Phase.PLAYING:
		_set_callout("LINES CROSSED - PULL!", &"CalloutPlate", "hooked")
	else:
		var warning := _warning_text(p)
		var weak := p.warning == Flyer.Warning.WEAK_WIND
		_set_callout(warning, &"InfoPlate" if weak else &"DangerPlate", "wind" if weak else "warning")
	_place_callout()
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
	if not _cards.is_empty():
		_two_player_phase(phase)
		return
	match phase:
		Match.Phase.LAUNCH:
			if game.is_story():
				return  # the story teaches the launch in its own words
			if game.is_mission():
				_show_hints()  # the mission's card and plate say what to do
				return
			_show_banner("LAUNCH!", "Wind at your back: hold %s to lift the kite, release to let it go" % _keys("pull", 1),
				accent_color, banner_seconds * 1.6)
			_show_hints()
		Match.Phase.PLAYING when game.is_mission():
			return  # the mission's own plate takes over (SafetyUi)
		Match.Phase.FINISHED when game.is_mission():
			return  # the mission's result card says how it went
		Match.Phase.PLAYING:
			_show_banner("FIGHT!", "Cross their line, then pull to cut", accent_color, banner_seconds)
			if not game.is_story():
				_show_hints()
		Match.Phase.FINISHED:
			var title := "DRAW"
			var c := text_color
			if game.end_reason != "" and game.result == Match.Result.NONE:
				# Online: the match was called off (the friend left, the link dropped).
				_show_banner("NO CONTEST", game.end_reason, text_color, banner_seconds * 1.5)
				return
			if game.result == Match.Result.PLAYER_WIN:
				title = "YOU WIN!"
				c = accent_color
			elif game.result == Match.Result.RIVAL_WIN:
				title = "YOU LOSE"
				c = rival_color
			# The result screen takes over after this.
			_show_banner(title, "%d - %d" % [game.player_cuts, game.rival_cuts], c, banner_seconds)


func _on_scored(attacker: Flyer, _victim: Flyer) -> void:
	# The scorer's new number jumps and flashes.
	player_score.text = str(game.player_cuts)
	rival_score.text = str(game.rival_cuts)
	_pulse_score(player_score if attacker == game.player else rival_score)
	if not _cards.is_empty():
		var a := _index_of(attacker)
		_show_banner("CUT!", "Player %d cut Player %d's kite" % [a + 1, 2 - a], _team_text(a), banner_seconds)
		return
	if attacker == game.player:
		_show_banner("CUT!", "You cut %s's kite" % game.rival_title(), accent_color, banner_seconds)
	else:
		_show_banner("CUT!", "Your kite was cut", rival_color, banner_seconds)


func _on_kite_crashed(flyer: Flyer) -> void:
	if not _cards.is_empty():
		_two_player_crash(flyer)
		return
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


# --- Online ---------------------------------------------------------------------------

## Online: the friend's name on the scoreboard and their card, and a connection chip under
## the card.
func _setup_online() -> void:
	var friend := game.rival_title().to_upper()
	if friend.length() > 12:
		friend = friend.left(11) + "."
	($Root/ScoreCenter/TopPanel/Top/RivalName as Label).text = friend
	($Root/RivalPanel/Row/Col/Title as Label).text = "%s'S LINE" % friend
	_net_chip = StatusChip.new()
	_net_chip.name = "Connection"
	_net_chip.icon = ICONS["signal"]
	_net_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(_net_chip)
	# Against the right edge under the friend's card, as wide as its words: an empty rect
	# there that grows left and down to the chip's size (set every offset: the preset alone
	# keeps the chip where it was).
	_net_chip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_net_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_net_chip.grow_vertical = Control.GROW_DIRECTION_END
	var top := ($Root/RivalPanel as Control).offset_bottom + 10.0
	_net_chip.offset_left = -16.0
	_net_chip.offset_right = -16.0
	_net_chip.offset_top = top
	_net_chip.offset_bottom = top
	_update_connection()


## The connection chip: the round trip in ms (green), slow (amber), or lost (red, pulsing).
func _update_connection() -> void:
	var c := game.connection()
	var ping := int(c.get("ping_ms", -1))
	var ms := ("%d MS" % ping) if ping >= 0 else "..."
	match int(c.get("state", 0)):
		0:
			_net_chip.kind = StatusChip.Kind.INFO
			_net_chip.text = ms
			_net_chip.alert = false
		1:
			_net_chip.kind = StatusChip.Kind.WARN
			_net_chip.text = "Slow  %s" % ms
			_net_chip.alert = false
		_:
			_net_chip.kind = StatusChip.Kind.DANGER
			if String(c.get("who", "")) == "friend":
				_net_chip.text = "Waiting for %s" % game.rival_title()
			else:
				_net_chip.text = "Connection lost"
			_net_chip.alert = game.phase != Match.Phase.FINISHED


## Online: what the friend is doing, from the state their PC sends: [words, icon name].
func _puppet_status(f: Flyer) -> Array:
	if game.cuts.is_engaged(f):
		return ["Lines crossed!", "hooked"]
	if f.reel:
		return ["Reeling in", "reel_in"]
	if f.pull:
		return ["Pulling", "target"]
	if f.line_rate > 0.5:
		return ["Letting line out", "let_out"]
	return ["Flying", "kite"]


# --- Local two-player ---------------------------------------------------------------

## Two players: names and kite icons on the scoreboard, player 2's line card (a copy of
## player 1's) bottom right in place of the rival card, and each player's prompt and hint
## toasts above their own card.
func _setup_two_players() -> void:
	var m := game
	var top: HBoxContainer = $Root/ScoreCenter/TopPanel/Top
	($Root/ScoreCenter/TopPanel/Top/PlayerName as Label).text = "PLAYER 1"
	($Root/ScoreCenter/TopPanel/Top/RivalName as Label).text = "PLAYER 2"
	for i in 2:
		var f: Flyer = [m.player, m.rival][i]
		var icon := KiteIcon.new()
		icon.custom_minimum_size = Vector2(22, 28)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.body_color = f.kite_body_color
		icon.top_color = f.kite_top_color
		top.add_child(icon)
		var chip := top.get_node("PlayerChip" if i == 0 else "RivalChip")
		top.move_child(icon, chip.get_index() + 1 if i == 0 else chip.get_index())
	$Root/RivalPanel.visible = false
	$Root/StatusCenter.visible = false
	$Root/HintCenter.visible = false
	# The warning plate goes under the scoreboard (the flyers may stand at the bottom).
	_callout_on_top = true
	var p1_panel: Control = $Root/PlayerPanel
	var p2_panel := p1_panel.duplicate() as PanelContainer
	p2_panel.name = "PlayerTwoPanel"
	for n in p2_panel.find_children("*", "", true, false):
		n.unique_name_in_owner = false
	p2_panel.theme_type_variation = &"RivalCard"
	p2_panel.anchor_left = 1.0
	p2_panel.anchor_right = 1.0
	p2_panel.offset_left = -p1_panel.offset_right
	p2_panel.offset_right = -p1_panel.offset_left
	p2_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	$Root.add_child(p2_panel)
	$Root.move_child(p2_panel, p1_panel.get_index() + 1)
	(p2_panel.get_node("Col/HealthBar") as ProgressBar).theme_type_variation = &"RivalHealthBar"
	(p1_panel.get_node("Col/HealthTitle") as Label).text = "PLAYER 1 LINE"
	(p2_panel.get_node("Col/HealthTitle") as Label).text = "PLAYER 2 LINE"
	for i in 2:
		var panel: Control = [p1_panel, p2_panel][i]
		var f: Flyer = [m.player, m.rival][i]
		var prefix: String = LocalMatch.PREFIXES[i]
		var c := {
			"flyer": f, "prefix": prefix,
			"icon": panel.get_node("Col/LineRow/PlayerIcon"),
			"line": panel.get_node("Col/LineRow/LineLength"),
			"tension_title": panel.get_node("Col/TensionTitle"),
			"tension_bar": panel.get_node("Col/TensionBar"),
			"health": panel.get_node("Col/HealthBar"),
			"chips": [panel.get_node("Col/Chips/ChipA"), panel.get_node("Col/Chips/ChipB")],
			"shown": "", "nosedived": false,
		}
		(c["icon"] as KiteIcon).body_color = f.kite_body_color
		(c["icon"] as KiteIcon).top_color = f.kite_top_color
		_build_side_toasts(c, i == 0, panel)
		c["hints"].text = "%s: pull  ·  %s/%s: steer  ·  %s: reel  ·  %s: helper" % [
			_keys(prefix + "pull", 1), _keys(prefix + "steer_left", 1), _keys(prefix + "steer_right", 1),
			_keys(prefix + "reel", 1), _keys(prefix + "helper_launch", 1)]
		f.nosedive_started.connect(func(_f: Flyer) -> void: c["nosedived"] = true)
		_cards.append(c)
	m.kite_relaunched.connect(_on_two_player_relaunch)


## A player's hint toast over their prompt toast, beside their card along the bottom edge
## (toward the middle of the screen), so they never cover the flyers standing above the cards.
func _build_side_toasts(c: Dictionary, left: bool, panel: Control) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 8)
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.anchor_left = 0.0 if left else 0.5
	box.anchor_right = 0.5 if left else 1.0
	var beside := panel.size.x + 28.0 if panel.size.x > 0.0 else 312.0
	box.offset_left = beside if left else 6.0
	box.offset_right = -6.0 if left else -beside
	box.offset_bottom = -16.0
	box.offset_top = -136.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	$Root.add_child(box)
	var align := Control.SIZE_SHRINK_BEGIN if left else Control.SIZE_SHRINK_END
	for kind in ["note", "hint", "status"]:
		var toast := PanelContainer.new()
		toast.theme_type_variation = &"ToastPanel"
		toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		toast.size_flags_horizontal = align
		toast.modulate.a = 0.0
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/ui/icons/%s.png" % {"hint": "gamepad", "note": "kite"}.get(kind, "info"))
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.self_modulate = _team_text(0 if left else 1) if kind == "hint" else Color(0.372549, 0.847059, 0.784314)
		var label := Label.new()
		label.theme_type_variation = &"HudLabel"
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		row.add_child(label)
		toast.add_child(row)
		box.add_child(toast)
		if kind == "hint":
			c["hint_toast"] = toast
			c["hints"] = label
		elif kind == "note":
			c["note_toast"] = toast
			c["note"] = label
		else:
			c["toast"] = toast
			c["status"] = label


func _process_two_players() -> void:
	var playing := game.phase == Match.Phase.PLAYING
	var hooked := false
	for c in _cards:
		var p: Flyer = c["flyer"]
		(c["line"] as Label).text = "%d m" % roundi(p.line_length) if p.has_line() else "-"
		var bar: SegmentBar = c["tension_bar"]
		var title: Label = c["tension_title"]
		var team := _team_text(_cards.find(c))
		if p.reel_speed > 0.0 and p.has_kite_in_air():
			var crank := p.reel_speed + (p.line_settings.pull_speed if p.pull else 0.0)
			var limit := p.launch_settings.nosedive_reel_speed
			title.text = "REEL  %.1f M/S" % crank
			bar.value = crank / limit
			bar.warn_at = p.launch_settings.reel_warn_fraction
			bar.tint = team.lightened(0.3) if crank > limit * p.launch_settings.reel_warn_fraction else Color.WHITE
		else:
			title.text = "TENSION"
			bar.value = p.tension / p.line_settings.hand_max_tension if p.has_kite_in_air() else 0.0
			bar.warn_at = 0.9
			bar.tint = Color.WHITE
		(c["health"] as ProgressBar).value = CutManager.line_health(p)
		(c["icon"] as Control).modulate.a = 1.0 if p.has_kite_in_air() else grounded_icon_alpha
		_card_chips(c)
		_set_card_status(c, _status_text(p, String(c["prefix"])))
		hooked = hooked or (game.cuts.is_engaged(p) and playing)
	# Warning plate: both lines are hooked together.
	_set_callout("LINES CROSSED - PULL!" if hooked else "", &"CalloutPlate", "hooked")
	_place_callout()
	_update_wind(game.player)
	if game.phase == Match.Phase.COUNTDOWN:
		var n := ceili(game.settings.countdown - game.phase_time)
		if n != _last_count and n > 0:
			_last_count = n
			_show_banner(str(n), "Kites up - get ready", text_color, 0.85)


## A player's two chips: a flight warning first (sinking, diving, reeling too fast), then
## what their line is doing.
func _card_chips(c: Dictionary) -> void:
	var p: Flyer = c["flyer"]
	var chips: Array = []
	var warn := _warning_chip(p)
	if warn != "":
		chips.append([warn, "wind" if p.warning == Flyer.Warning.WEAK_WIND else "warning", StatusChip.Kind.DANGER, true])
	if game.cuts.is_engaged(p) and game.phase == Match.Phase.PLAYING:
		chips.append(["Hooked", "hooked", StatusChip.Kind.WARN, true])
	if p.has_kite_in_air() and p.pull and p.tension >= p.line_settings.hand_max_tension * 0.97 and p.line_rate > 0.05:
		chips.append(["Slipping", "warning", StatusChip.Kind.DANGER, true])
	if p.ratchet_engaged:
		chips.append(["Ratchet locked", "ratchet", StatusChip.Kind.INFO, false])
	if p.has_kite_in_air() and not p.pull and p.line_rate > 0.3:
		chips.append(["Letting out", "let_out", StatusChip.Kind.INFO, false])
	if p.reel_speed > 0.0 and p.has_kite_in_air():
		chips.append(["Reeling in", "reel_in", StatusChip.Kind.INFO, false])
	if p.handling < 0.999 and game.phase == Match.Phase.LAUNCH:
		chips.append(["Bent spar -%d%%" % roundi((1.0 - p.handling) * 100.0), "warning", StatusChip.Kind.DANGER, false])
	for i in 2:
		var chip: StatusChip = c["chips"][i]
		if i < chips.size():
			chip.text = chips[i][0]
			chip.icon = ICONS[chips[i][1]]
			chip.kind = chips[i][2]
			chip.alert = chips[i][3]
		else:
			chip.text = ""
			chip.alert = false


## A short flight warning for a player's card (empty when there is none).
func _warning_chip(p: Flyer) -> String:
	match p.warning:
		Flyer.Warning.REEL_TOO_FAST:
			return "Reeling too fast"
		Flyer.Warning.DIVING:
			return "Diving: release"
		Flyer.Warning.SINKING:
			return "Sinking: pull"
		Flyer.Warning.WEAK_WIND:
			return "Wind too weak" if p.is_launching() else ""
	return ""


## Like _set_status, for one player's own toast.
func _set_card_status(c: Dictionary, text: String) -> void:
	if text == String(c["shown"]):
		return
	c["shown"] = text
	if text != "":
		(c["status"] as Label).text = text
	if c.get("tween"):
		(c["tween"] as Tween).kill()
	var tw := create_tween()
	tw.tween_property(c["toast"], "modulate:a", 1.0 if text != "" else 0.0, toast_fade_seconds)
	c["tween"] = tw


## Show one player's control hints for a while (when hints are on).
func _show_card_hints(c: Dictionary) -> void:
	if not Profile.show_hints:
		return
	if c.get("hint_tween"):
		(c["hint_tween"] as Tween).kill()
	var tw := create_tween()
	tw.tween_property(c["hint_toast"], "modulate:a", 1.0, toast_fade_seconds)
	tw.tween_interval(hint_seconds)
	tw.tween_property(c["hint_toast"], "modulate:a", 0.0, hint_fade_seconds)
	c["hint_tween"] = tw


func _two_player_phase(phase: Match.Phase) -> void:
	match phase:
		Match.Phase.LAUNCH:
			_show_banner("LAUNCH!", "Hold %s / %s to lift your kites, release to let them go" % [
				_keys("p1_pull", 1), _keys("p2_pull", 1)], accent_color, banner_seconds * 1.6)
			for c in _cards:
				_show_card_hints(c)
		Match.Phase.PLAYING:
			_show_banner("FIGHT!", "Cross the other line, then pull to cut", accent_color, banner_seconds)
		Match.Phase.FINISHED:
			var title := "DRAW"
			var col := text_color
			if game.result == Match.Result.PLAYER_WIN:
				title = "PLAYER 1 WINS!"
				col = _team_text(0)
			elif game.result == Match.Result.RIVAL_WIN:
				title = "PLAYER 2 WINS!"
				col = _team_text(1)
			_show_banner(title, "%d - %d" % [game.player_cuts, game.rival_cuts], col, banner_seconds)


## A player's new kite: their hints again, by their own card.
func _on_two_player_relaunch(flyer: Flyer) -> void:
	_show_card_hints(_cards[_index_of(flyer)])


func _two_player_crash(flyer: Flyer) -> void:
	if game.phase == Match.Phase.FINISHED:
		return
	var i := _index_of(flyer)
	var c := _cards[i]
	var sub := "Player %d's kite hit the ground" % (i + 1)
	if bool(c["nosedived"]):
		sub = "Player %d reeled in too fast: nosedive (handling -%d%% next match)" % [i + 1,
			roundi(flyer.launch_settings.nosedive_handling_penalty * 100.0)]
	c["nosedived"] = false
	_show_banner("CRASHED", sub, _team_text(i), banner_seconds * 1.2)


func _index_of(flyer: Flyer) -> int:
	return 1 if flyer == game.rival else 0


## Player 1's or 2's team text colour (theme).
func _team_text(i: int) -> Color:
	return $Root.get_theme_color(&"player_one_text" if i == 0 else &"player_two_text", &"Team")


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


## What to do next: launch and landing steps, respawn wait, pack-up. `prefix` picks the
## player's own keys ("" in single player).
func _status_text(p: Flyer, prefix := "") -> String:
	var pull := _keys(prefix + "pull", 1)
	var reel := _keys(prefix + "reel", 1)
	var helper := _keys(prefix + "helper_launch", 1)
	if p.packing:
		match p.kite_state:
			Flyer.KiteState.PACKED, Flyer.KiteState.NONE:
				return "Kite packed away"
			Flyer.KiteState.FLYING:
				return "Landing your kite..."
		return "Winding the line onto the spool..."
	if not p.controls_enabled:
		return ""  # the story holds the controls while Uncle talks
	var chase := game.chase_of(p)
	if chase:
		return _chase_text(chase, prefix)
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
		return ["Packed up", "check"] if game.rival.kite_state == Flyer.KiteState.PACKED else ["Packing up", "reel_in"]
	if game.phase == Match.Phase.COUNTDOWN:
		return ["Getting ready", "clock"]
	if not game.is_online() and game.rival.get_node_or_null("AIPilot") == null:
		return ["Watching", "eye"]  # the story's rival before he joins in
	if not game.rival.has_kite_in_air():
		var wait := game.respawn_in(game.rival)
		if wait > 0.0:
			return ["New kite in %d" % ceili(wait), "kite"]
		return ["Launching", "kite"] if game.rival.has_kite() else ["No kite", "info"]
	if game.rival.is_launching() or game.phase == Match.Phase.LAUNCH:
		return ["Launching", "kite"]
	var ai := game.rival.get_node_or_null("AIPilot") as AIPilot
	if ai == null:
		return _puppet_status(game.rival) if game.is_online() else ["", "info"]
	match ai.state:
		AIPilot.State.APPROACH:
			return ["Coming for your line", "target"]
		AIPilot.State.ENGAGED:
			return ["Lines crossed!", "hooked"]
		AIPilot.State.RECOVER:
			return ["Recovering", "restart"]
		AIPilot.State.CLIMB:
			return ["Letting line out", "let_out"]
	return ["Watching", "eye"]


## Up to two chips on your line card: what your line is doing right now.
func _player_chips(p: Flyer) -> void:
	var chips: Array = []
	var playing := game.phase == Match.Phase.PLAYING
	if game.cuts.is_engaged(p) and playing:
		chips.append(["Hooked", "hooked", StatusChip.Kind.WARN, true])
	if p.has_kite_in_air() and p.pull and p.tension >= p.line_settings.hand_max_tension * 0.97 and p.line_rate > 0.05:
		chips.append(["Slipping", "warning", StatusChip.Kind.DANGER, true])
	if p.ratchet_engaged:
		chips.append(["Ratchet locked", "ratchet", StatusChip.Kind.INFO, false])
	if p.has_kite_in_air() and not p.pull and p.line_rate > 0.3 and chips.size() < 2:
		chips.append(["Letting out", "let_out", StatusChip.Kind.INFO, false])
	if p.reel_speed > 0.0 and p.has_kite_in_air() and chips.size() < 2:
		chips.append(["Reeling in", "reel_in", StatusChip.Kind.INFO, false])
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


## Show a big centred banner; `seconds` 0 keeps it up. Its slanted band slashes in from the
## left as the words pop.
func _show_banner(text: String, sub: String, c: Color, seconds: float) -> void:
	banner.text = text
	sub_banner.text = sub
	banner.add_theme_color_override("font_color", c)
	if _banner_tween:
		_banner_tween.kill()
	banner_box.modulate.a = 1.0
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(1.25, 1.25)
	_fit_banner_plate()
	banner_plate.scale = Vector2(0.0, 1.0)
	_banner_tween = create_tween()
	_banner_tween.set_parallel()
	_banner_tween.tween_property(banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(banner_plate, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tween.set_parallel(false)
	if seconds > 0.0:
		_banner_tween.tween_interval(seconds)
		_banner_tween.tween_property(banner_box, "modulate:a", 0.0, 0.35)


## Size the band behind the banner to its words: a little wider than the text and about the
## height of its capitals.
func _fit_banner_plate() -> void:
	var font := banner.get_theme_font(&"font")
	var fs := banner.get_theme_font_size(&"font_size")
	var w := font.get_string_size(banner.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var h := font.get_height(fs)
	banner_plate.size = Vector2(w + fs * 1.5, fs * 0.92)
	banner_plate.position = Vector2((banner.size.x - banner_plate.size.x) * 0.5,
		(maxf(banner.size.y, h) - banner_plate.size.y) * 0.5 + fs * 0.04)
	banner_plate.pivot_offset = Vector2(0.0, banner_plate.size.y * 0.5)


## The scorer's number jumps and flashes, and the scoreboard bumps.
func _pulse_score(label: Label) -> void:
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 1.8
	label.modulate = Color(2.0, 2.0, 2.0)
	top_panel.pivot_offset = top_panel.size * 0.5
	top_panel.scale = Vector2.ONE * 1.07
	var tw := create_tween().set_parallel()
	tw.tween_property(label, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate", Color.WHITE, 0.8)
	tw.tween_property(top_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Show `text` on the warning plate in `style` (a plate type in the theme) with an icon. A new
## warning slides in from the right; when there is nothing to say the plate slides out to the
## left. The same text again changes nothing.
func _set_callout(text: String, style: StringName, icon_name: String) -> void:
	if text == _callout_text:
		return
	var was_shown := _callout_text != ""
	_callout_text = text
	if _callout_tween:
		_callout_tween.kill()
	_callout_tween = create_tween().set_parallel()
	if text != "":
		crossed.text = text
		callout.theme_type_variation = style
		callout_icon.texture = ICONS[icon_name]
		callout.reset_size()
		if not was_shown or not callout.visible:
			callout.visible = true
			_callout_slide = callout_slide
			callout.modulate.a = 0.0
		_callout_tween.tween_property(self, "_callout_slide", 0.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_callout_tween.tween_property(callout, "modulate:a", 1.0, 0.16)
	else:
		_callout_tween.tween_property(self, "_callout_slide", -callout_slide, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_callout_tween.tween_property(callout, "modulate:a", 0.0, 0.2)
		_callout_tween.chain().tween_callback(callout.hide)


## Centre the warning plate (plus its slide) above the toasts, or under the scoreboard in a
## two-player match, breathing a little.
func _place_callout() -> void:
	if not callout.visible:
		return
	var root := $Root as Control
	var y := callout_top_two_players if _callout_on_top else root.size.y - callout_bottom - callout.size.y
	callout.position = Vector2((root.size.x - callout.size.x) * 0.5 + _callout_slide, y)
	callout.pivot_offset = callout.size * 0.5
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	callout.scale = Vector2.ONE * (1.0 + 0.025 * pulse)


## The wind card: the dial points where the wind blows relative to the camera, the speed is
## measured 20 m above `p`'s hand, and the chip says what the wind is doing.
func _update_wind(p: Flyer) -> void:
	var w := Wind.current
	if w == null:
		return
	var cam := get_viewport().get_camera_3d()
	var dir := w.direction()  # the live heading: wander and drift included
	if cam:
		var fwd := -cam.global_basis.z
		var right := cam.global_basis.x
		fwd.y = 0.0
		right.y = 0.0
		wind_arrow.screen_direction = Vector2(dir.dot(right.normalized()), -dir.dot(fwd.normalized()))
	var speed := w.sample(p.hand_position() + Vector3.UP * 20.0).length()
	wind_label.text = "%d m/s" % roundi(speed)
	_update_weather()
	var g := w.gust_factor()
	wind_chip.icon = ICONS["wind"]
	wind_chip.alert = false
	if p.warning == Flyer.Warning.WEAK_WIND and p.is_launching():
		wind_chip.text = "Too weak"
		wind_chip.kind = StatusChip.Kind.DANGER
	elif g > 1.0 + gust_chip_level:
		wind_chip.text = "Gust"
		wind_chip.kind = StatusChip.Kind.WARN
	elif g < 1.0 - gust_chip_level:
		wind_chip.text = "Lull"
		wind_chip.kind = StatusChip.Kind.INFO
	else:
		wind_chip.text = "Steady"
		wind_chip.kind = StatusChip.Kind.INFO


## The weather card (an icon for clear or cloudy and a gust bar, in the wind panel), the gust
## warning plate and the light-wind toast (both under the wind card, clear of the scoreboard
## and the line cards).
func _build_weather() -> void:
	var weather := game.weather
	var row := $Root/WindPanel/Row as HBoxContainer
	var col := VBoxContainer.new()
	col.name = "WeatherCol"
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 6)
	row.add_child(col)
	_weather_icon = TextureRect.new()
	_weather_icon.custom_minimum_size = Vector2(30, 30)
	_weather_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_weather_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weather_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_weather_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cloudy := weather != null and weather.state != null and weather.state.id == "cloudy"
	_weather_icon.texture = ICONS["cloud" if cloudy else "sun"]
	_weather_icon.tooltip_text = weather.state.display_name if weather and weather.state else "Clear"
	col.add_child(_weather_icon)
	_gust_bar = SegmentBar.new()
	_gust_bar.custom_minimum_size = Vector2(46, 10)
	_gust_bar.segments = 5
	_gust_bar.gap = 2.0
	_gust_bar.max_value = 1.0
	_gust_bar.step = 0.0
	_gust_bar.warn_at = 0.95
	_gust_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_gust_bar)

	var root := $Root as Control
	_gust_plate = _plate(&"DangerPlate", "gust", "GUSTY WIND", "Add or lengthen your tail.")
	_gust_plate.name = "GustPlate"
	root.add_child(_gust_plate)
	_light_toast = _plate(&"ToastPanel", "wind", "", "Light wind. Remove tail or use a helper launch.")
	_light_toast.name = "LightToast"
	root.add_child(_light_toast)
	_tail_toast = _plate(&"ToastPanel", "kite", "", "")
	_tail_toast.name = "TailToast"
	root.add_child(_tail_toast)
	if weather:
		weather.light_hint.connect(_show_light_hint)


## The chase markers and recovery prompts (ChaseHud), one per player in their team colour.
func _build_chase() -> void:
	var chase := ChaseHud.new()
	chase.name = "ChaseHud"
	($Root as Control).add_child(chase)
	var two := game.is_two_player()
	var colors := {game.player: player_color, game.rival: rival_color}
	var prefixes := {game.player: "p1_" if two else "", game.rival: "p2_" if two else ""}
	var names := {game.player: "P1" if two else "", game.rival: "P2" if two else ""}
	chase.setup(game, colors, prefixes, names)


## The name tags over the kites in the air (KiteTags): YOU / RIVAL (or the friend's name),
## P1 / P2 in two-player; the player's plate filled, the other outlined.
func _build_tags() -> void:
	var tags := KiteTags.new()
	tags.name = "KiteTags"
	($Root as Control).add_child(tags)
	($Root as Control).move_child(tags, 0)  # under the cards, toasts and banners
	var two := game.is_two_player()
	var other := "RIVAL"
	if game.is_online():
		other = game.rival_title().to_upper()
	var names := {game.player: "P1" if two else "YOU", game.rival: "P2" if two else other}
	tags.setup(game, {game.player: player_color, game.rival: rival_color}, names,
		{game.player: true, game.rival: false})


## What to do in a chase, for the status toast (`prefix`: the player's own keys).
func _chase_text(chase: KiteChase, prefix: String) -> String:
	match chase.stage:
		KiteChase.Stage.WATCH:
			return "Line cut! Your kite is coming down - get after it"
		KiteChase.Stage.RUN:
			if chase.can_ride():
				return "Run to your kite - hold %s to ride the bike" % _keys(prefix + "bike", 1)
			return "Run to your kite - down the stairs to the street"
		KiteChase.Stage.WAIT:
			return "Wait for it to come down..."
		KiteChase.Stage.RETURN:
			return "Back to your spot"
	return ""


## A plate with an icon, an optional title (PlateLabel) and a line of text (HudLabel), hidden.
func _plate(style: StringName, icon_name: String, title: String, text: String) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.theme_type_variation = style
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.visible = false
	plate.modulate.a = 0.0
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 10)
	plate.add_child(row)
	var icon := TextureRect.new()
	icon.texture = ICONS[icon_name]
	icon.custom_minimum_size = Vector2(28, 28) if title != "" else Vector2(18, 18)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if title == "":
		icon.self_modulate = Color("5fd8c8")
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", -2)
	row.add_child(col)
	if title != "":
		var t := Label.new()
		t.theme_type_variation = &"PlateLabel"
		t.text = title
		col.add_child(t)
	var l := Label.new()
	l.theme_type_variation = &"HudLabel"
	l.text = text
	col.add_child(l)
	return plate


## Each frame: the gust bar, and the gust plate in or out with the weather's warning.
func _update_weather() -> void:
	var weather := game.weather
	var w := Wind.current
	if _gust_bar and w and w.settings:
		_gust_bar.value = w.gust_level()
	var want := weather != null and weather.gusty and weather.warnings_active()
	if want != _gust_shown:
		_gust_shown = want
		if _gust_tween:
			_gust_tween.kill()
		_gust_tween = create_tween().set_parallel()
		var width := maxf(_gust_plate.get_combined_minimum_size().x, 200.0)
		if want:
			_gust_plate.visible = true
			_gust_slide = -width - 40.0
			_gust_tween.tween_property(self, "_gust_slide", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_gust_tween.tween_property(_gust_plate, "modulate:a", 1.0, 0.18)
		else:
			_gust_tween.tween_property(self, "_gust_slide", -width - 40.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			_gust_tween.tween_property(_gust_plate, "modulate:a", 0.0, 0.24)
			_gust_tween.chain().tween_callback(_gust_plate.hide)
	# Under the wind card, the light toast under the plate when both are up.
	var wind_panel := $Root/WindPanel as Control
	var y := wind_panel.position.y + wind_panel.size.y + 12.0
	_gust_plate.reset_size()
	_gust_plate.position = Vector2(wind_panel.position.x + _gust_slide, y)
	if _gust_plate.visible:
		y += _gust_plate.size.y + 8.0
	_light_toast.reset_size()
	_light_toast.position = Vector2(wind_panel.position.x, y)
	if _light_toast.visible:
		y += _light_toast.size.y + 8.0
	_tail_toast.reset_size()
	_tail_toast.position = Vector2(wind_panel.position.x, y)


## After a launch, how the tail suits the wind: always after the first launch of the match,
## then again only when it doesn't suit.
func _on_tail_launch(flyer: Flyer) -> void:
	if _tail_told.has(flyer) and flyer.tail_verdict() == TailSettings.Verdict.GOOD:
		return
	_tail_told[flyer] = true
	var text := flyer.tail_message()
	var seconds := flyer.tail_settings.message_seconds
	if not _cards.is_empty():
		var c := _cards[_index_of(flyer)]
		(c["note"] as Label).text = text
		if c.get("note_tween"):
			(c["note_tween"] as Tween).kill()
		c["note_tween"] = _fade_note(c["note_toast"], seconds)
		return
	_plate_label(_tail_toast).text = text
	if _tail_tween:
		_tail_tween.kill()
	_tail_toast.visible = true
	_tail_tween = _fade_note(_tail_toast, seconds)


## The tail message now showing ("" when none), for the tests.
func tail_note_text(flyer: Flyer = null) -> String:
	if not _cards.is_empty():
		var c := _cards[_index_of(flyer if flyer else game.player)]
		return (c["note"] as Label).text if (c["note_toast"] as Control).modulate.a > 0.01 else ""
	return _plate_label(_tail_toast).text if _tail_toast.visible else ""


func _fade_note(toast: Control, seconds: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, toast_fade_seconds)
	tw.tween_interval(seconds)
	tw.tween_property(toast, "modulate:a", 0.0, hint_fade_seconds)
	if toast == _tail_toast:
		tw.tween_callback(_tail_toast.hide)
	return tw


static func _plate_label(plate: Control) -> Label:
	var labels := plate.find_children("*", "Label", true, false)
	return labels[labels.size() - 1] as Label


## The light-wind hint: fades in, stays light_hint_seconds, fades out (the weather says when).
func _show_light_hint() -> void:
	if _light_tween:
		_light_tween.kill()
	_light_toast.visible = true
	_light_tween = create_tween()
	_light_tween.tween_property(_light_toast, "modulate:a", 1.0, toast_fade_seconds)
	_light_tween.tween_interval(Weather.SETTINGS.light_hint_seconds)
	_light_tween.tween_property(_light_toast, "modulate:a", 0.0, hint_fade_seconds)
	_light_tween.tween_callback(_light_toast.hide)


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
