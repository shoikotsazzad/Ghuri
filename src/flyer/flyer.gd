class_name Flyer
extends Node3D
## A kite flyer: a placeholder person holding a spool. Owns one kite at a time
## and runs the reel: holding pull reels line in (the hand slips past a tension
## limit), releasing lets the kite draw line out. Line tension is a
## spring-damper on path length vs. paid-out length.

signal kite_launched(flyer: Flyer)
signal kite_crashed(flyer: Flyer)
## The line was cut. The kite drifts away.
signal line_cut(flyer: Flyer)

const KITE_SCENE := preload("res://src/kite/kite.tscn")

@export var display_name := "YOU"
@export var shirt_color := Color(0.80, 0.18, 0.15)
@export var kite_settings: KiteSettings
@export var line_settings: LineSettings

@export_group("Kite look")
@export var kite_body_color := Color(0.80, 0.16, 0.14)
@export var kite_top_color := Color(0.98, 0.80, 0.22)
@export var kite_tail_color := Color(0.16, 0.20, 0.28)
@export var line_color := Color(0.75, 0.10, 0.15)
## Border string around the kite sail.
@export var kite_outline_color := Color("3b3036")

## Control inputs, written by PlayerInput or AIPilot every physics frame.
var pull := false
var steer := 0.0
## False during countdowns and after the match: the reel holds, no steering.
var controls_enabled := true

var kite: Kite
## The string from the hand to the kite.
var line: KiteLine
## Paid-out line, m.
var line_length := 0.0
## Rate of change of paid-out line, m/s (negative while reeling in).
var line_rate := 0.0
## Line tension at the kite, N.
var tension := 0.0
## While this line is hooked on another (set by CutManager), it bends around
## the hook point: the kite is pulled toward it and the path runs through it.
var hook_active := false
var hook_point := Vector3.ZERO

var _prev_path := 0.0
## Extra path length through the hook when it formed (a bowed string already runs
## a little longer than straight); only the bend added after that tightens the line.
var _hook_base := 0.0
var _was_hooked := false
## Cut-away pieces still on screen: drifting kites with their strings, and the
## loose end left in the hand. Each entry: {kite, line, time}.
var _debris: Array[Dictionary] = []

@onready var hand: Marker3D = $Hand


func _ready() -> void:
	var body := $Body as MeshInstance3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = shirt_color
	body.material_override = mat


func hand_position() -> Vector3:
	return hand.global_position


## True while this flyer has a kite on a line (not cut, not crashed).
func has_kite_in_air() -> bool:
	return is_instance_valid(kite) and not kite.is_free


func kite_position() -> Vector3:
	return kite.global_position if is_instance_valid(kite) else hand_position()


## Launch a fresh kite downwind of the hand, nose up, on a short taut line.
func launch_kite() -> void:
	remove_kite()
	var down := Wind.current.mean_direction() if Wind.current else -global_basis.z
	var elevation := deg_to_rad(line_settings.launch_elevation_deg)
	var dir := (down * cos(elevation) + Vector3.UP * sin(elevation)).normalized()
	line_length = line_settings.start_length
	var pos := hand_position() + dir * line_length
	kite = KITE_SCENE.instantiate() as Kite
	kite.settings = kite_settings
	kite.body_color = kite_body_color
	kite.top_color = kite_top_color
	kite.tail_color = kite_tail_color
	kite.outline_color = kite_outline_color
	kite.top_level = true
	add_child(kite)
	kite.global_transform = Transform3D(_kite_basis(-dir), pos)
	kite.crashed.connect(_on_kite_crashed)
	line = KiteLine.new()
	line.name = "Line"
	add_child(line)
	line.setup(line_settings, line_color, hand_position(), kite.bridle_position(), line_length)
	_prev_path = line_length
	tension = 0.0
	line_rate = 0.0
	hook_active = false
	kite_launched.emit(self)


## Remove the current kite and line (if any) without any effects.
func remove_kite() -> void:
	if is_instance_valid(kite):
		kite.queue_free()
	if is_instance_valid(line):
		line.queue_free()
	kite = null
	line = null
	tension = 0.0
	line_rate = 0.0
	hook_active = false


