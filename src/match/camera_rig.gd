class_name CameraRig
extends Camera3D
## Over-the-shoulder camera. Sits upwind of the player's hand and turns to frame
## the player's kite, leaning toward the rival's kite. It only reads game state.

@export var settings: CameraSettings

## The player's flyer (required) and the rival's (optional).
var player: Flyer
var rival: Flyer

var _look_target := Vector3.ZERO
var _shake := 0.0
var _rng := RandomNumberGenerator.new()


func setup(player_flyer: Flyer, rival_flyer: Flyer) -> void:
	player = player_flyer
	rival = rival_flyer
	global_position = _desired_position()
	_look_target = _desired_look_target()
	look_at(_look_target, Vector3.UP)
	fov = settings.min_fov


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _process(delta: float) -> void:
	if player == null or settings == null:
		return
	if Game.flags.has("camera"):
		_fixed_camera()
		return
	var pos_t := 1.0 - exp(-settings.position_smoothing * delta)
	var look_t := 1.0 - exp(-settings.look_smoothing * delta)
	global_position = global_position.lerp(_desired_position(), pos_t)
	_look_target = _look_target.lerp(_desired_look_target(), look_t)
	look_at(_look_target, Vector3.UP)
	if _shake > 0.001:
		global_position += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake
		_shake *= exp(-settings.shake_decay * delta)
	var fov_t := 1.0 - exp(-settings.fov_smoothing * delta)
	fov = lerpf(fov, _desired_fov(), fov_t)


func _downwind() -> Vector3:
	if Wind.current:
		return Wind.current.mean_direction()
	return -player.global_basis.z


func _desired_position() -> Vector3:
	var fwd := _downwind()
	var right := fwd.cross(Vector3.UP).normalized()
	return player.hand_position() - fwd * settings.back_distance + Vector3.UP * settings.height + right * settings.side_offset


func _desired_look_target() -> Vector3:
	var kites := _kite_focus()
	var cam := global_position
	var to_hand := (player.hand_position() - cam).normalized()
	var to_kites := (kites - cam).normalized()
	return cam + to_hand.slerp(to_kites, settings.kite_weight) * 10.0


## Point between the kites the camera cares about (own kite, leaning to the rival's).
func _kite_focus() -> Vector3:
	var base := _idle_target()
	if player.has_kite():
		base = player.kite_position()
	if rival and rival.has_kite_in_air():
		return base.lerp(rival.kite_position(), settings.rival_bias * 0.5)
	return base


func _idle_target() -> Vector3:
	return player.hand_position() + _downwind() * settings.idle_look_offset.x + Vector3.UP * settings.idle_look_offset.y


func _desired_fov() -> float:
	var points: Array[Vector3] = [player.hand_position(), _kite_focus()]
	if player.has_kite():
		points.append(player.kite_position())
	if rival and rival.has_kite_in_air():
		points.append(rival.kite_position())
	var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 1.0)
	var max_angle := 0.0
	for p in points:
		var local := global_basis.inverse() * (p - global_position)
		if local.z > -0.1:
			max_angle = PI
			continue
		# Angle from the view axis; horizontal offsets count less on wide screens.
		var horiz := absf(atan2(local.x, -local.z)) / aspect
		var vert := absf(atan2(local.y, -local.z))
		max_angle = maxf(max_angle, maxf(horiz, vert))
	var wanted := rad_to_deg(max_angle * 2.0) * settings.fov_margin
	return clampf(wanted, settings.min_fov, settings.max_fov)


## Dev (--camera=px,py,pz,tx,ty,tz): a fixed camera for close-up screenshots,
## placed and aimed in the player's frame (x right, y up, -z toward downwind).
func _fixed_camera() -> void:
	var v := String(Game.flags["camera"]).split_floats(",")
	if v.size() < 6:
		return
	var frame := player.global_transform
	global_position = frame * Vector3(v[0], v[1], v[2])
	look_at(frame * Vector3(v[3], v[4], v[5]), Vector3.UP)
	fov = v[6] if v.size() > 6 else 50.0
