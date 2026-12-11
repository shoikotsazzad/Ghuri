class_name IntroWalk
extends Node
## The walk to the spot before a match: moves a flyer along a path of points (carrying the
## kite and spool; the CharacterModel plays the walk or the jog from the speed), then turns
## them round with the wind at their back. A door on the way (the rooftop's stair door) swings
## open first and shuts behind them. Emits `finished` at the spot. Gameplay code: it moves
## the flyer, and the camera and the CharacterModel only watch.

signal finished

var flyer: Flyer
var settings: PrepSettings
## The way to walk, in world space; the last point is the spot.
var points := PackedVector3Array()
## A door to open at the start (optional): it swings out on the edge away from the spot.
var door: Node3D
## The story's walk: the flyer only walks while their pull is held (the turn at the spot
## still happens by itself).
var hold_to_walk := false
var done := false

var _index := 1
var _wait := 0.0
var _face := -1.0
var _face_from := Basis.IDENTITY
var _door_rest := Transform3D.IDENTITY
var _door_hinge := Vector3.ZERO
var _door_sign := 1.0
var _door_open := 0.0
var _door_goal := 0.0
var _door_close_at := -1.0
var _clock := 0.0


func _ready() -> void:
	# Move the flyer before it places its carried kite this frame.
	process_physics_priority = -20


## Start at the first point, facing along the path.
func begin() -> void:
	if points.size() < 2:
		_finish_now()
		return
	flyer.global_position = points[0]
	var dir := _flat(points[1] - points[0])
	if dir.length_squared() > 1e-6:
		flyer.global_basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	_wait = settings.start_delay
	if door:
		_door_rest = door.global_transform
		# Hinge on the edge away from where the path turns, and swing out toward the spot.
		var side := door.global_basis.x.normalized()
		var spot := _flat(points[points.size() - 1] - _door_rest.origin)
		var edge := -1.0 if side.dot(spot) > 0.0 else 1.0
		_door_hinge = _door_rest.origin + side * edge * _door_half_width()
		var swung := Basis(Vector3.UP, PI * 0.5) * (_door_rest.origin - _door_hinge)
		_door_sign = 1.0 if _flat(swung).dot(spot) > 0.0 else -1.0
		_door_goal = 1.0


## Jump to the spot at once (the player skipped the walk).
func skip() -> void:
	if done:
		return
	_finish_now()


func _physics_process(delta: float) -> void:
	if done or flyer == null:
		return
	_clock += delta
	_update_door(delta)
	if _wait > 0.0:
		_wait -= delta
		return
	if _index < points.size():
		if not hold_to_walk or flyer.pull:
			_walk(delta)
	elif _face < 0.0:
		_face = 0.0
		_face_from = flyer.global_basis.orthonormalized()
	else:
		_face = minf(_face + delta / settings.face_time, 1.0)
		var down := _flat(Wind.current.mean_direction() if Wind.current else -flyer.global_basis.z).normalized()
		var goal := Basis.looking_at(down, Vector3.UP)
		flyer.global_basis = _face_from.slerp(goal, smoothstep(0.0, 1.0, _face))
		if _face >= 1.0:
			done = true
			flyer.face_downwind()
			finished.emit()


func _walk(delta: float) -> void:
	var p := flyer.global_position
	var a := points[_index - 1]
	var b := points[_index]
	var to := _flat(b - p)
	var speed := settings.walk_speed
	if settings.jog_speed > settings.walk_speed and _remaining(p) > settings.walk_last_distance:
		speed = settings.jog_speed
	var step := speed * delta
	if to.length() <= step:
		p = b
		_index += 1
	else:
		p += to.normalized() * step
		var seg := _flat(b - a).length()
		var t := 1.0 - to.length() / seg if seg > 1e-4 else 1.0
		p.y = lerpf(a.y, b.y, t)
	flyer.global_position = p
	if to.length_squared() > 1e-6:
		var want := Basis.looking_at(to.normalized(), Vector3.UP)
		flyer.global_basis = flyer.global_basis.orthonormalized().slerp(want, 1.0 - exp(-settings.turn_rate * delta))
	if door and _door_close_at < 0.0 and _passed_door(p):
		_door_close_at = _clock + settings.door_close_delay


## Path length left from `p` to the spot, m (flat).
func _remaining(p: Vector3) -> float:
	var total := _flat(points[_index] - p).length()
	for i in range(_index, points.size() - 1):
		total += _flat(points[i + 1] - points[i]).length()
	return total


func _finish_now() -> void:
	if points.size() > 0:
		flyer.global_position = points[points.size() - 1]
	flyer.face_downwind()
	_index = points.size()
	_wait = 0.0
	done = true
	if door:
		_door_goal = 0.0
		_door_open = 0.0
		_place_door()
	finished.emit()


# --- The door -----------------------------------------------------------------

func _update_door(delta: float) -> void:
	if door == null:
		return
	if _door_close_at >= 0.0 and _clock >= _door_close_at:
		_door_goal = 0.0
	if is_equal_approx(_door_open, _door_goal):
		return
	_door_open = move_toward(_door_open, _door_goal, delta / settings.door_time)
	_place_door()


func _place_door() -> void:
	var angle := _door_sign * deg_to_rad(settings.door_angle) * smoothstep(0.0, 1.0, _door_open)
	var turn := Basis(Vector3.UP, angle)
	var xf := _door_rest
	xf.origin = _door_hinge + turn * (_door_rest.origin - _door_hinge)
	xf.basis = turn * _door_rest.basis
	door.global_transform = xf


## True once the walker is a little way out past the door (on the side its front faces).
func _passed_door(p: Vector3) -> bool:
	var front := -_door_rest.basis.z.normalized()
	if front.dot(_flat(points[points.size() - 1] - _door_rest.origin)) < 0.0:
		front = -front
	return front.dot(_flat(p - _door_rest.origin)) > 1.2


func _door_half_width() -> float:
	var size: Variant = door.get("size")
	return (size as Vector3).x * 0.5 if size is Vector3 else 0.5


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
