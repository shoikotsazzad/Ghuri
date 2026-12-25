class_name CameraRig
extends Camera3D
## Over-the-shoulder camera. Sits upwind of the player's hand and turns to frame
## the player's kite, leaning toward the rival's kite. Before the match it walks ahead of the
## player on their way to the spot, then looks at them from the front for the gear check.
## In a local two-player match it is one shared camera upwind of both flyers that keeps both
## flyers and both kites in view, widening and then pulling back smoothly as they spread, and
## staying out of walls. It only reads game state.

@export var settings: CameraSettings

## The player's flyer (required) and the rival's (optional).
var player: Flyer
var rival: Flyer
## The match (optional): its phase picks the walk and gear check views.
var game: Match

var _look_target := Vector3.ZERO
var _prep_started := false
var _shared_started := false
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
## The player was moved in one go (a chase's door or the way back): cut, don't swoop.
var _snap := false
var _last_feet := Vector3.ZERO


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
	if game != null and game.is_two_player():
		_shared_view(delta)
		return
	if _preparing():
		_prep_view(delta)
		return
	_snap = player.global_position.distance_to(_last_feet) > 4.0
	_last_feet = player.global_position
	var chase := game.chase_of(player) if game else null
	if chase and chase.is_away():
		_chase_view(delta, chase)
		return
	var pos_t := 1.0 - exp(-settings.position_smoothing * delta) if not _snap else 1.0
	var look_t := 1.0 - exp(-settings.look_smoothing * delta) if not _snap else 1.0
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



## Chasing a cut kite (single player): behind the runner looking ahead, out of walls; at the
## kite, a view from in front of them, to their right (they face the kite).
func _chase_view(delta: float, chase: KiteChase) -> void:
	var s := settings
	var frame := player.global_transform.orthonormalized()
	var feet := player.global_position
	var pos: Vector3
	var look: Vector3
	var want_fov := s.chase_fov
	if chase.stage == KiteChase.Stage.WAIT or chase.stage == KiteChase.Stage.RECOVER:
		pos = frame * s.chase_recover_offset
		look = frame * s.chase_recover_target
		want_fov = s.chase_recover_fov
	else:
		var fwd := -frame.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 1e-3 else _downwind()
		pos = feet - fwd * s.chase_back + Vector3.UP * s.chase_height
		look = feet + fwd * s.chase_look_ahead + Vector3.UP * s.chase_look_height
	var head := feet + Vector3.UP * 1.4
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(head, pos, 1))
		if not hit.is_empty():
			pos = (hit["position"] as Vector3) + (head - pos).normalized() * s.chase_wall_margin
	var t := 1.0 - exp(-s.chase_smoothing * delta) if not _snap else 1.0
	global_position = global_position.lerp(pos, t)
	_look_target = _look_target.lerp(look, t)
	look_at(_look_target, Vector3.UP)
	fov = lerpf(fov, want_fov, t)


## Local two-player: one camera for both players (also during the gear check, so the launch
## starts from the same view).
func _shared_view(delta: float) -> void:
	var view := _shared_target()
	var t := 1.0 - exp(-settings.shared_smoothing * delta) if _shared_started else 1.0
	_shared_started = true
	global_position = global_position.lerp(view[0], t)
	_look_target = _look_target.lerp(view[1], t)
	look_at(_look_target, Vector3.UP)
	# Widen quickly (a kite dashing out of frame), narrow slowly.
	var tw := 1.0 - exp(-settings.shared_widen_smoothing * delta) if view[2] > fov else t
	fov = lerpf(fov, view[2], maxf(tw, t))
	if _shake > 0.001:
		global_position += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake
		_shake *= exp(-settings.shake_decay * delta)