## Cut the line at segment `seg`: the kite and the far piece of string drift
## away, the near piece stays in the hand and falls. The flyer has no kite until
## launch_kite() is called again.
func cut_line(seg: int) -> void:
	if not has_kite_in_air():
		return
	var piece := line.cut_at(seg)
	piece.name = "CutPiece"
	add_child(piece)
	kite.release_tether()
	_debris.append({"kite": kite, "line": piece, "time": 0.0})
	_debris.append({"kite": null, "line": line, "time": 0.0})
	kite = null
	line = null
	tension = 0.0
	line_rate = 0.0
	hook_active = false
	line_cut.emit(self)


## Remove all cut-away debris at once (used on restart).
func clear_debris() -> void:
	for d in _debris:
		_free_debris(d)
	_debris.clear()


func _physics_process(delta: float) -> void:
	_update_debris(delta)
	if not has_kite_in_air():
		tension = 0.0
		line_rate = 0.0
		return
	var hand_pos := hand_position()
	var kite_pos := kite.bridle_position()
	# While hooked the line bends around the hook point: the kite is pulled toward
	# it, and pressing the hook further in lengthens the path (tightens the line).
	var straight := hand_pos.distance_to(kite_pos)
	var path := straight
	var pull_dir := (hand_pos - kite_pos).normalized()
	if hook_active:
		var extra := hand_pos.distance_to(hook_point) + hook_point.distance_to(kite_pos) - straight
		if not _was_hooked:
			_hook_base = extra
		path += maxf(extra - _hook_base, 0.0)
		pull_dir = (hook_point - kite_pos).normalized()
	_was_hooked = hook_active
	var path_rate := (path - _prev_path) / delta
	_prev_path = path

	# Reel. Pull: reel in at pull speed. Release: the spool lets out just enough
	# line to hold payout_tension (friction), no faster than payout_max_speed.
	var s := line_settings
	var previous_length := line_length
	if controls_enabled and pull:
		line_length -= s.pull_speed * delta
	elif controls_enabled:
		var spring_t := s.stiffness * (path - line_length) + s.damping * path_rate
		if spring_t > s.payout_tension:
			var wanted := path - s.payout_tension / s.stiffness
			line_length += clampf(wanted - line_length, 0.0, s.payout_max_speed * delta)
	line_length = clampf(line_length, s.min_length, s.max_length)

	# Tension: spring-damper on stretch. Lines only pull, never push.
	var stretch := path - line_length
	var t := 0.0
	if stretch > 0.0:
		t = maxf(s.stiffness * stretch + s.damping * path_rate, 0.0)
	# The hand can only hold so much: above the limit, the line slips out.
	if t > s.hand_max_tension:
		line_length = minf(line_length + (t - s.hand_max_tension) / s.stiffness, s.max_length)
		t = s.hand_max_tension
	tension = t
	line_rate = (line_length - previous_length) / delta

	kite.set_tether(pull_dir, tension, hand_pos)
	kite.steer_input = clampf(steer, -1.0, 1.0) if controls_enabled else 0.0
	kite.pulling = controls_enabled and pull

	line.set_total_length(line_length)
	line.start_anchor = hand_pos
	line.end_anchor = kite_pos
	line.simulate(delta)


func _update_debris(delta: float) -> void:
	var lifetime := kite_settings.free_lifetime
	for i in range(_debris.size() - 1, -1, -1):
		var d := _debris[i]
		d["time"] = float(d["time"]) + delta
		var piece: KiteLine = d["line"] if is_instance_valid(d["line"]) else null
		var k: Kite = d["kite"] if is_instance_valid(d["kite"]) else null
		# The hand piece fades in a few seconds; drifting kites stay longer.
		var limit := lifetime if is_instance_valid(k) else minf(lifetime, 6.0)
		if is_instance_valid(piece):
			# Strings fade out over the last few seconds of their life.
			piece.loose_time = maxf(float(d["time"]) - (limit - 6.0), 0.001)
			if piece.pin_start:
				piece.start_anchor = hand_position()
			if piece.pin_end and is_instance_valid(k):
				piece.end_anchor = k.bridle_position()
			piece.simulate(delta)
		if float(d["time"]) > limit:
			_free_debris(d)
			_debris.remove_at(i)


func _free_debris(d: Dictionary) -> void:
	for key in ["kite", "line"]:
		if is_instance_valid(d[key]):
			(d[key] as Node).queue_free()


func _on_kite_crashed(k: Kite) -> void:
	if k == kite:
		kite_crashed.emit(self)


## Basis with the sail's front face pointing along `face` and the nose as close to up as possible.
static func _kite_basis(face: Vector3) -> Basis:
	var z := face.normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	return Basis(y.cross(z), y, z)
