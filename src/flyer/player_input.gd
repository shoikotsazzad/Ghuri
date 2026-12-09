class_name PlayerInput
extends Node
## Reads the Input Map and drives the parent Flyer's pull and steer.

var flyer: Flyer


func _ready() -> void:
	flyer = get_parent() as Flyer
	# Read input before the flyer runs its reel this frame.
	process_physics_priority = -10


func _physics_process(_delta: float) -> void:
	flyer.pull = Input.is_action_pressed("pull")
	flyer.steer = Input.get_axis("steer_left", "steer_right")