## [position, look target, fov] for the shared camera: upwind of the point between the two
## hands; the view widens to keep both flyers (feet above the line cards) and both kites in
## frame, and past shared_max_fov it pulls back. A ray from the flyers keeps it out of walls.
func _shared_target() -> Array:
	var s := settings
	var fwd := _downwind()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var hands := (_framed_hand(player) + _framed_hand(rival)) * 0.5
	# The flyers' feet come first (they keep clear of the line cards), then heads and kites.
	# A player off chasing their kite is framed at their spot: the HUD's marker follows them.
	var points: Array[Vector3] = [_framed_feet(player), _framed_feet(rival),
		_framed_hand(player) + Vector3.UP * 0.4, _framed_hand(rival) + Vector3.UP * 0.4]
	for f: Flyer in [player, rival]:
		if f.has_kite() and not _away(f):
			points.append(f.kite_position())
	var base := hands - fwd * s.shared_back_distance + Vector3.UP * s.shared_height
	var frame := _frame_from(base, fwd, points)
	var back := 0.0
	if frame.z > deg_to_rad(s.shared_max_fov):
		# Pull back (rising a little) until the view fits.
		var lo := 0.0
		var hi := s.shared_max_pull_back
		for i in 12:
			var mid := (lo + hi) * 0.5
			if _frame_from(base - fwd * mid + Vector3.UP * mid * 0.2, fwd, points).z > deg_to_rad(s.shared_max_fov):
				lo = mid
			else:
				hi = mid
		back = hi
	var cam := base - fwd * back + Vector3.UP * back * 0.2
	# Out of walls and roofs: stop short of anything between the flyers and the camera.
	var from := hands + Vector3.UP * 1.2
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, cam, 1))
		if not hit.is_empty():
			cam = (hit["position"] as Vector3) + (from - cam).normalized() * s.shared_wall_margin
		# A wall right beside the camera would fill a side of the screen: rise until both edges
		# of the view see past it.
		var look := Vector3(hands.x - cam.x, 0.0, hands.z - cam.z)
		look = look.normalized() if look.length() > 0.1 else fwd
		var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 1.0)
		var edge := atan(tan(deg_to_rad(fov) * 0.5) * aspect) * 0.9
		var rise := 0.0
		while rise < s.shared_max_rise and _edge_blocked(space, cam + Vector3.UP * rise, look, edge):
			rise += s.shared_rise_step
		cam += Vector3.UP * rise
	var v := clampf(_frame_from(cam, fwd, points).z, deg_to_rad(s.shared_min_fov), deg_to_rad(s.shared_max_fov))
	frame = _frame_from(cam, fwd, points, v)
	# The pitch puts the screen's bottom edge where the lowest point keeps its pad.
	var pitch := frame.y + v * 0.5
	var right := fwd.cross(Vector3.UP).normalized()
	var dir := (fwd.rotated(Vector3.UP, -frame.x)).rotated(right.rotated(Vector3.UP, -frame.x), pitch)
	return [cam, cam + dir * 10.0, rad_to_deg(v)]


## True while this flyer is off their spot chasing their kite.
func _away(f: Flyer) -> bool:
	var c := game.chase_of(f) if game else null
	return c != null and c.is_away()


## Where the shared camera frames a flyer's feet: their spot while they are off chasing.
func _framed_feet(f: Flyer) -> Vector3:
	return game.chase_of(f).home.origin if _away(f) else f.global_position


func _framed_hand(f: Flyer) -> Vector3:
	return game.chase_of(f).home * f.hand.position if _away(f) else f.hand_position()


## True when a wall stands within shared_clear_distance of `c` along either edge of a view
## looking along `look` (`edge`: the angle from the middle to the edge).
func _edge_blocked(space: PhysicsDirectSpaceState3D, c: Vector3, look: Vector3, edge: float) -> bool:
	for side: float in [-1.0, 1.0]:
		var to := c + look.rotated(Vector3.UP, side * edge) * settings.shared_clear_distance
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(c, to, 1)).is_empty():
			return true
	return false


