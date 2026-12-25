class_name Kite
extends RigidBody3D
## A fighter kite. Flat-plate aerodynamics give lift and drag from the apparent
## wind. The bridle holds the sail at a trim angle to the line, so line tension
## drives the kite toward its nose. A slack kite weathervanes, spins and drifts,
## which is how fighter kites are steered: slack to turn, pull to dash.
##
## Local axes: +Y = nose, +Z = front face (toward the flyer), +X = right wing.

signal crashed(kite: Kite)
## The kite touched something after flying free of it. `speed` is how fast it was
## going just before, `normal` the contact normal.
signal touched(kite: Kite, speed: float, normal: Vector3)

const TAILS: TailSettings = preload("res://tuning/tails.tres")

## Tests set this to make the random spin/flutter repeatable. -1 = random.
static var seed_base := -1
static var _spawned := 0

@export var settings: KiteSettings

## How it is drawn (KiteModel), set by the flyer before the kite enters the tree. Null: a
## Classic Fighter in the colours below.
var look: KiteModel.Look
var body_color := Color(0.80, 0.16, 0.14)
var top_color := Color(0.98, 0.80, 0.22)
var tail_color := Color(0.16, 0.20, 0.28)
var outline_color := Color("3b3036")
## The tail tied on (null: the paper flap alone), and what tails do (tuning/tails.tres).
var tail: KiteTail
var tail_settings: TailSettings = TAILS

## Inputs from the flyer, written every physics frame.
var steer_input := 0.0
## True while the flyer holds pull. Pulling makes steering stiff; releasing lets the kite turn fast.
var pulling := false
var tether_dir := Vector3.ZERO
var tension := 0.0
var hand_position := Vector3.ZERO
## True once the line is cut: no tether, the kite drifts away.
var is_free := false
## Lift multiplier from the flyer: launch limits, a slack line, landing. 1 = full lift.
var lift_scale := 1.0
## Bridle trim added by the flyer, degrees (negative takes trim away): a young kite is
## held low so it rises into the wind; a landing kite is eased down its glide path.
var trim_boost_deg := 0.0
## Reeled in too fast: the nose swings to the ground and the kite dives under full control.
var nosedive := false
## Steering-rate multiplier (a damaged kite turns slower). 1 = normal.
var handling := 1.0
## 0..1, the drawn size: 0 = near_visual_scale (on the ground, in the hands), 1 = flight size.
var visual_boost := 0.0
## True while the kite lies on the ground or is held up: it is moved, not simulated.
var held := false
## Drawn-size multiplier while the kite is packed away (1 = normal, 0 = gone).
var pack_shrink := 1.0
## Normal of the most floor-like contact this step (zero when touching nothing).
var contact_normal := Vector3.ZERO
## Seconds the kite has been resting on something floor-like (fades when it lifts off).
var floor_contact_time := 0.0

## Read-only telemetry for the HUD, AI and tests.
var apparent_wind := Vector3.ZERO
var angle_of_attack := 0.0
var bridle_control := 0.0
var aero_force := Vector3.ZERO
var free_time := 0.0

var _pull_blend := 0.0
var _contact_time := 0.0
var _touching := false
var _prev_speed := 0.0
var _crash_reported := false
var _spin_sign := 1.0
var _spin_timer := 0.0
var _rng := RandomNumberGenerator.new()
# The tail's effects, worked out when it is tied on (set_tail).
var _tail_strength := 0.0
var _tail_rel := 0.0
var _tail_drag := 0.0
var _wobble_phase := Vector2.ZERO
var _wobble_time := 0.0
var _lie_flat := 0.0


func _ready() -> void:
	if seed_base >= 0:
		_rng.seed = seed_base + _spawned
		_spawned += 1
	else:
		_rng.randomize()
	_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_spin_timer = settings.spin_flip_interval
	_wobble_phase = Vector2(_rng.randf() * TAU, _rng.randf() * TAU)
	gravity_scale = settings.gravity_scale
	inertia = Vector3.ONE * settings.inertia
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.0
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	collision_layer = 2
	collision_mask = 1
	var box := BoxShape3D.new()
	box.size = Vector3(settings.width * 0.85, settings.height * 0.85, 0.05)
	($Shape as CollisionShape3D).shape = box
	set_tail(tail)


