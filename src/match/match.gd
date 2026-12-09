class_name Match
extends Node3D
## One kite fight. Loads the selected location, places both flyers, wires up
## wind, cutting, the AI rival and the camera, and runs the match: countdown,
## a timed fight (the clock keeps running through cuts and respawns), score,
## and the result. The HUD only reads this; it never drives it.

signal phase_changed(phase: Phase)
## A line was cut: `attacker` scores.
signal scored(attacker: Flyer, victim: Flyer)
## A kite hit the ground or a roof (no score, just lost time).
signal kite_crashed(flyer: Flyer)
## A flyer got a new kite after a cut or a crash.
signal kite_relaunched(flyer: Flyer)

enum Phase { COUNTDOWN, PLAYING, FINISHED }
enum Result { NONE, PLAYER_WIN, RIVAL_WIN, DRAW }

const AI_RIVAL := preload("res://tuning/ai_rival.tres")

@export var settings: MatchSettings

@onready var wind: Wind = $Wind
@onready var camera: CameraRig = $CameraRig
@onready var player: Flyer = $Player
@onready var rival: Flyer = $Rival
@onready var cuts: CutManager = $CutManager

var location: Location
var phase := Phase.COUNTDOWN
## Seconds spent in the current phase (game time).
var phase_time := 0.0
## Match clock, s.
var time_left := 0.0
var player_cuts := 0
var rival_cuts := 0
var result := Result.NONE
## Flyer -> game time at which it gets a new kite (while waiting for one).
var respawn_at: Dictionary = {}
var _clock := 0.0


func _ready() -> void:
	var scene := load(Game.location_scene_path()) as PackedScene
	location = scene.instantiate() as Location
	add_child(location)
	move_child(location, 0)
	if location.wind_settings:
		wind.apply_settings(location.wind_settings)
	player.global_transform = location.player_spot.global_transform
	rival.global_transform = location.rival_spot.global_transform
	if Game.autopilot:
		_add_ai(player, rival)  # --autopilot: the AI flies the player's kite too
	else:
		var input := PlayerInput.new()
		input.name = "PlayerInput"
		player.add_child(input)
	_add_ai(rival, player)
	player.kite_crashed.connect(_on_kite_crashed)
	rival.kite_crashed.connect(_on_kite_crashed)
	cuts.register(player)
	cuts.register(rival)
	cuts.line_cut.connect(_on_line_cut)
	time_left = settings.duration
	player.launch_kite()
	rival.launch_kite()
	camera.setup(player, rival)
	_set_phase(Phase.COUNTDOWN)
	if Game.flags.has("debug-cut"):
		get_tree().create_timer(float(Game.flags["debug-cut"])).timeout.connect(
			func() -> void: cuts.debug_cut(rival, player))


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
		Phase.COUNTDOWN:
			if phase_time >= settings.countdown:
				_set_phase(Phase.PLAYING)
		Phase.PLAYING:
			time_left = maxf(time_left - delta, 0.0)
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
	var live := p == Phase.PLAYING
	player.controls_enabled = live
	rival.controls_enabled = live
	cuts.enabled = live
	phase_changed.emit(p)


func _on_line_cut(victim: Flyer, attacker: Flyer, _point: Vector3) -> void:
	camera.shake(camera.settings.cut_shake)
	if phase != Phase.PLAYING:
		return
	if attacker == player:
		player_cuts += 1
	else:
		rival_cuts += 1
	scored.emit(attacker, victim)
	if settings.cuts_to_win > 0 and maxi(player_cuts, rival_cuts) >= settings.cuts_to_win:
		_finish()
	else:
		respawn_at[victim] = _clock + settings.respawn_delay


func _on_kite_crashed(flyer: Flyer) -> void:
	kite_crashed.emit(flyer)
	if phase != Phase.FINISHED and not respawn_at.has(flyer):
		respawn_at[flyer] = _clock + settings.crash_respawn_delay


func _relaunch(flyer: Flyer) -> void:
	flyer.launch_kite()
	if settings.renew_line_on_respawn:
		var other := rival if flyer == player else player
		if other.has_kite_in_air():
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		Game.restart_match()
	elif event.is_action_pressed("menu"):
		Game.go_to_title()
