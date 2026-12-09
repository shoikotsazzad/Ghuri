class_name DevInput
extends Node
## Dev (--dev-input=idle@10-13,pull@14-17,reel@20-22): holds the given actions on the
## parent Flyer between those match seconds, after the player's input or the autopilot
## has set them (for screenshots of a pose). "idle" lets go of everything.

var flyer: Flyer
var _spans: Array[Dictionary] = []
var _clock := 0.0


func _ready() -> void:
	flyer = get_parent() as Flyer
	# After PlayerInput and AIPilot (-10), before the Flyer reads its controls.
	process_physics_priority = -5
	for item in String(Game.flags.get("dev-input", "")).split(",", false):
		var parts := item.split("@")
		var span := parts[1].split("-") if parts.size() == 2 else PackedStringArray()
		if span.size() == 2:
			_spans.append({"action": parts[0], "from": span[0].to_float(), "to": span[1].to_float()})


func _physics_process(delta: float) -> void:
	_clock += delta
	for s in _spans:
		if _clock < s["from"] or _clock >= s["to"]:
			continue
		match s["action"]:
			"idle":
				flyer.pull = false
				flyer.reel = false
				flyer.steer = 0.0
			"pull":
				flyer.pull = true
				flyer.reel = false
			"reel":
				flyer.reel = true
				flyer.pull = false
			"steer_left":
				flyer.steer = -1.0
			"steer_right":
				flyer.steer = 1.0
