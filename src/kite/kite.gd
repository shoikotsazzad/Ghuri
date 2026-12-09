class_name Kite
extends RigidBody3D
## A fighter kite. Flat-plate aerodynamics give lift and drag from the apparent
## wind. The bridle holds the sail at a trim angle to the line, so line tension
## drives the kite toward its nose. A slack kite weathervanes, spins and drifts,
## which is how fighter kites are steered: slack to turn, pull to dash.
##
## Local axes: +Y = nose, +Z = front face (toward the flyer), +X = right wing.

signal crashed(kite: Kite)

const KiteMesh := preload("res://src/kite/kite_mesh.gd")

## Tests set this to make the random spin/flutter repeatable. -1 = random.
static var seed_base := -1
static var _spawned := 0

@export var settings: KiteSettings

## Colours, set by the flyer before the kite enters the tree.
var body_color := Color(0.80, 0.16, 0.14)
var top_color := Color(0.98, 0.80, 0.22)
var tail_color := Color(0.16, 0.20, 0.28)
var stick_color := Color(0.33, 0.22, 0.12)
var outline_color := Color("3b3036")

## Inputs from the flyer, written every physics frame.
var steer_input := 0.0
## True while the flyer holds pull. Pulling makes steering stiff; releasing lets the kite turn fast.
var pulling := false
var tether_dir := Vector3.ZERO
var tension := 0.0
var hand_position := Vector3.ZERO
## True once the line is cut: no tether, the kite drifts away.
var is_free := false

## Read-only telemetry for the HUD, AI and tests.
var apparent_wind := Vector3.ZERO
var angle_of_attack := 0.0
var bridle_control := 0.0
var aero_force := Vector3.ZERO
var free_time := 0.0

var _pull_blend := 0.0
var _contact_time := 0.0
var _crash_reported := false
var _spin_sign := 1.0
var _spin_timer := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if seed_base >= 0:
		_rng.seed = seed_base + _spawned
		_spawned += 1
	else:
		_rng.randomize()
	_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_spin_timer = settings.spin_flip_interval
	mass = settings.mass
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
	($Visual as MeshInstance3D).mesh = KiteMesh.build(settings.width, settings.height,
		body_color, top_color, tail_color, stick_color, outline_color, settings.outline_width)


func _process(_delta: float) -> void:
	_update_visual_scale()


## Draw the kite bigger than its physical size so it reads at a distance (physics unchanged).
func _update_visual_scale() -> void:
	var visual := $Visual as Node3D
	var s := settings.visual_scale
	var cam := get_viewport().get_camera_3d()
	if cam and settings.min_screen_height > 0.0:
		var dist := cam.global_position.distance_to(global_position)
		var view_height := 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5)
		s = maxf(s, settings.min_screen_height * view_height / settings.height)
	s = minf(s, settings.max_visual_scale)
	visual.scale = Vector3.ONE * s


## Called by the flyer each physics frame: direction toward the line (unit), tension (N)
## and where the flyer's hand is.
func set_tether(direction: Vector3, line_tension: float, hand: Vector3) -> void:
	tether_dir = direction
	tension = line_tension
	hand_position = hand


## The line was cut. The kite is on its own from now on.
func release_tether() -> void:
	is_free = true
	tether_dir = Vector3.ZERO
	tension = 0.0
	steer_input = 0.0
	_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0


## Where the line attaches: the bridle knot, slightly in front of the sail.
func bridle_position() -> Vector3:
	return global_transform * Vector3(0.0, -settings.height * 0.06, 0.12)


func nose_direction() -> Vector3:
	return global_basis.y.normalized()


func face_direction() -> Vector3:
	return global_basis.z.normalized()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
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
		force = -face * (q * cn) + air_dir * (q * cd)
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
	var face_target := -air_dir if speed > 0.5 else face
	if has_line:
		var nose_perp := nose - tether_dir * nose.dot(tether_dir)
		if nose_perp.length_squared() < 1e-4:
			nose_perp = Vector3.UP - tether_dir * tether_dir.y
		nose_perp = nose_perp.normalized()
		var trim := deg_to_rad(settings.trim_angle_deg)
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
		var steer_rate := deg_to_rad(lerpf(settings.steer_rate_slack_deg, settings.steer_rate_taut_deg, _pull_blend))
		# Positive roll is counter-clockwise seen from the flyer, so steering right is negative.
		roll_target = -steer_input * steer_rate + _spin_sign * deg_to_rad(settings.idle_spin_deg) * slack
		if settings.self_right > 0.0 and has_line:
			# The nose drifts toward the home spot: high in the window, straight downwind.
			var dist := state.transform.origin.distance_to(hand_position)
			var elev := deg_to_rad(settings.home_elevation_deg)
			var home := hand_position + (downwind * cos(elev) + Vector3.UP * sin(elev)) * dist
			var want := home - state.transform.origin
			want -= face * want.dot(face)
			if want.length_squared() > 1e-4:
				roll_target += nose.signed_angle_to(want.normalized(), face) * settings.self_right
		_spin_timer -= dt
		if _spin_timer <= 0.0:
			_spin_timer = settings.spin_flip_interval * _rng.randf_range(0.5, 1.5)
			_spin_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	alpha += face * (roll_target - w_roll) * settings.roll_response
	state.apply_torque(alpha * settings.inertia)

	if state.linear_velocity.length() > settings.max_speed:
		state.linear_velocity = state.linear_velocity.limit_length(settings.max_speed)

	# --- Crash detection: stuck against the world for too long ---
	if state.get_contact_count() > 0:
		_contact_time += dt
	else:
		_contact_time = maxf(_contact_time - dt * 2.0, 0.0)
	if not _crash_reported and not is_free and _contact_time > settings.crash_contact_seconds:
		_crash_reported = true
		crashed.emit.call_deferred(self)
