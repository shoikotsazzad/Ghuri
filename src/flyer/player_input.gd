class_name PlayerInput
extends Node
## Reads the Input Map and drives the parent Flyer: pull, steer, reel, and the
## helper launch toggle.

var flyer: Flyer


func _ready() -> void:
	flyer = get_parent() as Flyer
	# Read input before the flyer runs its reel this frame.
	process_physics_priority = -10


func _physics_process(_delta: float) -> void:
	flyer.pull = Input.is_action_pressed("pull")
	flyer.reel = Input.is_action_pressed("reel")
	flyer.steer = Input.get_axis("steer_left", "steer_right")
	if Input.is_action_just_pressed("helper_launch") and flyer.controls_enabled:
		flyer.toggle_helper()
