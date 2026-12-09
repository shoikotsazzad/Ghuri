class_name Match
extends Node3D
## One kite fight. Loads the selected location, places both flyers and wires
## up wind, cutting, the AI rival and the camera.

const AI_RIVAL := preload("res://tuning/ai_rival.tres")

@onready var wind: Wind = $Wind
@onready var camera: CameraRig = $CameraRig
@onready var player: Flyer = $Player
@onready var rival: Flyer = $Rival
@onready var cuts: CutManager = $CutManager

var location: Location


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
	player.launch_kite()
	rival.launch_kite()
	camera.setup(player, rival)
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


func _on_kite_crashed(flyer: Flyer) -> void:
	await get_tree().create_timer(1.5).timeout
	flyer.launch_kite()


func _on_line_cut(victim: Flyer, _attacker: Flyer, _point: Vector3) -> void:
	camera.shake(camera.settings.cut_shake)
	# Temporary until the match loop: relaunch the cut flyer after a moment.
	await get_tree().create_timer(3.0).timeout
	victim.launch_kite()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		Game.restart_match()
	elif event.is_action_pressed("menu"):
		Game.go_to_title()
