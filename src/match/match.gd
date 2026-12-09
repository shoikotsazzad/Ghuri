class_name Match
extends Node3D
## One kite fight. Loads the selected location, places both flyers and wires
## up wind and camera.

@onready var wind: Wind = $Wind
@onready var camera: CameraRig = $CameraRig
@onready var player: Flyer = $Player
@onready var rival: Flyer = $Rival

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
	var input := PlayerInput.new()
	input.name = "PlayerInput"
	player.add_child(input)
	player.kite_crashed.connect(_on_kite_crashed)
	rival.kite_crashed.connect(_on_kite_crashed)
	player.launch_kite()
	rival.launch_kite()
	camera.setup(player, rival)


func _on_kite_crashed(flyer: Flyer) -> void:
	await get_tree().create_timer(1.5).timeout
	flyer.launch_kite()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		Game.restart_match()
	elif event.is_action_pressed("menu"):
		Game.go_to_title()
