class_name Flyer
extends Node3D
## A kite flyer: a placeholder person holding a spool. Owns one kite and its line.

@export var display_name := "YOU"
@export var shirt_color := Color(0.80, 0.18, 0.15)

@onready var hand: Marker3D = $Hand


func _ready() -> void:
	var body := $Body as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = shirt_color
	body.material_override = mat


func hand_position() -> Vector3:
	return hand.global_position


func has_kite_in_air() -> bool:
	return false


func kite_position() -> Vector3:
	return hand_position()
