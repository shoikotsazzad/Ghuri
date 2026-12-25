class_name FrameProbe
extends Node
## Dev (--frame-log): two of these, one run first and one last in each process and physics
## step, time what the scripts and nodes take in a frame, apart from rendering.

## The probe that runs first records the start; the last one adds up the time since.
var first := true
var partner: FrameProbe
## This frame's time in _process and in _physics_process (all steps), ms.
var process_ms := 0.0
var physics_ms := 0.0
var _t0 := 0
var _p0 := 0


func _init(is_first: bool) -> void:
	first = is_first
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100000 if first else 100000
	process_physics_priority = -100000 if first else 100000


func _process(_delta: float) -> void:
	if first:
		_t0 = Time.get_ticks_usec()
	else:
		process_ms = (Time.get_ticks_usec() - partner._t0) / 1000.0


func _physics_process(_delta: float) -> void:
	if first:
		_p0 = Time.get_ticks_usec()
	else:
		physics_ms += (Time.get_ticks_usec() - partner._p0) / 1000.0


## The physics time collected since the last call (the frame's steps), then starts again.
func take_physics() -> float:
	var ms := physics_ms
	physics_ms = 0.0
	return ms