## Ties a tail on (null: the paper flap alone): its weight goes on the kite, its drag and
## steadiness into the flight, and it is drawn.
func set_tail(t: KiteTail) -> void:
	tail = t if t else KiteTail.flap_only()
	var ts := tail_settings if tail_settings else TAILS
	mass = settings.mass + tail.mass(ts)
	_tail_strength = tail.strength(ts)
	_tail_rel = maxf(_tail_strength - ts.flap_strength(), 0.0)
	_tail_drag = maxf(tail.drag_area(ts) - ts.flap_drag, 0.0)
	if look == null:
		look = KiteModel.Look.new()
		look.body = body_color
		look.top = top_color
		look.tail = tail_color
		look.outline = outline_color
	look.width = settings.width
	look.height = settings.height
	look.outline_width = settings.outline_width
	look.bridle_height = settings.bridle_height
	look.billow = settings.billow_depth
	look.bend = settings.bow_bend
	look.tail_shape = tail
	_rebuild_mesh()


## Draw only these parts (KiteModel.Part bits): the kite being put together at the gear
## check. Drawing only: the physics is the whole kite's.
func show_parts(bits: int) -> void:
	if look == null or look.parts == bits:
		return
	look.parts = bits
	_rebuild_mesh()


## Lying on the ground (1) the tail lies along the floor instead of trailing behind the
## sail, which would put it under the floor; held up (0) it hangs. Drawing only.
func lie_flat(amount: float) -> void:
	if absf(amount - _lie_flat) < 0.01:
		return
	_lie_flat = amount
	_apply_lie()


func _rebuild_mesh() -> void:
	var visual := get_node_or_null("Visual") as MeshInstance3D
	if visual:
		visual.mesh = KiteModel.build(look, _rng.randf() * TAU)
		_apply_lie()


func _apply_lie() -> void:
	var visual := get_node_or_null("Visual") as MeshInstance3D
	if visual and visual.mesh:
		var m := visual.mesh.surface_get_material(0) as ShaderMaterial
		if m:
			m.set_shader_parameter(&"lie_flat", _lie_flat)


## The tail's strength (0-1, TailSettings).
func tail_strength() -> float:
	return _tail_strength


## What today's wind asks of the tail (0-1).
func tail_need() -> float:
	var ts := tail_settings if tail_settings else TAILS
	return ts.need_for(Wind.current.base_speed() if Wind.current and Wind.current.settings else 6.5)


## How short of the wind's need the tail is, 0-1: the kite wobbles, more in gusts.
func tail_shortfall() -> float:
	return (tail_settings if tail_settings else TAILS).shortfall(_tail_strength, tail_need())


## How much too much tail it is for light air, 0-1: it holds the kite down.
func tail_overload() -> float:
	return (tail_settings if tail_settings else TAILS).overload(_tail_strength, tail_need())


func _process(_delta: float) -> void:
	_update_visual_scale()


## Draw the kite bigger than its physical size so it reads at a distance (physics unchanged).
func _update_visual_scale() -> void:
	var visual := $Visual as Node3D
	var s := lerpf(settings.near_visual_scale, settings.visual_scale, smoothstep(0.0, 1.0, visual_boost))
	var cam := get_viewport().get_camera_3d()
	if cam and settings.min_screen_height > 0.0:
		var dist := cam.global_position.distance_to(global_position)
		var view_height := 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5)
		s = maxf(s, settings.min_screen_height * view_height / settings.height)
	s = minf(s, settings.max_visual_scale) * pack_shrink
	visual.scale = Vector3.ONE * maxf(s, 0.001)


## Called by the flyer each physics frame: direction toward the line (unit), tension (N)
## and where the flyer's hand is.
func set_tether(direction: Vector3, line_tension: float, hand: Vector3) -> void:
	tether_dir = direction
	tension = line_tension
	hand_position = hand


## Hold the kite (on the ground or up in someone's hands): it stops simulating and
## is placed with move_to(). Letting go hands it `velocity` so it doesn't jump.
func set_held(on: bool, velocity := Vector3.ZERO) -> void:
	if on == held:
		return
	held = on
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = on
	_contact_time = 0.0
	floor_contact_time = 0.0
	_touching = false
	_crash_reported = false
	if not on:
		linear_velocity = velocity
		angular_velocity = Vector3.ZERO
		_prev_speed = velocity.length()


## Place a held kite.
func move_to(xform: Transform3D) -> void:
	global_transform = xform


## Crash now (a nosedive or a hard hit), instead of waiting for crash_contact_seconds.
func report_crash() -> void:
	if not _crash_reported and not is_free:
		_crash_reported = true
		crashed.emit.call_deferred(self)


## The line was cut. The kite is on its own from now on.
func release_tether() -> void:
	is_free = true
	tether_dir = Vector3.ZERO
	tension = 0.0
	steer_input = 0.0
	_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0


## A cut kite picked up again (a chase): it can be tied on and flown once more.
func recover() -> void:
	is_free = false
	free_time = 0.0
	nosedive = false
	lift_scale = 1.0
	trim_boost_deg = 0.0
	visual_boost = 0.0
	_crash_reported = false


