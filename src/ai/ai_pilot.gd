class_name AIPilot
extends Node
## Flies the parent Flyer like a player would: it only sets `pull`, `steer` and `reel`.
##
## The "hands" steer every frame toward the current aim; the "brain" re-decides
## (state, target, aim error) once per reaction time, from what it can see.
##
## Launching: picks a kite up and lets it go at chest height, taps pull to tug a
## kite that lies far out (or reels it in when the line is too short), and taps
## pull for a helper. While the young kite is low it lets line out, tugging when
## it sinks. After a couple of hand launches that fall back down it calls the helper.
##
## States: WAIT (no kite in the air), CLIMB (gain height and line), HOLD (pause), APPROACH
## (fly its kite across the other line so its own line hooks over), ENGAGED
## (press into the other line and pull to saw), RECOVER (kite too low: climb).

enum State { WAIT, CLIMB, HOLD, APPROACH, ENGAGED, RECOVER }

@export var settings: AISettings
## The flyer whose line it attacks.
var opponent: Flyer
## Read for contact state (is_engaged, press_direction). Optional.
var cuts: CutManager

## Print each decision (for tuning).
var debug := false

var flyer: Flyer
var state := State.WAIT
var state_time := 0.0

static var _spawned := 0
var _rng := RandomNumberGenerator.new()
var _think_timer := 0.0
var _aim := Vector3.UP
var _aim_error := Basis.IDENTITY
var _wants_pull := false
var _hold_duration := 2.0
var _target_fraction := 0.7
## Letting line out: swinging down through the power zone (true) or rising (false).
var _swing_down := true
var _swing_side := 1.0
## Which way the current sweep crosses the other line (+1 / -1, 0 = not chosen).
var _cross_sign := 0.0
## Launch: a human pause before acting on a kite that has just come down.
var _launch_wait := 0.0
var _last_kite_state := -1
## Hand launches in a row that came back down before the kite had its climbing line.
var failed_launches := 0
var _attempt_climbed := false
var _attempt_life := -1


func _ready() -> void:
	flyer = get_parent() as Flyer
	# Decide before the flyer runs its reel this frame, like PlayerInput.
	process_physics_priority = -10
	if Kite.seed_base >= 0:
		_rng.seed = Kite.seed_base * 7919 + 101 + _spawned
		_spawned += 1
	else:
		_rng.randomize()


func _physics_process(delta: float) -> void:
	flyer.reel = false
	if flyer.kite_state != _last_kite_state:
		_count_launch(_last_kite_state, flyer.kite_state)
		_last_kite_state = flyer.kite_state
		_launch_wait = settings.reaction_time * _rng.randf_range(1.0, 2.0)
	if flyer.kite_state == Flyer.KiteState.FLYING and flyer.line_length >= flyer.launch_settings.min_climb_line:
		_attempt_climbed = true
	if not flyer.has_kite_in_air():
		flyer.steer = 0.0
		_set_state(State.WAIT)
		_launch(delta)
		return
	state_time += delta
	if flyer.is_launching() and flyer.line_length < flyer.launch_settings.min_climb_line:
		_young_kite()
		return
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = settings.reaction_time * _rng.randf_range(0.7, 1.3)
		_think()
	var err := _steer_toward(_aim_error * _aim)
	# Pull to dash only when roughly pointed the right way (pressing always pulls).
	flyer.pull = _wants_pull and (state == State.ENGAGED or err < deg_to_rad(settings.dash_aim_deg))


## A hand launch that falls back to the ground before the kite has taken its climbing line
## counts as failed; a new kite, or one that climbed, starts the count again. After
## helper_after_failed_launches the next launch is a helper launch.
func _count_launch(from: int, to: int) -> void:
	if flyer.kite_life != _attempt_life:
		_attempt_life = flyer.kite_life
		failed_launches = 0
		_attempt_climbed = false
	if to != Flyer.KiteState.GROUNDED or from != Flyer.KiteState.FLYING or not flyer.has_line():
		return
	if _attempt_climbed:
		failed_launches = 0
	elif not flyer.use_helper:
		failed_launches += 1
	_attempt_climbed = false


## Get a kite off the ground (it is not flying yet).
func _launch(delta: float) -> void:
	_launch_wait -= delta
	var ready := _launch_wait <= 0.0
	match flyer.kite_state:
		Flyer.KiteState.GROUNDED:
			var n := settings.helper_after_failed_launches
			if not ready:
				flyer.pull = false
			elif n > 0 and failed_launches >= n and not flyer.use_helper:
				# Too heavy for a hand launch in this ground wind: the helper takes it out.
				flyer.pull = false
				flyer.toggle_helper()
			elif flyer.kite_in_reach():
				flyer.pull = true  # pick it up
			elif flyer.line_length >= flyer.launch_settings.min_climb_line:
				flyer.pull = not flyer.pull  # tap: stand it up and tug
			else:
				flyer.pull = false
				flyer.reel = true  # too little line to tug it up: haul it in
		Flyer.KiteState.HELD:
			# Lift to chest height, then let go.
			flyer.pull = flyer.lift_amount() < 1.0
		Flyer.KiteState.HELPER:
			flyer.pull = ready and flyer.helper_ready() and not flyer.pull
		_:
			flyer.pull = false


