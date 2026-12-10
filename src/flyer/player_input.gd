class_name PlayerInput
extends Node
## Reads the Input Map and drives the parent Flyer: pull, steer, reel, the helper launch
## toggle and the ratchet. Single player reads the plain actions ("pull"...); in a local
## two-player match each player reads their own ("p1_pull", "p2_pull"...).

## Put before every action name: "" for single player, "p1_" or "p2_" for two players.
@export var prefix := ""

var flyer: Flyer


func _ready() -> void:
	flyer = get_parent() as Flyer
	# Read input before the flyer runs its reel this frame.
	process_physics_priority = -10


func _physics_process(_delta: float) -> void:
	flyer.pull = Input.is_action_pressed(prefix + "pull")
	flyer.reel = Input.is_action_pressed(prefix + "reel")
	flyer.steer = Input.get_axis(prefix + "steer_left", prefix + "steer_right")
	if Input.is_action_just_pressed(prefix + "helper_launch") and flyer.controls_enabled:
		flyer.toggle_helper()
	if Input.is_action_just_pressed(prefix + "ratchet"):
		flyer.toggle_ratchet()
