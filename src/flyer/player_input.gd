class_name PlayerInput
extends Node
## Reads the Input Map and drives the parent Flyer: pull, steer, reel, the helper launch
## toggle, the ratchet and the bike (in a chase). Single player reads the plain actions ("pull"...); in a local
## two-player match each player reads their own ("p1_pull", "p2_pull"...).

## Put before every action name: "" for single player, "p1_" or "p2_" for two players.
@export var prefix := ""

var flyer: Flyer
var _was_enabled := true
## The press that started the launch (the gear check's START) is still held: not a pull.
var _hold_off := false


func _ready() -> void:
	flyer = get_parent() as Flyer
	# Read input before the flyer runs its reel this frame.
	process_physics_priority = -10


## The pull key held right now isn't a pull until it is let go (a press that closed a story
## line or a menu).
func hold_off() -> void:
	if Input.is_action_pressed(prefix + "pull"):
		_hold_off = true
		flyer.pull = false


func _physics_process(_delta: float) -> void:
	var held := Input.is_action_pressed(prefix + "pull")
	if flyer.controls_enabled and not _was_enabled and held:
		_hold_off = true
	_was_enabled = flyer.controls_enabled
	if not held:
		_hold_off = false
	flyer.pull = held and not _hold_off
	flyer.reel = Input.is_action_pressed(prefix + "reel")
	flyer.want_bike = Input.is_action_pressed(prefix + "bike")
	flyer.steer = Input.get_axis(prefix + "steer_left", prefix + "steer_right")
	if Input.is_action_just_pressed(prefix + "helper_launch") and flyer.controls_enabled:
		flyer.toggle_helper()
	if Input.is_action_just_pressed(prefix + "ratchet"):
		flyer.toggle_ratchet()
