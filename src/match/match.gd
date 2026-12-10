class_name Match
extends Node3D
## One kite fight. Loads the selected location, places both flyers, wires up
## wind, cutting, the AI rival and the camera, and runs the match:
##   LAUNCH     kites start on the ground; both flyers launch (clock stopped, no cutting)
##   COUNTDOWN  both kites are up; 3, 2, 1 (no cutting)
##   PLAYING    a timed fight (the clock keeps running through cuts and respawns)
##   FINISHED   the result; both flyers land their kites and pack up
## The HUD only reads this; it never drives it.

signal phase_changed(phase: Phase)
## A line was cut: `attacker` scores.
signal scored(attacker: Flyer, victim: Flyer)
## A kite hit the ground or a roof (no score, just lost time).
signal kite_crashed(flyer: Flyer)
## A flyer got a new kite (on the ground) after a cut or a crash.
signal kite_relaunched(flyer: Flyer)
## Both flyers have packed their kites away after the match.
signal packed_up

enum Phase { LAUNCH, COUNTDOWN, PLAYING, FINISHED }
enum Result { NONE, PLAYER_WIN, RIVAL_WIN, DRAW }

const AI_RIVAL := preload("res://tuning/ai_rival.tres")

@export var settings: MatchSettings

@onready var wind: Wind = $Wind
@onready var camera: CameraRig = $CameraRig
@onready var player: Flyer = $Player
@onready var rival: Flyer = $Rival
@onready var cuts: CutManager = $CutManager

var location: Location
var phase := Phase.LAUNCH
## Seconds spent in the current phase (game time).
var phase_time := 0.0
## Match clock, s.
var time_left := 0.0
var player_cuts := 0
var rival_cuts := 0
var result := Result.NONE
## Flyer -> game time at which it gets a new kite (while waiting for one).
var respawn_at: Dictionary = {}
## True once both flyers have packed up after the match.
var all_packed := false
## Seconds the player's kite was up during the fight (for the result screen and XP).
var player_air_time := 0.0
## The kite the player flies this match.
var player_kite: KiteType
## Lines the player lost too soon after their kite went up, under their spool's
## early-snap rule (an XP penalty on the result screen).
var player_early_snaps := 0
var _clock := 0.0
## Flyer -> game time its current kite went up.
var _up_since: Dictionary = {}
## Game time the fight began (lines can't be cut before it).
var _fight_start := 0.0


func _ready() -> void:
	if Game.flags.has("match-seconds"):  # dev: a shorter match (to watch the pack-up)
		settings = settings.duplicate()
		settings.duration = float(Game.flags["match-seconds"])
	var scene := load(Game.location_scene_path()) as PackedScene
	location = scene.instantiate() as Location
	add_child(location)
	move_child(location, 0)
	if location.wind_settings:
		wind.apply_settings(location.wind_settings)
	player.global_transform = location.player_spot.global_transform
	rival.global_transform = location.rival_spot.global_transform
	for f: Flyer in [player, rival]:
		f.face_downwind()
		# A nosedive crash last match leaves the kite handling worse this match.
		f.handling = 1.0 - Game.take_penalty(f.name)
		if Game.flags.has("helper-launch"):
			f.use_helper = true
		f.nosedive_crashed.connect(_on_nosedive_crashed)
		f.kite_packed.connect(_on_kite_packed)
		f.kite_launched.connect(_on_kite_launched)
	_apply_kite(player, Game.player_kite())
	player.spool_type = Game.player_spool()
	rival.spool_type = Profile.SPOOLS.starter()
	player.keep_helper_clear_of(rival.global_position)
	rival.keep_helper_clear_of(player.global_position)
	if Game.autopilot:
		_add_ai(player, rival)  # --autopilot: the AI flies the player's kite too
	else:
		var input := PlayerInput.new()
		input.name = "PlayerInput"
		player.add_child(input)
	if Game.flags.has("dev-input"):
		player.add_child(DevInput.new())  # dev: hold actions at set times (screenshots)
	_add_ai(rival, player)
	player.kite_crashed.connect(_on_kite_crashed)
	rival.kite_crashed.connect(_on_kite_crashed)
	cuts.register(player)
	cuts.register(rival)
	cuts.line_cut.connect(_on_line_cut)
	time_left = settings.duration
	player.ground_kite()
	rival.ground_kite()
	camera.setup(player, rival)
	_set_phase(Phase.LAUNCH)
	if Game.flags.has("debug-cut"):
		get_tree().create_timer(float(Game.flags["debug-cut"])).timeout.connect(
			func() -> void: cuts.debug_cut(rival, player))


## The chosen kite's physics and paper colours (the line keeps the team colour).
func _apply_kite(flyer: Flyer, k: KiteType) -> void:
	if k == null:
		return
	player_kite = k
	if k.kite_settings:
		flyer.kite_settings = k.kite_settings
	flyer.kite_body_color = k.body_color
	flyer.kite_top_color = k.top_color
	flyer.kite_tail_color = k.tail_color


