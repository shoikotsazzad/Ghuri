class_name CutManager
extends Node3D
## Finds where fighting lines touch, keeps touching lines resting on each other
## (they cannot pass through), saws them and cuts the loser.
##
## Sawing: each line loses health from the sliding speed at the contact times the
## other line's manja sharpness. A line whose material moves along its own
## length (being reeled in or let out) spreads the wear over fresh line and loses
## less, so pulling while crossed wins. Slack lines are harder to cut.
##
## Online, the friend's flyer is a puppet: its line is held off and hooked here like any
## other, but it is sawed and cut only on the friend's own PC (their cut arrives through
## apply_remote_cut). This PC saws and cuts only its own line.

signal line_cut(victim: Flyer, attacker: Flyer, point: Vector3)
signal contact_started(a: Flyer, b: Flyer)
signal contact_ended(a: Flyer, b: Flyer)

@export var settings: CutSettings
## When false no contact is checked (countdowns, after the match).
var enabled := true
## Visual and audio effects (sparks, sound, slow motion). Tests turn these off.
var effects_enabled := true
## Sounds play only with a real audio device. Headless runs (tests) skip them: the
## dummy driver never releases stopped playbacks, which shows up as leaks at exit.
var sound_enabled := DisplayServer.get_name() != "headless"
## Print contact start/end events (for tuning).
var log_events := false
## Slow motion on a cut (cut_slowmo_*). Off online: it would slow this PC's kite alone.
var slowmo_enabled := true

## Read-only state for the HUD and AI.
var contact_active := false
var contact_point := Vector3.ZERO
## 0..1 sawing intensity at the contact.
var contact_intensity := 0.0
## Sliding speed of the lines over each other at the contact, m/s.
var contact_slide_speed := 0.0

var flyers: Array[Flyer] = []
var _pairs: Dictionary = {}
## Flyer -> direction its line must move to press into the line it touches.
var _press: Dictionary = {}
## Flyer -> where the contact sits along its line (0 = hand, 1 = kite).
var _fraction: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _sparks: CPUParticles3D
var _burst: CPUParticles3D
var _saw_player: AudioStreamPlayer3D
var _snap_player: AudioStreamPlayer3D


class Contact:
	var active := false
	var have_prev := false
	var prev_sign := 0.0
	var prev_seg_a := -1
	var prev_seg_b := -1
	var prev_interior := false
	var prev_normal := Vector3.ZERO
	## Which side of line A that line B stays on while touching (+1 / -1).
	var side := 1.0
	var time := 0.0


class Closest:
	var found := false
	var dist := INF
	var seg_a := 0
	var seg_b := 0
	var t_a := 0.0
	var t_b := 0.0
	var point_a := Vector3.ZERO
	var point_b := Vector3.ZERO


func _ready() -> void:
	# Run after both flyers have simulated their strings this frame.
	process_physics_priority = 50
	_rng.randomize()
	_sparks = _make_particles(false)
	_burst = _make_particles(true)
	_saw_player = AudioStreamPlayer3D.new()
	_saw_player.stream = Sfx.saw_loop()
	_saw_player.unit_size = 25.0
	_saw_player.bus = &"Effects"
	add_child(_saw_player)
	_snap_player = AudioStreamPlayer3D.new()
	_snap_player.stream = Sfx.snap()
	_snap_player.unit_size = 40.0
	_snap_player.bus = &"Effects"
	add_child(_snap_player)


func _exit_tree() -> void:
	# Stop sounds before the tree goes away, so no playback outlives its player.
	if _saw_player:
		_saw_player.stop()
	if _snap_player:
		_snap_player.stop()


func register(flyer: Flyer) -> void:
	flyers.append(flyer)


## Direction (unit) this flyer's line has to move to keep pressing into the line
## it touches, or zero when it touches nothing. Moving the other way lifts off.
func press_direction(flyer: Flyer) -> Vector3:
	return _press.get(flyer, Vector3.ZERO)


## Where the contact sits along this flyer's line: 0 at the hand, 1 at the kite.
## Near 1 the hook is shallow and can slide off the kite end.
func contact_fraction(flyer: Flyer) -> float:
	return _fraction.get(flyer, -1.0)


## True while this flyer's line is touching another line.
func is_engaged(flyer: Flyer) -> bool:
	return _press.has(flyer)


## Remaining health (0..1) of a flyer's fighting line, or 0 when it has none.
static func line_health(flyer: Flyer) -> float:
	return flyer.line.health if flyer.has_line() else 0.0


func _physics_process(delta: float) -> void:
	var any_contact := false
	var intensity := 0.0
	for i in flyers.size():
		for j in range(i + 1, flyers.size()):
			var key := "%d_%d" % [i, j]
			if not _pairs.has(key):
				_pairs[key] = Contact.new()
			var result := _process_pair(flyers[i], flyers[j], _pairs[key], delta)
			if result >= 0.0:
				any_contact = true
				intensity = maxf(intensity, result)
	contact_active = any_contact
	contact_intensity = lerpf(contact_intensity, intensity if any_contact else 0.0, 1.0 - exp(-10.0 * delta))
	_update_effects()