## From camera position `c` looking roughly along `fwd`: Vector3(yaw to the middle of the
## points, elevation of the screen's bottom edge, vertical field of view that fits them all
## with the margins and pads), angles in radians. The first two points are the flyers' feet:
## over a line card (the outer columns) they keep shared_bottom_pad below them, elsewhere
## shared_low_pad; hands and kites keep shared_kite_pad. `fit` gives the field of view to
## place them with (0: find the one that fits).
func _frame_from(c: Vector3, fwd: Vector3, points: Array[Vector3], fit := 0.0) -> Vector3:
	var s := settings
	var right := fwd.cross(Vector3.UP).normalized()
	var az: Array[float] = []
	var el: Array[float] = []
	var az_min := INF
	var az_max := -INF
	var el_max := -INF
	for p in points:
		var d := p - c
		var along := maxf(d.dot(fwd), 0.5)
		az.append(atan2(d.dot(right), along))
		el.append(atan2(d.y, Vector2(along, d.dot(right)).length()))
		az_min = minf(az_min, az[-1])
		az_max = maxf(az_max, az[-1])
		el_max = maxf(el_max, el[-1])
	var aspect := maxf(get_viewport().get_visible_rect().size.aspect(), 1.0) if is_inside_tree() else 16.0 / 9.0
	var yaw := (az_min + az_max) * 0.5
	var half_h := (az_max - az_min) * 0.5 * s.shared_margin
	var wide := 2.0 * atan(tan(minf(half_h, 1.5)) / aspect)
	var v := wide
	if fit <= 0.0:
		# Which feet stand over a card depends on how wide the view is, and a wider view needs
		# less room (_need falls as v grows): find the narrowest view that fits itself.
		var lo := wide
		var hi := maxf(wide, _need(az, el, el_max, yaw, wide, aspect))
		for i in 10:
			var mid := (lo + hi) * 0.5
			if _need(az, el, el_max, yaw, mid, aspect) > mid:
				lo = mid
			else:
				hi = mid
		v = maxf(hi, wide)
	var used := fit if fit > 0.0 else v
	var half_used := atan(tan(used * 0.5) * aspect)
	# The bottom edge: low enough for every point's pad (and half the margin's slack).
	var slack := maxf(used - (el_max - minf(el.min(), el_max)), 0.0)
	var bottom := INF
	for i in points.size():
		bottom = minf(bottom, el[i] - _pad_for(i, az[i] - yaw, half_used) * used)
	# Centre whatever room is left over between the top pad and the lowest pad.
	var top_room := (bottom + used * (1.0 - s.shared_top_pad)) - el_max
	if top_room > 0.0:
		bottom -= top_room * 0.5 * clampf(slack / maxf(used, 0.001), 0.0, 1.0)
	return Vector3(yaw, bottom, v)


## The vertical field of view the points need when the view is `v` high (which sets how far
## out the line card columns reach).
func _need(az: Array[float], el: Array[float], el_max: float, yaw: float, v: float, aspect: float) -> float:
	var s := settings
	var half_wide := atan(tan(v * 0.5) * aspect)
	var need := 0.0
	for i in az.size():
		var pad := _pad_for(i, az[i] - yaw, half_wide)
		need = maxf(need, (el_max - el[i]) * s.shared_margin / maxf(1.0 - s.shared_top_pad - pad, 0.2))
	return need


## Room kept below point `i` (0 and 1 are the flyers' feet), as a part of the screen height:
## the most over the line cards in the outer columns, eased in across the card's inner edge so
## the view doesn't jump as a flyer crosses it.
func _pad_for(i: int, az_off: float, half_wide: float) -> float:
	var s := settings
	if i >= 2:
		return s.shared_kite_pad
	var x := absf(tan(az_off)) / maxf(tan(half_wide), 0.001)
	var edge := 1.0 - s.shared_card_columns
	var w := smoothstep(edge - s.shared_card_ease, edge + s.shared_card_ease, x)
	return lerpf(s.shared_low_pad, s.shared_bottom_pad, w)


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
	var chase := game.chase_of(player) if game else null
	if player.has_kite():
		base = player.kite_position()
	elif chase:
		base = chase.kite_point()  # watching the cut kite fall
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
