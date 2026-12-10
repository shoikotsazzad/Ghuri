class_name CameraRig
extends Camera3D
## Over-the-shoulder camera. Sits upwind of the player's hand and turns to frame
## the player's kite, leaning toward the rival's kite. Before the match it walks ahead of the
## player on their way to the spot, then looks at them from the front for the gear check.
## It only reads game state.

@export var settings: CameraSettings

## The player's flyer (required) and the rival's (optional).
var player: Flyer
var rival: Flyer
## The match (optional): its phase picks the walk and gear check views.
var game: Match

var _look_target := Vector3.ZERO
var _prep_started := false
var _shake := 0.0
var _rng := RandomNumberGenerator.new()


func setup(player_flyer: Flyer, rival_flyer: Flyer, match_node: Match = null) -> void:
	player = player_flyer
	rival = rival_flyer
	game = match_node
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
	if _preparing():
		_prep_view(delta)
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


func _preparing() -> bool:
	return game != null and game.phase == Match.Phase.PREP


## Before the match: walk ahead of the player looking back at them, and ease into the gear
## check view (in front of them, to their right) over the last few metres.
func _prep_view(delta: float) -> void:
	var view := _prep_target()
	# The first frame starts in place (no swoop from the fight camera).
	var t := 1.0 - exp(-settings.walk_smoothing * delta) if _prep_started else 1.0
	_prep_started = true
	global_position = global_position.lerp(view[0], t)
	_look_target = _look_target.lerp(view[1], t)
	look_at(_look_target, Vector3.UP)
	fov = lerpf(fov, view[2], t)


## [position, look target, fov] for the walk or the gear check right now.
func _prep_target() -> Array:
	var frame := player.global_transform.orthonormalized()
	var gear := [frame * settings.gear_offset, frame * settings.gear_target, settings.gear_fov]
	if game.prep != Match.Prep.WALK:
		return gear
	var feet := player.global_position
	var fwd := -frame.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var walk := [feet + fwd * settings.walk_lead + right * settings.walk_side + Vector3.UP * settings.walk_height,
		feet + Vector3.UP * settings.walk_look_height, settings.walk_fov]
	var settle := 1.0 - clampf(game.walk_remaining() / settings.walk_settle_distance, 0.0, 1.0)
	if settle <= 0.0:
		return walk
	# The gear view with the player turned to face downwind, where they will stand.
	var down := Basis.looking_at(_downwind(), Vector3.UP)
	var spot := Transform3D(down, feet)
	gear = [spot * settings.gear_offset, spot * settings.gear_target, settings.gear_fov]
	var w := smoothstep(0.0, 1.0, settle)
	return [(walk[0] as Vector3).lerp(gear[0], w), (walk[1] as Vector3).lerp(gear[1], w), lerpf(walk[2], gear[2], w)]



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