## Returns the sawing intensity (0..1) when the pair is touching, otherwise -1.
func _process_pair(a: Flyer, b: Flyer, c: Contact, dt: float) -> float:
	if not enabled or not _can_fight(a) or not _can_fight(b):
		_end_contact(a, b, c)
		c.have_prev = false
		return -1.0
	var la := a.line
	var lb := b.line
	var search := maxf(settings.crossing_detect_distance, settings.hook_break_distance)
	var best := _closest(la, lb, a.hand_position(), b.hand_position(), search)
	if not best.found:
		_end_contact(a, b, c)
		c.have_prev = false
		return -1.0

	# Signed gap along the common normal: flips sign when the lines pass through each other.
	var normal := _common_normal(la, lb, best)
	# Keep the normal pointing the same way as last frame: when nearly parallel
	# lines rotate through parallel, the cross product flips without any crossing.
	if c.have_prev and normal.dot(c.prev_normal) < 0.0:
		normal = -normal
	var gap_vec := best.point_b - best.point_a
	var sign := signf(gap_vec.dot(normal))
	# The side flips whenever the infinite lines pass each other. It is a real crossing
	# only if the closest points are inside both strings now or a frame ago: a kite
	# passing through a string leaves its last segment straddling it (inside), a kite
	# passing beside one keeps the kite end as the closest point (outside).
	var interior := not _at_line_end(la, best.seg_a, best.t_a) and not _at_line_end(lb, best.seg_b, best.t_b)
	var crossed := (c.have_prev and (interior or c.prev_interior) and sign != 0.0 and c.prev_sign != 0.0 and sign != c.prev_sign
		and absi(best.seg_a - c.prev_seg_a) <= 3 and absi(best.seg_b - c.prev_seg_b) <= 3
		and best.dist < settings.crossing_detect_distance)

	var just_started := false
	if not c.active and (best.dist < settings.contact_radius or crossed):
		just_started = true
		c.active = true
		c.time = 0.0
		# B stays on the side it came from: before a crossing that is the old side.
		c.side = c.prev_sign if crossed else (sign if sign != 0.0 else 1.0)
		if log_events:
			print("[cut] contact start (%s) dist=%.2f seg %d/%d t=%.2f/%.2f" % [
				"crossing" if crossed else "near", best.dist, best.seg_a, best.seg_b, best.t_a, best.t_b])
		contact_started.emit(a, b)

	var result := -1.0
	if c.active:
		var sep := gap_vec.dot(normal) * c.side
		# Hooked lines come apart only when one lifts back off to its own side, the
		# hook slides off the end of a line, or the hold failed badly. (Never on the
		# first frame: a caught crossing starts apart and is pushed back below.)
		var lifted := sep > settings.release_distance
		var slid_off := not interior and best.dist > settings.release_distance
		var broken := best.dist > settings.hook_break_distance
		if (lifted or slid_off or broken) and not just_started:
			if log_events:
				print("[cut] contact end (%s): dist=%.2f sep=%.2f seg %d/%d t=%.2f/%.2f after %.2f s" % [
					"lifted" if lifted else ("slid off" if slid_off else "broken"),
					best.dist, sep, best.seg_a, best.seg_b, best.t_a, best.t_b, c.time])
			_end_contact(a, b, c)
		else:
			c.time += dt
			# Lines rest on each other: push them back to their own sides.
			if sep < settings.rest_gap:
				var corr := normal * c.side * (settings.rest_gap - sep)
				la.nudge(best.seg_a, best.t_a, -corr * 0.5)
				lb.nudge(best.seg_b, best.t_b, corr * 0.5)
			contact_point = (best.point_a + best.point_b) * 0.5
			# B sits on the `side` of A along the normal: pressing means closing that gap.
			_press[a] = normal * c.side
			_press[b] = -normal * c.side
			_fraction[a] = (best.seg_a + best.t_a) / la.segment_count()
			_fraction[b] = (best.seg_b + best.t_b) / lb.segment_count()
			# Hooked lines bend around the contact: both kites now pull from there.
			a.hook_active = true
			a.hook_point = best.point_a
			b.hook_active = true
			b.hook_point = best.point_b
			result = _saw(a, b, best, normal, dt)

	c.prev_sign = sign
	c.prev_seg_a = best.seg_a
	c.prev_seg_b = best.seg_b
	c.prev_interior = interior
	c.prev_normal = normal
	c.have_prev = true
	return result


func _can_fight(f: Flyer) -> bool:
	return f.has_kite_in_air() and is_instance_valid(f.line) and f.line.is_fighting()