## Where the line attaches: the bridle knot, slightly in front of the sail. It
## slides along the spine with bridle_height.
func bridle_position() -> Vector3:
	var along := -0.06 + (settings.bridle_height - 0.5) * 0.3
	return global_transform * Vector3(0.0, settings.height * along, 0.12)


## How far the bridle is set below and above balanced, past the tolerance (each >= 0).
func bridle_offsets() -> Vector2:
	var b := settings.bridle_height - 0.5
	return Vector2(maxf(-b - settings.bridle_tolerance, 0.0), maxf(b - settings.bridle_tolerance, 0.0))


func nose_direction() -> Vector3:
	return global_basis.y.normalized()


func face_direction() -> Vector3:
	return global_basis.z.normalized()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if held:
		return
	var dt := state.step
	var ts := tail_settings if tail_settings else TAILS
	var bridle := bridle_offsets()  # x = below balanced, y = above
	var b := state.transform.basis.orthonormalized()
	var nose := b.y
	var face := b.z
	var w := state.angular_velocity

	# --- Aerodynamic force (flat plate) ---
	var air := Wind.sample_at(state.transform.origin) - state.linear_velocity
	apparent_wind = air
	var speed := air.length()
	var air_dir := -face
	var force := Vector3.ZERO
	if speed > 0.05:
		air_dir = air / speed
		var sin_aoa := clampf(-air_dir.dot(face), -1.0, 1.0)
		angle_of_attack = asin(sin_aoa)
		var q := 0.5 * settings.air_density * speed * speed * settings.sail_area
		var cn := clampf(settings.lift_slope * sin_aoa, -settings.max_normal_coefficient, settings.max_normal_coefficient)
		var cd := settings.parasitic_drag
		if speed > settings.overspeed_start:
			cd += settings.overspeed_drag * (speed - settings.overspeed_start) / settings.overspeed_start
		# A low bridle holds the sail flat to the wind: less lift. The flyer's
		# lift_scale covers launch limits, a slack line and landing.
		var lift := lift_scale * maxf(1.0 - bridle.x * settings.low_bridle_lift_loss, 0.05)
		# Too much tail for light air: its weight and drag hold the kite down.
		var overload := tail_overload() if _tail_rel > 0.0 else 0.0
		if overload > 0.0:
			lift *= 1.0 - ts.heavy_lift_loss * overload
		force = -face * (q * cn * lift) + air_dir * (q * cd)
		# The tail's drag past the flap's (a long tail flies a little lower in the window).
		force += air_dir * (0.5 * settings.air_density * speed * speed * _tail_drag)
	aero_force = force
	var has_line := not is_free and tether_dir != Vector3.ZERO
	var downwind := Wind.current.mean_direction() if Wind.current else Vector3.FORWARD
	var rel := (state.transform.origin - hand_position).normalized()
	if has_line:
		force += tether_dir * tension
		# Past the window edge (overhead or behind the flyer) a kite stalls and luffs
		# back toward the front of the window instead of flying over the top.
		var window_angle := rad_to_deg(atan2(rel.y, rel.dot(downwind)))
		if window_angle > settings.window_edge_deg:
			var front := downwind - rel * rel.dot(downwind)
			if front.length_squared() > 1e-4:
				var over := clampf((window_angle - settings.window_edge_deg) / 10.0, 0.0, 1.5)
				var q_area := 0.5 * settings.air_density * maxf(speed * speed, 4.0) * settings.sail_area
				force += front.normalized() * q_area * settings.window_edge_push * over
	state.apply_central_force(force)

	# --- Orientation: the bridle aims the sail at the line (trimmed toward the nose).
	# Tension sets how stiffly it holds: a slack kite wobbles, spins and turns easily.
	# A cut kite has no bridle and weathervanes into the airflow, tumbling.
	bridle_control = smoothstep(0.0, settings.bridle_full_tension, tension) if has_line else 0.0
	if nosedive and has_line:
		bridle_control = 1.0
	var face_target := -air_dir if speed > 0.5 else face
	if has_line:
		var nose_perp := nose - tether_dir * nose.dot(tether_dir)
		if nose_perp.length_squared() < 1e-4:
			nose_perp = Vector3.UP - tether_dir * tether_dir.y
		nose_perp = nose_perp.normalized()
		var trim_deg := (settings.trim_angle_deg - bridle.x * settings.low_bridle_trim_loss_deg
			+ bridle.y * settings.high_bridle_trim_gain_deg + trim_boost_deg)
		var trim := deg_to_rad(clampf(trim_deg, 0.0, 80.0))
		face_target = (tether_dir * cos(trim) - nose_perp * sin(trim)).normalized()
	var freq := lerpf(settings.free_align_frequency, settings.align_frequency, bridle_control)
	var axis := face.cross(face_target)
	var sin_err := axis.length()
	var err := Vector3.ZERO
	if sin_err > 1e-6:
		err = axis / sin_err * atan2(sin_err, face.dot(face_target))
	var w_roll := w.dot(face)
	var w_tilt := w - face * w_roll
	var alpha := err * (freq * freq) - w_tilt * (2.0 * settings.align_damping * freq)

	# --- Roll about the face normal: steering, slack spin, self-righting ---
	var roll_target := 0.0
	if is_free:
		free_time += dt
		roll_target = _spin_sign * deg_to_rad(settings.free_spin_deg)
		alpha += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * settings.free_flutter
	else:
		var slack := 1.0 - bridle_control
		_pull_blend = move_toward(_pull_blend, 1.0 if pulling else 0.0, dt / settings.steer_blend_time)
		# A tail past the flap's strength turns the kite slower, spins it less and rights it harder.
		var tenths := _tail_rel * 10.0
		var steer_rate := deg_to_rad(lerpf(settings.steer_rate_slack_deg, settings.steer_rate_taut_deg, _pull_blend)) \
			* handling * maxf(1.0 - ts.steer_loss_per_tenth * tenths, 0.2)
		# A high bridle makes a slack kite spin and stops it righting itself.
		var spin := settings.idle_spin_deg * (1.0 + bridle.y * settings.high_bridle_spin_gain) \
			* maxf(1.0 - ts.spin_loss_per_tenth * tenths, 0.0)
		var self_right := settings.self_right * maxf(1.0 - bridle.y * settings.high_bridle_self_right_loss, 0.0) \
			* (1.0 + ts.self_right_gain_per_tenth * tenths)
		# Positive roll is counter-clockwise seen from the flyer, so steering right is negative.
		roll_target = -steer_input * steer_rate + _spin_sign * deg_to_rad(spin) * slack
		# Too little tail for the wind: the kite wobbles, a little between gusts, hard in one.
		var short := tail_shortfall()
		if short > 0.0:
			_wobble_time += dt
			var gust := Wind.current.gust_level() if Wind.current and Wind.current.settings else 0.0
			var f := TAU * ts.wobble_frequency * _wobble_time
			var noise := 0.6 * sin(f + _wobble_phase.x) + 0.4 * sin(f * 2.37 + _wobble_phase.y)
			roll_target += deg_to_rad(ts.wobble_deg) * short * lerpf(ts.wobble_calm_share, 1.0, gust) * noise
		if nosedive and has_line:
			# Nose to the ground, fast.
			var down := Vector3.DOWN - face * face.dot(Vector3.DOWN)
			roll_target = 0.0
			if down.length_squared() > 1e-4:
				var to_down := nose.signed_angle_to(down.normalized(), face)
				roll_target = clampf(to_down * 4.0, -1.0, 1.0) * deg_to_rad(settings.nosedive_turn_deg)
		elif self_right > 0.0 and has_line:
			# The nose drifts toward the home spot: high in the window, straight downwind.
			var dist := state.transform.origin.distance_to(hand_position)
			var elev := deg_to_rad(settings.home_elevation_deg)
			var home := hand_position + (downwind * cos(elev) + Vector3.UP * sin(elev)) * dist
			var want := home - state.transform.origin
			want -= face * want.dot(face)
			if want.length_squared() > 1e-4:
				roll_target += nose.signed_angle_to(want.normalized(), face) * self_right
		_spin_timer -= dt
		if _spin_timer <= 0.0:
			_spin_timer = settings.spin_flip_interval * _rng.randf_range(0.5, 1.5)
			_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	alpha += face * (roll_target - w_roll) * settings.roll_response
	state.apply_torque(alpha * settings.inertia)

	if state.linear_velocity.length() > settings.max_speed:
		state.linear_velocity = state.linear_velocity.limit_length(settings.max_speed)

	# --- Touchdown and crash detection ---
	var contacts := state.get_contact_count()
	contact_normal = Vector3.ZERO
	for i in contacts:
		var n := state.get_contact_local_normal(i)
		if absf(n.y) > absf(contact_normal.y) or contact_normal == Vector3.ZERO:
			contact_normal = n
	if contacts > 0 and not _touching and not is_free:
		touched.emit.call_deferred(self, _prev_speed, contact_normal)
	_touching = contacts > 0
	_prev_speed = state.linear_velocity.length()
	if contacts > 0 and absf(contact_normal.y) > 0.6:
		floor_contact_time += dt
	else:
		floor_contact_time = maxf(floor_contact_time - dt, 0.0)
	# Stuck against the world for too long.
	if contacts > 0:
		_contact_time += dt
	else:
		_contact_time = maxf(_contact_time - dt * 2.0, 0.0)
	if not _crash_reported and not is_free and _contact_time > settings.crash_contact_seconds:
		_crash_reported = true
		crashed.emit.call_deferred(self)
