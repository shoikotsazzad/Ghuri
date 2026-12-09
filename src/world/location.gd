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