func _end_contact(a: Flyer, b: Flyer, c: Contact) -> void:
	a.hook_active = false
	b.hook_active = false
	_press.erase(a)
	_press.erase(b)
	_fraction.erase(a)
	_fraction.erase(b)
	if c.active:
		c.active = false
		contact_ended.emit(a, b)


## Saw both lines at the contact. Returns intensity 0..1.
func _saw(a: Flyer, b: Flyer, best: Closest, normal: Vector3, dt: float) -> float:
	var la := a.line
	var lb := b.line
	var tan_a := (la.points[best.seg_a + 1] - la.points[best.seg_a]).normalized()
	var tan_b := (lb.points[best.seg_b + 1] - lb.points[best.seg_b]).normalized()
	var va := la.point_velocity(best.seg_a, dt).lerp(la.point_velocity(best.seg_a + 1, dt), best.t_a)
	var vb := lb.point_velocity(best.seg_b, dt).lerp(lb.point_velocity(best.seg_b + 1, dt), best.t_b)
	# Line material: sideways motion from the string, motion along the string from
	# the reel (a taut line flows toward the hand at the reel-in rate).
	var mat_a := va - tan_a * va.dot(tan_a) + tan_a * a.line_rate
	var mat_b := vb - tan_b * vb.dot(tan_b) + tan_b * b.line_rate
	var slide := mat_a - mat_b
	slide -= normal * slide.dot(normal)
	var slide_speed := minf(slide.length(), settings.max_slide_speed) + settings.min_slide_speed
	contact_slide_speed = slide_speed
	var dmg_a := _damage(a, b, slide_speed)
	var dmg_b := _damage(b, a, slide_speed)
	var r := settings.randomness
	# A puppet's line (online) wears on its owner's PC; its health arrives from there.
	if not a.puppet:
		la.health -= dmg_a * dt * _rng.randf_range(1.0 - r, 1.0 + r)
	if not b.puppet:
		lb.health -= dmg_b * dt * _rng.randf_range(1.0 - r, 1.0 + r)
	var cut_a := not a.puppet and la.health <= 0.0
	var cut_b := not b.puppet and lb.health <= 0.0
	if cut_a and (not cut_b or la.health <= lb.health):
		_cut(a, b, best.seg_a)
	elif cut_b:
		_cut(b, a, best.seg_b)
	return clampf((dmg_a + dmg_b) / (settings.base_cut_rate * 8.0), 0.0, 1.0)


## Damage per second to `victim`'s line from `other`'s line.
func _damage(victim: Flyer, other: Flyer, slide_speed: float) -> float:
	# Fresh line running through the contact spreads the wear.
	var rate := victim.line_rate
	var along := absf(rate) * (settings.payout_spread_weight if rate > 0.0 else settings.pull_spread_weight)
	var spread := 1.0 / (1.0 + settings.wear_spread * along)
	var exposure := lerpf(settings.slack_cut_factor, 1.0, clampf(victim.tension / settings.tension_reference, 0.0, 1.0))
	return (settings.base_cut_rate * other.line_settings.manja_sharpness * other.sharpness_scale * slide_speed * spread * exposure
		/ victim.line_settings.line_strength)


## Dev helper (--debug-cut): cut a flyer's line halfway, with all the effects.
func debug_cut(victim: Flyer, attacker: Flyer) -> void:
	if not victim.has_kite_in_air():
		return
	var seg := victim.line.segment_count() / 2
	contact_point = victim.line.points[seg]
	_cut(victim, attacker, seg)


## Online: the friend's PC cut their own line (`victim`, a puppet here) near `point`. Split
## this PC's copy of it there, with the sparks and the snap. False when there is no line.
func apply_remote_cut(victim: Flyer, attacker: Flyer, point: Vector3) -> bool:
	if not victim.has_kite_in_air():
		return false
	var pts := victim.line.points
	var seg := 0
	var best := INF
	for i in pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(point, pts[i], pts[i + 1])
		var d := q.distance_squared_to(point)
		if d < best:
			best = d
			seg = i
	contact_point = point
	_cut(victim, attacker, seg)
	return true


func _cut(victim: Flyer, attacker: Flyer, seg: int) -> void:
	var point := contact_point
	victim.cut_line(seg)
	attacker.hook_active = false
	for key in _pairs:
		(_pairs[key] as Contact).active = false
	_press.clear()
	_fraction.clear()
	contact_active = false
	if effects_enabled:
		_burst.global_position = point
		_burst.restart()
		_snap_player.global_position = point
		_snap_player.volume_db = settings.snap_volume_db
		if sound_enabled:
			_snap_player.play()
		if slowmo_enabled and settings.cut_slowmo_seconds > 0.0 and settings.cut_slowmo_scale < 1.0:
			Engine.time_scale = settings.cut_slowmo_scale
			get_tree().create_timer(settings.cut_slowmo_seconds, true, false, true).timeout.connect(
				func() -> void: Engine.time_scale = 1.0)
	line_cut.emit(victim, attacker, point)