func _add_ai(flyer: Flyer, opponent: Flyer) -> AIPilot:
	var ai := AIPilot.new()
	ai.name = "AIPilot"
	ai.settings = AI_RIVAL
	ai.opponent = opponent
	ai.cuts = cuts
	flyer.add_child(ai)
	return ai


func _physics_process(delta: float) -> void:
	_clock += delta
	phase_time += delta
	match phase:
		Phase.LAUNCH:
			var up := func(f: Flyer) -> bool:
				return f.is_kite_up(settings.launch_ready_line, settings.launch_ready_height)
			if (up.call(player) and up.call(rival)) or phase_time >= settings.launch_time_limit:
				_set_phase(Phase.COUNTDOWN)
		Phase.COUNTDOWN:
			if phase_time >= settings.countdown:
				_set_phase(Phase.PLAYING)
		Phase.PLAYING:
			time_left = maxf(time_left - delta, 0.0)
			if player.has_kite_in_air():
				player_air_time += delta
			if time_left <= 0.0:
				_finish()
	# New kites for flyers whose wait is over (also during the countdown).
	for flyer: Flyer in respawn_at.keys():
		if _clock >= float(respawn_at[flyer]) and phase != Phase.FINISHED:
			respawn_at.erase(flyer)
			_relaunch(flyer)


## Seconds until this flyer gets a new kite, or -1 when it isn't waiting.
func respawn_in(flyer: Flyer) -> float:
	return maxf(float(respawn_at[flyer]) - _clock, 0.0) if respawn_at.has(flyer) else -1.0


func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0
	if p == Phase.PLAYING:
		_fight_start = _clock
	player.controls_enabled = p != Phase.FINISHED
	rival.controls_enabled = p != Phase.FINISHED
	cuts.enabled = p == Phase.PLAYING
	phase_changed.emit(p)


func _on_line_cut(victim: Flyer, attacker: Flyer, _point: Vector3) -> void:
	camera.shake(camera.settings.cut_shake)
	if phase != Phase.PLAYING:
		return
	if attacker == player:
		player_cuts += 1
	else:
		rival_cuts += 1
	if victim == player and _snapped_early(victim):
		player_early_snaps += 1
	scored.emit(attacker, victim)
	if settings.cuts_to_win > 0 and maxi(player_cuts, rival_cuts) >= settings.cuts_to_win:
		_finish()
	else:
		respawn_at[victim] = _clock + settings.respawn_delay


func _on_kite_launched(flyer: Flyer) -> void:
	_up_since[flyer] = _clock


## True when this flyer's line went within its spool's early-snap time of the kite
## going up (counted from the start of the fight for a kite launched before it).
func _snapped_early(flyer: Flyer) -> bool:
	var rule := flyer.spool_type.early_snap_seconds if flyer.spool_type else 0.0
	if rule <= 0.0 or not _up_since.has(flyer):
		return false
	return _clock - maxf(float(_up_since[flyer]), _fight_start) < rule


func _on_kite_crashed(flyer: Flyer) -> void:
	kite_crashed.emit(flyer)
	if flyer == player:
		camera.shake(camera.settings.crash_shake)
	if phase != Phase.FINISHED and not respawn_at.has(flyer):
		respawn_at[flyer] = _clock + settings.crash_respawn_delay


## Reeled in too fast and crashed: this flyer handles worse next match.
func _on_nosedive_crashed(flyer: Flyer) -> void:
	Game.add_penalty(flyer.name, flyer.launch_settings.nosedive_handling_penalty)


func _on_kite_packed(_flyer: Flyer) -> void:
	if not all_packed and player.kite_state == Flyer.KiteState.PACKED and rival.kite_state == Flyer.KiteState.PACKED:
		all_packed = true
		packed_up.emit()


## A new kite on the ground at the flyer's feet: they launch it again.
func _relaunch(flyer: Flyer) -> void:
	flyer.ground_kite()
	if settings.renew_line_on_respawn:
		var other := rival if flyer == player else player
		if other.has_line():
			other.line.health = 1.0
	kite_relaunched.emit(flyer)


func _finish() -> void:
	if player_cuts > rival_cuts:
		result = Result.PLAYER_WIN
	elif rival_cuts > player_cuts:
		result = Result.RIVAL_WIN
	else:
		result = Result.DRAW
	respawn_at.clear()
	_set_phase(Phase.FINISHED)
	player.start_pack_up()
	rival.start_pack_up()


func _unhandled_input(event: InputEvent) -> void:
	# Esc (menu) belongs to the pause menu and the result screen.
	if event.is_action_pressed("restart"):
		Game.restart_match()