## Just launched, on a short line: nose up and let line out (the normal climb
## takes over once enough line is out).
func _young_kite() -> void:
	_set_state(State.CLIMB)
	_steer_toward(Vector3.UP)
	flyer.pull = false


## One decision: pick the state and where to aim, from the current picture.
func _think() -> void:
	var s := settings
	var height := flyer.kite_position().y - flyer.hand_position().y
	var engaged := cuts != null and cuts.is_engaged(flyer)
	# Re-roll aim error: a random tilt of up to aim_error_deg.
	var axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
	_aim_error = Basis(axis.normalized(), deg_to_rad(_rng.randf_range(0.0, s.aim_error_deg))) if axis.length() > 0.01 else Basis.IDENTITY

	# --- transitions ---
	if engaged:
		_set_state(State.ENGAGED)
	elif state == State.ENGAGED:
		_hold_for(s.disengage_cooldown)
	elif height < _low_height() and state != State.RECOVER:
		_set_state(State.RECOVER)
	match state:
		State.WAIT:
			_set_state(State.CLIMB)
		State.CLIMB:
			if flyer.line_length >= s.attack_min_line and height >= _safe_height():
				_hold_for(_rng.randf_range(s.hold_time_min, s.hold_time_max))
		State.RECOVER:
			# Safe again: go back to climbing, which lets line out if it got short.
			if height >= _safe_height():
				_set_state(State.CLIMB)
		State.HOLD:
			if state_time >= _hold_duration and _opponent_line_ok():
				if flyer.line_length < s.attack_min_line:
					_set_state(State.CLIMB)
				else:
					_target_fraction = _rng.randf_range(s.target_fraction_min, s.target_fraction_max)
					_set_state(State.APPROACH)
		State.APPROACH:
			if not _opponent_line_ok() or state_time > s.approach_timeout:
				_hold_for(_rng.randf_range(s.hold_time_min, s.hold_time_max))

	# --- behaviour ---
	match state:
		State.CLIMB:
			if flyer.line_length < s.attack_min_line:
				_let_out(height)
			else:
				_climb()
		State.RECOVER:
			_climb()
		State.HOLD, State.WAIT:
			_hover()
		State.APPROACH:
			_approach()
		State.ENGAGED:
			_engage(height)


## Nose up, pulsing pull: the quickest way up (but it reels line in).
func _climb() -> void:
	_aim = Vector3.UP
	_wants_pull = fmod(state_time, settings.climb_period) < settings.climb_pull_time


## Nose up, line released: the kite floats at its natural height.
func _hover() -> void:
	_aim = Vector3.UP
	_wants_pull = false


## Let line out the way flyers do: with the reel released, swing the kite down
## through the power zone (it pulls hard, line runs out), then let it rise again.
func _let_out(height: float) -> void:
	var line := flyer.line_length
	var bottom := maxf(minf(settings.recover_exit + 2.0, line * 0.55), settings.swing_floor)
	if _swing_down and height < bottom:
		_swing_down = false
	elif not _swing_down and height > maxf(minf(settings.recover_exit + 12.0, line * 0.8), bottom + 2.0):
		_swing_down = true
		_swing_side = -_swing_side
	if _swing_down:
		var down := Wind.current.mean_direction() if Wind.current else Vector3.FORWARD
		var side := down.cross(Vector3.UP).normalized() * _swing_side
		_aim = (down * 0.6 + side * 0.6 + Vector3.DOWN * 0.5).normalized()
	else:
		_aim = Vector3.UP
	_wants_pull = false


