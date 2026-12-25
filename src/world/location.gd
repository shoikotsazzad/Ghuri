class_name Location
extends Node3D
## Root of a playable location scene. Holds the spawn spots and the wind for
## this place. A spot's -Z axis should face roughly downwind.

@export var display_name := "Rooftop"
@export var wind_settings: WindSettings
## Where the player stands (feet position).
@export var player_spot: Marker3D
## Where the AI rival stands (feet position).
@export var rival_spot: Marker3D

@export_group("Walk to the spot")
## The player's walk before the match: Marker3D children, in order (feet positions). The walk
## ends at player_spot. None: no walk, the match starts with the player at the spot.
@export var walk_path: Node3D
## A door the player comes out through (the rooftop's stair door). It swings open first.
@export var walk_door: Node3D
## A fixed camera that turns to watch the walk (a doorway is easier to see from outside).
## None: the camera follows behind the player.
@export var walk_camera: Marker3D

@export_group("Drawing")
## At run time, bake the blocks (all but walk_door) into a few meshes per material, for far
## fewer draw calls (StaticMerge). Off: every block draws on its own.
@export var merge_blocks := true


func _ready() -> void:
	if merge_blocks and not Engine.is_editor_hint():
		var skip: Array[Node] = []
		if walk_door:
			skip.append(walk_door)
		StaticMerge.merge(self, skip)


## The walk to player_spot in world space (empty when there is no walk path).
func walk_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	if walk_path == null or player_spot == null:
		return out
	for c in walk_path.get_children():
		if c is Node3D:
			out.append((c as Node3D).global_position)
	if not out.is_empty():
		out.append(player_spot.global_position)
	return out
