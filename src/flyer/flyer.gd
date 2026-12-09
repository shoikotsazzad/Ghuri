class_name Flyer
extends Node3D
## A kite flyer: a placeholder person holding a spool. Owns one kite at a time
## and runs the reel: holding pull reels line in (the hand slips past a tension
## limit), releasing lets the kite draw line out. Line tension is a
## spring-damper on path length vs. paid-out length.

signal kite_launched(flyer: Flyer)
signal kite_crashed(flyer: Flyer)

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
## When lines are hooked together, the line bends around this point.
var hook_active := false
var hook_point := Vector3.ZERO

var _prev_path := 0.0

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
	hook_active = false


func _physics_process(delta: float) -> void:
	if not has_kite_in_air():
		tension = 0.0
		line_rate = 0.0
		return
	var hand_pos := hand_position()
	var kite_pos := kite.bridle_position()
	var anchor := hook_point if hook_active else hand_pos
	var path := hand_pos.distance_to(kite_pos)
	if hook_active:
		path = hand_pos.distance_to(hook_point) + hook_point.distance_to(kite_pos)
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

	kite.set_tether((anchor - kite_pos).normalized(), tension, hand_pos)
	kite.steer_input = clampf(steer, -1.0, 1.0) if controls_enabled else 0.0
	kite.pulling = controls_enabled and pull

	line.set_total_length(line_length)
	line.start_anchor = hand_pos
	line.end_anchor = kite_pos
	line.simulate(delta)


func _on_kite_crashed(k: Kite) -> void:
	if k == kite:
		kite_crashed.emit(self)


## Basis with the sail's front face pointing along `face` and the nose as close to up as possible.
static func _kite_basis(face: Vector3) -> Basis:
	var z := face.normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	return Basis(y.cross(z), y, z)
