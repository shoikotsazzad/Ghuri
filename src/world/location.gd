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

@export_group("Chase")
## Where a cut kite can come down: Marker3D children on the floor (the street, open ground).
@export var landing_spots: Node3D
## The way from player_spot to the street for a chase: a node with "WayOut" (Marker3D children
## from the spot to a door), "StreetDoor" (a Marker3D where they come out, its -Z the way out)
## and "Street" (Marker3D children from that door into the street). None: straight there.
@export var player_chase_route: Node3D
## The same from rival_spot (player 2 in a local match).
@export var rival_chase_route: Node3D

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


## The landing spots for cut kites in world space (empty: none).
func landing_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	if landing_spots:
		for c in landing_spots.get_children():
			if c is Node3D:
				out.append((c as Node3D).global_position)
	return out


## The way to the street from the player's spot (or the rival's): {"way_out": points from the
## spot to the door, "street": points from the street door on, "door": the street door's
## transform (when "has_door")}. Empty lists and no door: run straight there.
func chase_route(for_rival: bool) -> Dictionary:
	var route := rival_chase_route if for_rival else player_chase_route
	var out := {"way_out": PackedVector3Array(), "street": PackedVector3Array(), "has_door": false,
		"door": Transform3D.IDENTITY}
	if route == null:
		return out
	for key: String in ["way_out", "street"]:
		var holder := route.get_node_or_null("WayOut" if key == "way_out" else "Street")
		if holder == null:
			continue
		var pts := PackedVector3Array()
		for c in holder.get_children():
			if c is Node3D:
				pts.append((c as Node3D).global_position)
		out[key] = pts
	var door := route.get_node_or_null("StreetDoor") as Node3D
	if door:
		out["has_door"] = true
		out["door"] = door.global_transform
	return out
