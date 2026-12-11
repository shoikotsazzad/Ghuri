class_name NetPuppet
extends Node
## Plays back the friend's flyer (its parent, a puppet Flyer) from what their PC sends.
##
## STATE and LINE snapshots are buffered and played back a little in the past (the delay),
## so the kite glides between them: a curve through the two snapshots around the playback
## time that follows their velocities. When snapshots are late the kite carries on along its
## last velocity for extrapolate_limit, then holds. The delay follows how late snapshots
## arrive (their age on the shared clock plus one send interval and the jitter), kept between
## interp_delay_min and interp_delay_max, and changes slowly so playback never jumps.
##
## Cuts and crashes arrive as events stamped with the shared clock; they happen when playback
## reaches them, where the kite is drawn at that moment. A cut kite's life number is never
## shown again, even if a late snapshot still has it.

## The friend's PC cut their line (a cut of the line this PC draws for them).
signal kite_cut(point: Vector3)
## The friend's kite crashed.
signal kite_crashed
## The friend has a new kite (a new life number), after a cut or a crash.
signal new_kite

var settings: OnlineSettings
## Returns the shared clock now: seconds since the match began, on the server clock.
var clock: Callable

var _flyer: Flyer
var _states: Array[Dictionary] = []
var _lines: Array[Dictionary] = []
var _events: Array[Dictionary] = []
var _delay := 0.1
## How late snapshots arrive (s, smoothed) and how much that varies.
var _age := -1.0
var _age_jitter := 0.0
## Seconds (game time) since the last snapshot arrived.
var _quiet := 0.0
## Life numbers of kites the friend has lost to a cut.
var _dead_lives: Dictionary = {}
var _shown_life := -1


func _ready() -> void:
	# Before the flyer's own step (and its line) each physics frame.
	process_physics_priority = -20
	_flyer = get_parent() as Flyer
	_delay = settings.interp_delay_min


## A STATE packet from the friend.
func push_state(data: PackedByteArray) -> void:
	var s := NetSnapshot.decode_state(data)
	if not s.is_empty():
		push_snapshot(s)


## A decoded STATE (NetSnapshot.decode_state) from the friend.
func push_snapshot(s: Dictionary) -> void:
	_quiet = 0.0
	var t := float(s["t"])
	if not _states.is_empty() and t <= float(_states[-1]["t"]):
		return  # a repeat, or out of order
	_states.append(s)
	var age: float = clock.call() - t
	if _age < 0.0:
		_age = age
	else:
		_age_jitter = lerpf(_age_jitter, absf(age - _age), 0.1)
		_age = lerpf(_age, age, 0.1)
	while _states.size() > 64:
		_states.pop_front()


## A LINE packet from the friend.
func push_line(data: PackedByteArray) -> void:
	var l := NetSnapshot.decode_line(data)
	if l.is_empty() or (not _lines.is_empty() and float(l["t"]) <= float(_lines[-1]["t"])):
		return
	_lines.append(l)
	while _lines.size() > 32:
		_lines.pop_front()


## A cut or crash from the friend: {"kind": "cut"|"crash", "t", "life", "point"}.
func push_event(e: Dictionary) -> void:
	_events.append(e)
	_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))


## Plays every cut and crash that has arrived, now, without waiting for playback to reach
## it. At the finish, so the winning cut shows before the result.
func play_pending_events() -> void:
	while not _events.is_empty():
		_apply_event(_events.pop_front())


## Seconds since the friend's last snapshot arrived.
func quiet_time() -> float:
	return _quiet


## How far in the past the friend is drawn now, s.
func delay() -> float:
	return _delay


func _physics_process(delta: float) -> void:
	_quiet += delta
	if _age >= 0.0:
		var want := clampf(_age + 1.0 / settings.state_rate + 2.0 * _age_jitter,
			settings.interp_delay_min, settings.interp_delay_max)
		_delay = move_toward(_delay, want, delta * 0.25)
	var rt: float = clock.call() - _delay
	while not _events.is_empty() and float(_events[0]["t"]) <= rt:
		_apply_event(_events.pop_front())
	if _states.is_empty():
		return
	var s := sample(rt)
	var life := int(s["life"])
	if _dead_lives.has(life) and has_kite(s):
		# A snapshot from before the cut still shows the kite: it has gone (packed stays packed).
		s["state"] = Flyer.KiteState.NONE
		s["has_line"] = false
	if has_kite(s) and life != _shown_life:
		var first := _shown_life < 0
		_shown_life = life
		if not first:
			new_kite.emit()
	_flyer.puppet_velocity = s["vel"]
	_flyer.mirror(s, Transform3D(Basis(s["rot"] as Quaternion), s["pos"]))
	_flyer.puppet_line_targets = sample_line(rt, life)
	_flyer.puppet_line_follow = settings.line_follow


