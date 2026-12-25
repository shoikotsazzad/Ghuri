@tool
class_name SocialSettings
extends Resource
## The neighbours on the roofs round the player's (and the two spectators in the field): how
## many, how they react to cuts, and what they say in their speech bubbles. Who stands where,
## in what clothes and whether they tease is in each location's Social/People markers.

## Neighbours on (off: nobody stands on the other roofs).
@export var enabled := true
## The most people one location shows (each costs about a millisecond a frame to draw).
@export_range(0, 12) var max_people := 6

@export_group("Reactions")
## How long a cheer, sulk or tease lasts, s.
@export_range(0.5, 20.0, 0.1) var reaction_seconds := 3.5
## Each person reacts up to this long after the moment (they don't all jump at once), s.
@export_range(0.0, 3.0, 0.05) var reaction_stagger := 0.7
## While your lines are crossed and your line's health is under this, a teaser taunts.
@export_range(0.0, 1.0, 0.01) var trouble_health := 0.45
## How often they turn to follow the kites, s.
@export_range(0.1, 5.0, 0.1) var face_every := 1.0

@export_group("Speech bubbles")
## At least this long between two bubbles, s.
@export_range(0.0, 60.0, 0.5) var bubble_gap := 8.0
## How long a bubble stays up, s.
@export_range(0.5, 10.0, 0.1) var bubble_seconds := 3.2
## Bubbles sit this far above the head on screen, px.
@export_range(0.0, 120.0, 1.0) var bubble_lift := 14.0
## Lines when your side cuts a kite or wins (no line repeats until every one has been said).
@export var cheer_lines := PackedStringArray()
## Lines from a teasing neighbour when you lose a kite, lose the match or your line is in
## trouble (never from the field's spectators).
@export var tease_lines := PackedStringArray()
## Kind lines when you lose a kite or the match.
@export var loss_lines := PackedStringArray()