## Sweep the kite across the other line. Its own line passes through a target
## point on the other line when the kite sits on the ray from its hand through
## that point; the kite flies through that spot along a fixed crossing direction
## (across the other line), and if it misses, sweeps back the other way.
func _approach() -> void:
	var s := settings
	var hand := flyer.hand_position()
	var kite := flyer.kite_position()
	var target := _reachable_target()
	var ray := (target - hand).normalized()
	var on_ray := hand + ray * flyer.line_length
	# Crossing direction: perpendicular to the ray and to the other line there.
	var across := ray.cross(_line_tangent(opponent, _target_fraction))
	if across.length_squared() < 0.01:
		across = ray.cross(Vector3.UP)
	across = across.normalized()
	var side := (kite - on_ray).dot(across)
	if _cross_sign == 0.0:
		_cross_sign = -signf(side) if side != 0.0 else 1.0
	elif side * _cross_sign > s.overshoot * 0.8:
		_cross_sign = -_cross_sign  # swept past without hooking: come back
	var beyond := on_ray + across * _cross_sign * s.overshoot
	_aim = (beyond - kite).normalized()
	# Dash only with enough line to reach across; otherwise let the kite take line out.
	_wants_pull = flyer.line_length > hand.distance_to(target) + s.reach_margin
	if debug:
		var gap := 1e9
		if cuts:
			var cl := cuts._closest(flyer.line, opponent.line, hand, opponent.hand_position(), 50.0)
			gap = cl.dist
		var rel := kite - hand
		var trel := target - hand
		print("[ai %s] t=%.1f f=%.2f target(%5.1f %5.1f %5.1f) onray(%5.1f %5.1f %5.1f) kite(%5.1f %5.1f %5.1f) line=%.1f need=%.1f pull=%s gap=%.1f" % [
			flyer.name, state_time, _target_fraction, trel.x, trel.y, trel.z, (on_ray - hand).x, (on_ray - hand).y, (on_ray - hand).z,
			rel.x, rel.y, rel.z, flyer.line_length, hand.distance_to(target) + s.reach_margin, _wants_pull, gap])


## Hooked: keep pressing into the other line and pull to saw. When losing badly,
## let line out instead (fresh line through the contact, slack is harder to cut).
## Too low to press safely: climb, still pulling.
func _engage(height: float) -> void:
	var press := cuts.press_direction(flyer)
	_aim = press if press != Vector3.ZERO else _aim
	if height < _low_height():
		_aim = Vector3.UP
	var mine := CutManager.line_health(flyer)
	var theirs := CutManager.line_health(opponent) if opponent else 1.0
	var losing := mine < settings.dheel_health and mine < theirs
	var room := flyer.line_length > flyer.line_settings.min_length + 2.0
	_wants_pull = room and not losing


## A point on the opponent's line inside this flyer's reachable wind window,
## as close as possible to the chosen target fraction.
func _reachable_target() -> Vector3:
	var hand := flyer.hand_position()
	var down := Wind.current.mean_direction() if Wind.current else Vector3.FORWARD
	var max_az := deg_to_rad(settings.reach_azimuth_deg)
	var f := _target_fraction
	var p := _line_point(opponent, f)
	# Slide toward their kite end until it's inside our window.
	while f < 0.97 and _azimuth(p - hand, down) > max_az:
		f += 0.05
		p = _line_point(opponent, f)
	return p


static func _line_tangent(f: Flyer, fraction: float) -> Vector3:
	var pts := f.line.points
	var i := clampi(int(fraction * (pts.size() - 1)), 0, pts.size() - 2)
	return (pts[i + 1] - pts[i]).normalized()


func _opponent_line_ok() -> bool:
	return (opponent != null and opponent.has_kite_in_air() and is_instance_valid(opponent.line)
		and opponent.line.is_fighting())


static func _line_point(f: Flyer, fraction: float) -> Vector3:
	var pts := f.line.points
	var x := clampf(fraction, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(x), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], x - i)


static func _azimuth(v: Vector3, down: Vector3) -> float:
	var flat := Vector3(v.x, 0.0, v.z)
	if flat.length_squared() < 1e-6:
		return 0.0
	return flat.normalized().angle_to(Vector3(down.x, 0.0, down.z).normalized())


## Steer the kite's nose toward a world direction. Returns the remaining angle (rad).
func _steer_toward(desired: Vector3) -> float:
	var k := flyer.kite
	var face := k.face_direction()
	var d := desired - face * desired.dot(face)
	if d.length_squared() < 1e-6:
		flyer.steer = 0.0
		return 0.0
	var ang := k.nose_direction().signed_angle_to(d.normalized(), face)
	flyer.steer = clampf(-ang * settings.steer_gain, -1.0, 1.0)
	return absf(ang)


## Below this the kite is in danger: climb. Scales down on a short line.
func _low_height() -> float:
	return minf(settings.recover_height, flyer.line_length * 0.4)


## Height at which a climb or recovery is done. Scales down on a short line.
func _safe_height() -> float:
	return minf(settings.recover_exit, flyer.line_length * 0.6)


func _hold_for(seconds: float) -> void:
	_hold_duration = seconds
	_set_state(State.HOLD)


func _set_state(s: State) -> void:
	if s != state:
		state = s
		state_time = 0.0
		_cross_sign = 0.0


## Short state name for debugging and the HUD.
func state_name() -> String:
	return State.keys()[state]