## Closest pair of segments between two strings (skipping line near the hands).
func _closest(la: KiteLine, lb: KiteLine, hand_a: Vector3, hand_b: Vector3, search: float) -> Closest:
	var best := Closest.new()
	var pa := la.points
	var pb := lb.points
	var box_a := _bounds(pa).grow(search)
	if not box_a.intersects(_bounds(pb)):
		return best
	var skip2 := settings.ignore_near_hand * settings.ignore_near_hand
	for i in pa.size() - 1:
		var a0 := pa[i]
		var a1 := pa[i + 1]
		if a1.distance_squared_to(hand_a) < skip2:
			continue
		var amin := a0.min(a1) - Vector3.ONE * search
		var amax := a0.max(a1) + Vector3.ONE * search
		for j in pb.size() - 1:
			var b0 := pb[j]
			var b1 := pb[j + 1]
			var bmin := b0.min(b1)
			var bmax := b0.max(b1)
			if bmax.x < amin.x or bmin.x > amax.x or bmax.y < amin.y or bmin.y > amax.y or bmax.z < amin.z or bmin.z > amax.z:
				continue
			if b1.distance_squared_to(hand_b) < skip2:
				continue
			var cp := Geometry3D.get_closest_points_between_segments(a0, a1, b0, b1)
			var d := cp[0].distance_to(cp[1])
			if d < best.dist:
				best.found = true
				best.dist = d
				best.seg_a = i
				best.seg_b = j
				best.point_a = cp[0]
				best.point_b = cp[1]
				best.t_a = _param(a0, a1, cp[0])
				best.t_b = _param(b0, b1, cp[1])
	return best


func _common_normal(la: KiteLine, lb: KiteLine, best: Closest) -> Vector3:
	var da := (la.points[best.seg_a + 1] - la.points[best.seg_a]).normalized()
	var db := (lb.points[best.seg_b + 1] - lb.points[best.seg_b]).normalized()
	var n := da.cross(db)
	# Nearly parallel segments (under ~6 degrees) give a noisy cross product: use
	# the gap between the lines instead.
	if n.length_squared() < 0.01:
		var gap := best.point_b - best.point_a
		n = gap - da * gap.dot(da)
	return n.normalized() if n.length_squared() > 1e-12 else Vector3.UP


static func _at_line_end(line: KiteLine, seg: int, t: float) -> bool:
	return (seg == 0 and t < 0.01) or (seg == line.segment_count() - 1 and t > 0.99)


static func _param(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	return clampf((p - a).dot(ab) / len2, 0.0, 1.0) if len2 > 1e-12 else 0.0


static func _bounds(pts: PackedVector3Array) -> AABB:
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	return box


func _update_effects() -> void:
	var on := effects_enabled and contact_active
	_sparks.emitting = on
	if on:
		_sparks.global_position = contact_point
		# Harder sawing: bigger, faster sparks.
		var k := clampf(0.3 + contact_intensity, 0.3, 1.3)
		_sparks.scale_amount_max = 1.6 * k
		_sparks.initial_velocity_max = 4.5 * k
		if not _saw_player.playing:
			if sound_enabled:
				_saw_player.play()
		_saw_player.global_position = contact_point
		_saw_player.volume_db = settings.saw_volume_db + linear_to_db(clampf(0.3 + contact_intensity, 0.05, 1.0))
	elif _saw_player.playing:
		_saw_player.stop()


## Draws one invisible spark at `point` (in view, at the start), so the sparks' shader is
## built before the first contact or cut instead of during it (a first draw stalls a frame
## for over 100 ms on macOS OpenGL). The dust puffs share the shader.
func warm_up(point: Vector3) -> void:
	var p := _make_particles(true)
	p.amount = 1
	p.lifetime = 0.2
	var clear := Gradient.new()
	clear.set_color(0, Color(1, 1, 1, 0))
	clear.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = clear
	p.global_position = point
	p.emitting = true
	get_tree().create_timer(0.5, false).timeout.connect(p.queue_free)


func _make_particles(burst: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = mat
	p.mesh = quad
	p.amount = 70 if burst else maxi(int(settings.spark_rate * 0.4), 1)
	p.lifetime = 0.6 if burst else 0.4
	p.one_shot = burst
	p.explosiveness = 1.0 if burst else 0.0
	p.emitting = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0 if burst else 1.5
	p.initial_velocity_max = 9.0 if burst else 4.5
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
	ramp.set_color(1, Color(1.0, 0.45, 0.1, 0.0))
	p.color_ramp = ramp
	p.top_level = true
	add_child(p)
	return p