## The friend's state at shared time `rt`, from the snapshots around it.
func sample(rt: float) -> Dictionary:
	# Drop snapshots playback has passed (keeping the one just before rt).
	while _states.size() >= 2 and float(_states[1]["t"]) <= rt:
		_states.pop_front()
	var a: Dictionary = _states[0]
	if _states.size() == 1 or rt <= float(a["t"]):
		return _carry_on(a, rt)  # past the newest snapshot
	var b: Dictionary = _states[1]
	if int(a["life"]) != int(b["life"]) or not has_kite(a) or not has_kite(b):
		# A different kite, or the kite comes or goes (a cut or packed kite has no pose): never
		# blend into it.
		return _carry_on(a, rt)
	var out := a.duplicate()
	var span := maxf(float(b["t"]) - float(a["t"]), 1e-4)
	var u := clampf((rt - float(a["t"])) / span, 0.0, 1.0)
	var pa: Vector3 = a["pos"]
	var pb: Vector3 = b["pos"]
	# Flying kites follow their velocities; held ones (no physics velocity) move evenly.
	var flying := int(a["state"]) == Flyer.KiteState.FLYING and int(b["state"]) == Flyer.KiteState.FLYING
	var va: Vector3 = a["vel"] if flying else (pb - pa) / span
	var vb: Vector3 = b["vel"] if flying else va
	out["pos"] = hermite(pa, va * span, pb, vb * span, u)
	out["vel"] = va.lerp(vb, u)
	out["rot"] = (a["rot"] as Quaternion).slerp(b["rot"], u)
	for k: String in ["line_length", "line_rate", "tension", "health", "lift", "shrink", "steer"]:
		out[k] = lerpf(float(a[k]), float(b[k]), u)
	out["helper_pos"] = (a["helper_pos"] as Vector3).lerp(b["helper_pos"], u)
	out["helper_yaw"] = lerp_angle(float(a["helper_yaw"]), float(b["helper_yaw"]), u)
	return out


## Snapshot `a` played at a later time `rt`: a flying kite carries on along its velocity for
## a moment (extrapolate_limit), anything else stays put.
func _carry_on(a: Dictionary, rt: float) -> Dictionary:
	var out := a.duplicate()
	if rt > float(a["t"]) and int(a["state"]) == Flyer.KiteState.FLYING:
		out["pos"] = (a["pos"] as Vector3) + (a["vel"] as Vector3) * minf(rt - float(a["t"]), settings.extrapolate_limit)
	return out


## True when the snapshot has a kite (on the ground, in hand or flying).
static func has_kite(s: Dictionary) -> bool:
	var st := int(s["state"])
	return st != Flyer.KiteState.NONE and st != Flyer.KiteState.PACKED


## The friend's line points at shared time `rt` for kite `life` (empty if none).
func sample_line(rt: float, life: int) -> PackedVector3Array:
	while _lines.size() >= 2 and float(_lines[1]["t"]) <= rt:
		_lines.pop_front()
	if _lines.is_empty() or int(_lines[0]["life"]) != life:
		return PackedVector3Array()
	var a: Dictionary = _lines[0]
	if _lines.size() == 1 or rt <= float(a["t"]) or int(_lines[1]["life"]) != life:
		return a["points"]
	var b: Dictionary = _lines[1]
	var pa: PackedVector3Array = a["points"]
	var pb: PackedVector3Array = b["points"]
	if pa.size() != pb.size():
		return pa
	var u := clampf((rt - float(a["t"])) / maxf(float(b["t"]) - float(a["t"]), 1e-4), 0.0, 1.0)
	var out := PackedVector3Array()
	for i in pa.size():
		out.append(pa[i].lerp(pb[i], u))
	return out


func _apply_event(e: Dictionary) -> void:
	var life := int(e.get("life", -1))
	match String(e.get("kind", "")):
		"cut":
			_dead_lives[life] = true
			if life == _flyer.kite_life and _flyer.has_kite_in_air():
				var p: Array = e.get("point", [])
				var point := Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() == 3 else _flyer.kite_position()
				kite_cut.emit(point)
		"crash":
			if life == _flyer.kite_life and _flyer.has_kite():
				kite_crashed.emit()


## Cubic Hermite curve from p0 to p1 with end tangents m0 and m1 (already scaled to the span).
static func hermite(p0: Vector3, m0: Vector3, p1: Vector3, m1: Vector3, u: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	return (p0 * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u)
		+ p1 * (-2.0 * u3 + 3.0 * u2) + m1 * (u3 - u2))
