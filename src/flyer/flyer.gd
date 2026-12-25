class_name Flyer
extends Node3D
## A kite flyer: a person (drawn by the CharacterModel child) holding a spool, with one kite at a time.
##
## The kite goes through these states:
##   GROUNDED  lying on the ground. Near the feet, hold pull to pick it up. Further
##             out, a tap of pull stands it up into the wind and tugs it into the
##             air; holding reel hauls it in along the ground.
##   HELD      in the flyer's hands: holding pull lifts it to chest height, and
##             releasing lets the wind take it. A kite reeled into the hand is
##             caught and put down (or packed after the match).
##   HELPER    a helper walks it out downwind and holds it up; a tap of pull tugs
##             it into the air.
##   FLYING    on the line. Holding pull reels in (the hand slips past a tension
##             limit), releasing lets the kite draw line out, and holding reel winds
##             in gently with the bridle eased off, to land. Reeling plus pulling
##             cranks too fast: the kite nosedives and crashes.
##   PACKED    the line is wound in and the kite stowed (after the match).
##   CARRIED   before the match: carried at the flyer's side on the walk to the spot, with
##             no line tied yet. lay_kite_down() puts it on the ground for the gear check
##             (GROUNDED with no line); ground_kite() ties the line on.
## Line tension is a spring-damper on path length vs. paid-out length.
##
## Online, the friend's flyer is a puppet: nothing above is simulated for it. A NetPuppet
## mirrors what the friend's PC sends (mirror(), puppet_crash(), cut_line()), and only the
## drawing (kite size, the line between hand and kite, the spool, cut-away pieces) runs here.

signal kite_launched(flyer: Flyer)
signal kite_crashed(flyer: Flyer)
## The crash came from a nosedive (reeled in too fast).
signal nosedive_crashed(flyer: Flyer)
## Reeled in too fast: the kite tipped into a nosedive.
signal nosedive_started(flyer: Flyer)
## The line was cut. The kite drifts away.
signal line_cut(flyer: Flyer)
## The kite settled softly on the ground.
signal kite_landed(flyer: Flyer)
## The line is wound in and the kite is stowed.
signal kite_packed(flyer: Flyer)

enum KiteState { NONE, GROUNDED, HELD, HELPER, FLYING, PACKED, CARRIED }
enum Warning { NONE, SINKING, DIVING, WEAK_WIND, REEL_TOO_FAST }
## What the flyer is doing in a chase (KiteChase sets it; the CharacterModel reads it):
## running, riding the bike, or gathering in a cut kite's loose line.
enum Travel { NONE, RUN, RIDE, GATHER }

const KITE_SCENE := preload("res://src/kite/kite.tscn")
## Height of a lying kite's centre above the floor, m (geometry, not tuning).
const LIE_HEIGHT := 0.06
## Shortest line the reel winds down to before the kite is caught, m.
const REEL_MIN_LENGTH := 0.3
## Radius of the spool mesh, m (for spinning it at the line speed).
const SPOOL_RADIUS := 0.07
## A carried kite is held by the spine this far below its middle, as a share of its height
## (the CharacterModel's spine grip), and this far off the sail on the flyer's side, m.
const CARRY_GRIP := -0.22
const CARRY_GRIP_DEPTH := 0.035

@export var display_name := "YOU"
@export var kite_settings: KiteSettings
@export var line_settings: LineSettings
@export var launch_settings: LaunchSettings

@export_group("Kite look")
@export var kite_body_color := Color(0.80, 0.16, 0.14)
@export var kite_top_color := Color(0.98, 0.80, 0.22)
@export var kite_tail_color := Color(0.16, 0.20, 0.28)
@export var line_color := Color(0.75, 0.10, 0.15)
## Border string around the kite sail.
@export var kite_outline_color := Color("3b3036")
## The kite flown, with any workshop build (set by the match): its model and marks, its frame
## and the tails it may carry. Null: a Classic Fighter in the colours above (the rival's own).
var kite_type: KiteType
## Fly the kite's next colourway (player 2 in the same kite and colours as player 1).
var kite_second := false
## A tail tied on by hand for this match (the story's lesson). Null: the kite's own choice.
var tail_override: KiteTail
## The tail tied on the kite in use (worked out when it is made, from the wind).
var tail: KiteTail
## What tails do (tuning/tails.tres).
@export var tail_settings: TailSettings = preload("res://tuning/tails.tres")

@export_group("Helper and effects")
## Dust thrown up when a kite crashes.
@export var crash_dust_color := Color("c9ae8a")

## Control inputs, written by PlayerInput or AIPilot every physics frame.
var pull := false
var steer := 0.0
## Hold to wind the line in gently with the bridle eased off (landing).
var reel := false
## False after the match: pull, steer and reel are ignored.
var controls_enabled := true
## Held to ride the bike in a chase (written by PlayerInput).
var want_bike := false
## In a chase: running, riding (on `bike`) or neither. Set by KiteChase.
var travel := Travel.NONE
## The bike ridden in a chase (its grips are read by the CharacterModel), or null.
var bike: ChaseBike
## Steering and reel speed multiplier. Below 1 after a nosedive crash last match.
var handling := 1.0
## Use a helper for launches. Starts from launch_settings.helper_launch; toggle_helper() flips it.
var use_helper := false
## A landing aid (the story's first landing): while reeling in with no steering, the nose is
## kept up as in the pack-up, so the kite glides down to the hand instead of swinging into
## the roof.
var landing_aid := false
## The spool this flyer brought (set by the match). Its manja sharpness and ratchet apply.
var spool_type: SpoolType:
	set(v):
		spool_type = v
		sharpness_scale = (v.sharpness_scale if v else 1.0) * kite_cut_scale
		ratchet_engaged = false
## The kite's cut strength: its handling file's `cut_scale` times the workshop build's
## (KiteType.cut_scale); set by the match.
var kite_cut_scale := 1.0:
	set(v):
		kite_cut_scale = v
		sharpness_scale = (spool_type.sharpness_scale if spool_type else 1.0) * v
## Multiplies this line's manja sharpness: the spool's (glass-coated spools cut faster) times
## the kite's cut strength.
var sharpness_scale := 1.0
## The brass ratchet is locked: the line can't slip or be let out; reeling in still works.
var ratchet_engaged := false
## The kite's parts, put on in order at the gear check (complete when it is skipped). The
## launch needs every one (Match.begin_launch). The kite shows the parts that are on
## (show_assembly).
var assembly := KiteAssembly.new()

## Online: the friend's flyer, flown on their PC (see the class notes). Set by the match.
var puppet := false
## A puppet's line is pulled toward these points (the friend's line, evenly spaced from hand
## to kite), set by the NetPuppet every physics frame. Empty = no pull.
var puppet_line_targets := PackedVector3Array()
## How fast a puppet's line follows puppet_line_targets, 1/s.
var puppet_line_follow := 8.0
## A puppet kite's velocity, m/s (it drifts on with it after a cut).
var puppet_velocity := Vector3.ZERO
## Counts the kites this flyer has had: each new kite gets the next number (online, a cut or
## crash names the kite it happened to).
var kite_life := 0

var kite_state := KiteState.NONE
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
## How fast the reel is cranking right now, m/s (0 when not reeling).
var reel_speed := 0.0
## After the match: the flyer lands the kite and packs up by itself.
var packing := false
## The current flight warning, for the HUD.
var warning := Warning.NONE

var _prev_path := 0.0
## Extra path length through the hook when it formed (a bowed string already runs
## a little longer than straight); only the bend added after that tightens the line.
var _hook_base := 0.0
var _was_hooked := false
## Cut-away pieces still on screen: drifting kites with their strings, and the
## loose end left in the hand. Each entry: {kite, line, time}.
var _debris: Array[Dictionary] = []

var _prev_pull := false
## HELD: 0 = on the ground, 1 = at chest height.
var _lift := 0.0
## HELD after catching a kite from the air: it is put down, not launched.
var _caught := false
## GROUNDED: the floor point the kite lies on, and where its nose points.
var _rest_point := Vector3.ZERO
var _rest_nose := Vector3.FORWARD
## GROUNDED far away: stand-up progress before a tug relaunch (-1 = not standing up).
var _standing := -1.0
## Smooth move into a new held pose.
var _pose_from := Transform3D.IDENTITY
var _pose_blend := 1.0
var _held_velocity := Vector3.ZERO
## HELPER: floor point under the helper's hands, where they are walking to, and
## whether they are bringing the kite back.
var _helper_point := Vector3.ZERO
var _helper_goal := Vector3.ZERO
var _helper_home := false
var _helper_pending := false
## The helper has to walk over to the kite before picking it up.
var _helper_fetch := false
## Not holding the kite: the helper walks to (and stands at) _helper_rest beside the flyer.
var _helper_idle := false
var _helper_rest := Vector3.ZERO
## Which side of the flyer the helper stands on: +1 right, -1 left (facing downwind).
var _helper_side := 1.0
## In the air but still low: tugs help it climb.
var _launching := false
var _tug_left := 0.0
var _slack_time := 0.0
var _drop := 0.0
var _depower := 0.0
var _hang_time := 0.0
var _over_speed_time := 0.0
var _pack_wait := 0.0
var _pack_progress := 0.0
var _vy := 0.0
var _warn_candidate := Warning.NONE
var _warn_time := 0.0
var _wind_ok := 1.0
## Contact reports from the kite, handled on the next physics frame.
var _touch_pending := false
var _touch_speed := 0.0
var _touch_normal := Vector3.ZERO

@onready var hand: Marker3D = $Hand
@onready var spool: Node3D = $Hand/Spool
@onready var helper: Node3D = $Helper


func _ready() -> void:
	if launch_settings == null:
		launch_settings = LaunchSettings.new()
	use_helper = launch_settings.helper_launch
	helper.visible = false


func hand_position() -> Vector3:
	return hand.global_position


## True while this flyer's kite is flying on a line (not on the ground, not cut).
func has_kite_in_air() -> bool:
	return kite_state == KiteState.FLYING and is_instance_valid(kite) and not kite.is_free


## True while this flyer has a kite at all (on the ground, in hand or flying).
func has_kite() -> bool:
	return is_instance_valid(kite) and not kite.is_free


## True while a line runs from the hand to a kite.
func has_line() -> bool:
	return is_instance_valid(line) and line.is_fighting() and has_kite()


## Strings whose near end is in the hand: the flying line and, after a cut, the
## loose end that falls from the hand. (Read by the CharacterModel for drawing.)
func hand_lines() -> Array[KiteLine]:
	var out: Array[KiteLine] = []
	if is_instance_valid(line) and line.pin_start:
		out.append(line)
	for d in _debris:
		var piece: KiteLine = d["line"] if is_instance_valid(d["line"]) else null
		if piece and piece.pin_start:
			out.append(piece)
	return out


func kite_position() -> Vector3:
	return kite.global_position if is_instance_valid(kite) else hand_position()


## HELD: how far the kite is raised, 0 (ground) to 1 (chest height).
func lift_amount() -> float:
	return _lift


## True while the kite lies on the ground close enough to pick up.
func kite_in_reach() -> bool:
	return kite_state == KiteState.GROUNDED and _flat_distance(_rest_point, global_position) <= launch_settings.pickup_reach


## True while the helper stands out downwind holding the kite, ready for a tug.
func helper_ready() -> bool:
	return (kite_state == KiteState.HELPER and not _helper_home
		and _flat_distance(_helper_point, _helper_goal) <= 0.05)


## In the air but still low and short: tugs help, the AI lets line out.
func is_launching() -> bool:
	return has_kite_in_air() and _launching


## True when the kite is flying with at least this much line and height above the hand.
func is_kite_up(min_line: float, min_height: float) -> bool:
	return (has_kite_in_air() and line_length >= min_line
		and kite.global_position.y - hand_position().y >= min_height)


## 0..1: how well the wind at the kite can lift it (1 = strong enough).
func wind_strength() -> float:
	return _wind_ok


## Turn so the wind is at the flyer's back.
func face_downwind() -> void:
	global_basis = Basis.looking_at(_downwind(), Vector3.UP)


## Spawn a kite already flying on start_length of line (tests and debugging).
func launch_kite() -> void:
	if puppet:
		return
	_spawn_kite()
	var down := _downwind()
	var elevation := deg_to_rad(line_settings.launch_elevation_deg)
	var dir := (down * cos(elevation) + Vector3.UP * sin(elevation)).normalized()
	line_length = line_settings.start_length
	kite.global_transform = Transform3D(_kite_basis(-dir), hand_position() + dir * line_length)
	kite.visual_boost = 1.0
	kite_state = KiteState.FLYING
	_make_line()
	_prev_path = line_length
	kite_launched.emit(self)


## Put a fresh kite on the ground in front of the flyer's feet, ready to launch, and tie the
## line on. A carried kite is put down from the hand. With use_helper the helper picks it
## up and walks it out downwind.
func ground_kite() -> void:
	if puppet:
		return
	ratchet_engaged = false
	# A kite from the walk (carried, or laid down for the gear check) is the one that goes up.
	var from_hand := has_kite() and not is_instance_valid(line) and (
		kite_state == KiteState.CARRIED or kite_state == KiteState.GROUNDED)
	if not from_hand:
		_spawn_kite()
	kite.set_held(true)
	show_assembly()  # every part on now (the launch needs them all)
	_rest_nose = _downwind()
	_rest_point = _ground_spot()
	if from_hand:
		_begin_blend()
	else:
		kite.global_transform = _lying_pose()
		_pose_blend = 1.0
	kite_state = KiteState.GROUNDED
	line_length = hand_position().distance_to(kite.bridle_position()) + launch_settings.ground_line_slack
	_make_line()
	_prev_path = line_length
	# The helper needs the physics world to find the floor: start on the next physics frame.
	_helper_pending = use_helper


## Before the match: a fresh kite in the flyer's hand, carried at their side (no line yet).
func carry_kite() -> void:
	if puppet:
		return
	ratchet_engaged = false
	_spawn_kite()
	kite.set_held(true)
	kite.pack_shrink = launch_settings.carry_scale
	kite.global_transform = _carry_pose()
	kite_state = KiteState.CARRIED
	_pose_blend = 1.0
	line_length = 0.0


## At the spot before the match: put the carried kite on the ground in front of the feet,
## downwind, for the gear check (no line yet; controls are off until the launch).
func lay_kite_down() -> void:
	if puppet or kite_state != KiteState.CARRIED or not has_kite():
		return
	_rest_nose = _downwind()
	_rest_point = _ground_spot()
	_begin_blend()
	kite_state = KiteState.GROUNDED


## Keep the helper on the side away from `point` (the other flyer), so they stay out of the fight.
func keep_helper_clear_of(point: Vector3) -> void:
	var right := _downwind().cross(Vector3.UP).normalized()
	_helper_side = -1.0 if right.dot(point - global_position) > 0.0 else 1.0


## The kite on the ground shows the parts that are on it (the gear check puts it together).
func show_assembly() -> void:
	if not is_instance_valid(kite):
		return
	var bits := 0
	for part in assembly.fitted:
		bits |= int(KiteModel.PART_BITS.get(part, 0))
	kite.show_parts(bits)


## Lock or free the brass ratchet (only on a spool that has one).
func toggle_ratchet() -> void:
	if spool_type and spool_type.ratchet and controls_enabled and not puppet:
		ratchet_engaged = not ratchet_engaged


## Call the helper to take the kite out (from the ground), or send them back with it.
func toggle_helper() -> void:
	if packing or puppet:
		return
	match kite_state:
		KiteState.GROUNDED:
			use_helper = true
			_call_helper()
		KiteState.HELPER:
			use_helper = false
			_helper_home = true


## After the match: land the kite and wind the line onto the spool.
func start_pack_up() -> void:
	if packing or puppet:
		return
	packing = true
	_pack_wait = launch_settings.pack_up_delay
	_pack_progress = 0.0


## Remove the current kite and line (if any) without any effects.
func remove_kite() -> void:
	if is_instance_valid(kite):
		kite.queue_free()
	if is_instance_valid(line):
		line.queue_free()
	kite = null
	line = null
	kite_state = KiteState.NONE
	_reset_flight()


## Cut the line at segment `seg`: the kite and the far piece of string drift
## away, the near piece stays in the hand and falls. The flyer has no kite until
## a new one is put down.
func cut_line(seg: int) -> void:
	if not has_kite_in_air():
		return
	if kite.held:
		kite.set_held(false, puppet_velocity)  # a puppet's kite: it drifts from here on this PC
	var piece := line.cut_at(seg)
	piece.name = "CutPiece"
	add_child(piece)
	kite.release_tether()
	_debris.append({"kite": kite, "line": piece, "time": 0.0})
	_debris.append({"kite": null, "line": line, "time": 0.0})
	kite = null
	line = null
	kite_state = KiteState.NONE
	_reset_flight()
	line_cut.emit(self)


## A chase takes the cut kite and the string still tied to it out of the debris, so they are
## not faded and freed: {"kite": Kite, "line": KiteLine or null}. Empty when there is none.
func take_cut_kite() -> Dictionary:
	for i in _debris.size():
		var d := _debris[i]
		if is_instance_valid(d["kite"]):
			_debris.remove_at(i)
			return {"kite": d["kite"], "line": d["line"] if is_instance_valid(d["line"]) else null}
	return {}


## The loose end of a cut line falls from the hand (the flyer runs off to chase the kite).
func drop_hand_piece() -> void:
	for d in _debris:
		var piece: KiteLine = d["line"] if is_instance_valid(d["line"]) else null
		if piece and piece.pin_start and not is_instance_valid(d["kite"]):
			piece.pin_start = false


## A recovered kite back in the hand (a chase): carried at the side with no line, like the
## kite on the walk, until ground_kite() puts it down for the launch.
func receive_kite(k: Kite) -> void:
	if puppet or not is_instance_valid(k):
		return
	remove_kite()
	kite = k
	k.recover()
	k.set_held(true)
	kite_state = KiteState.CARRIED
	line_length = 0.0
	_begin_blend()


## Remove all cut-away debris at once (used on restart).
func clear_debris() -> void:
	for d in _debris:
		_free_debris(d)
	_debris.clear()


func _physics_process(delta: float) -> void:
	_update_debris(delta)
	if is_instance_valid(kite):
		# A kite lying on the ground lays its tail along the floor; lifted, the tail hangs.
		var lying := 1.0 if kite_state == KiteState.GROUNDED else (
			1.0 - _lift if kite_state == KiteState.HELD else 0.0)
		kite.lie_flat(lying)
	if puppet:
		_puppet_step(delta)
		return
	var live := controls_enabled and not packing
	var in_pull := live and pull
	var in_reel := live and reel
	var in_steer := clampf(steer, -1.0, 1.0) if live else 0.0
	if packing:
		# Keep the nose up from the final whistle on, so a kite caught diving
		# doesn't fly into the ground while nobody steers it.
		in_steer = _nose_up_steer()
		_pack_wait -= delta
		if _pack_wait <= 0.0:
			# Bring it in: wind the line.
			in_reel = true
	elif landing_aid and in_reel and absf(in_steer) < 0.15:
		in_steer = _nose_up_steer(launch_settings.landing_aid_damping)
	var pressed := in_pull and not _prev_pull
	var released := _prev_pull and not in_pull
	_prev_pull = in_pull
	if _helper_pending:
		_helper_pending = false
		_call_helper()
	if _touch_pending:
		_touch_pending = false
		_handle_touch(_touch_speed, _touch_normal)
	if _helper_idle:
		_helper_idle_step(delta)

	match kite_state:
		KiteState.GROUNDED:
			_ground_step(delta, pressed, in_reel)
		KiteState.HELD:
			_held_step(delta, in_pull, pressed, released)
		KiteState.HELPER:
			_helper_step(delta, pressed, in_reel)
		KiteState.FLYING:
			_flying_step(delta, in_pull, pressed, in_reel, in_steer)
		KiteState.CARRIED:
			tension = 0.0
			line_rate = 0.0
			reel_speed = 0.0
			_place_kite(_carry_pose(), delta)
		_:
			tension = 0.0
			line_rate = 0.0
			reel_speed = 0.0
			if kite_state == KiteState.NONE and packing and _pack_wait <= 0.0:
				_finish_pack()
	if kite_state != KiteState.FLYING:
		warning = Warning.NONE
	_update_kite_size(delta)
	_update_line(delta)
	_spin_spool(delta)


## Drawn near its real size close to the flyer, bigger (readable) further out.
func _update_kite_size(delta: float) -> void:
	if not has_kite():
		return
	var grow := 0.0
	if kite_state == KiteState.FLYING:
		grow = smoothstep(kite_settings.near_scale_distance, kite_settings.far_scale_distance,
			kite.global_position.distance_to(hand_position()))
	kite.visual_boost = move_toward(kite.visual_boost, grow, delta / kite_settings.visual_grow_time)


func _spin_spool(delta: float) -> void:
	if absf(line_rate) > 0.01:
		spool.rotate_object_local(Vector3.UP, line_rate * delta / SPOOL_RADIUS)


# --- Online puppet --------------------------------------------------------------

## Online (a puppet): show this flyer as the friend's PC last reported it. Called by the
## NetPuppet every physics frame, before this flyer's own step. `s` is a decoded STATE
## (NetSnapshot): "state", "life", the input flags, "line_length", "line_rate", "tension",
## "health", "lift", "shrink", "has_line", "helper", "helper_pos", "helper_yaw". `pose` is the kite's
## (played back) transform. A new "life" is a new kite.
func mirror(s: Dictionary, pose: Transform3D) -> void:
	var was := kite_state
	var state := int(s["state"]) as KiteState
	var wants_kite := state != KiteState.NONE and state != KiteState.PACKED
	if wants_kite and (not has_kite() or int(s["life"]) != kite_life):
		_spawn_kite()
		kite_life = int(s["life"])
		kite.set_held(true)
		kite.global_transform = pose
	elif not wants_kite and has_kite():
		remove_kite()
	kite_state = state
	pull = bool(s["pull"])
	reel = bool(s["reel"])
	steer = float(s["steer"])
	ratchet_engaged = bool(s["ratchet"])
	packing = bool(s["packing"])
	controls_enabled = bool(s["controls"])
	_launching = bool(s["launching"])
	line_length = float(s["line_length"])
	line_rate = float(s["line_rate"])
	tension = float(s["tension"])
	_lift = float(s["lift"])
	if has_kite():
		kite.move_to(pose)
		kite.pack_shrink = float(s["shrink"])
		kite.nosedive = bool(s["nosedive"])
	if bool(s["has_line"]) and has_kite() and not is_instance_valid(line):
		_make_line()
	elif not bool(s["has_line"]) and is_instance_valid(line):
		line.queue_free()
		line = null
	if is_instance_valid(line) and line.is_fighting():
		line.health = float(s["health"])
	helper.visible = bool(s["helper"])
	if helper.visible:
		helper.global_transform = NetSnapshot.helper_transform(s)
	if state == KiteState.PACKED and was != KiteState.PACKED:
		kite_packed.emit(self)


## Online (a puppet): the friend has gone, so their kite is put away here at once.
func puppet_pack() -> void:
	if kite_state == KiteState.PACKED:
		return
	remove_kite()
	kite_state = KiteState.PACKED
	line_length = 0.0
	helper.visible = false
	kite_packed.emit(self)


## Online (a puppet): the friend's kite crashed (dust where it is now, the crash signal).
## A nosedive's handling penalty is the friend's own, kept on their PC.
func puppet_crash() -> void:
	if not has_kite():
		return
	_spawn_dust(kite.global_position)
	kite_crashed.emit(self)


func _puppet_step(delta: float) -> void:
	_update_kite_size(delta)
	_update_line(delta)
	if is_instance_valid(line) and line.is_fighting() and not puppet_line_targets.is_empty():
		line.pull_toward(puppet_line_targets, 1.0 - exp(-puppet_line_follow * delta))
	_spin_spool(delta)


# --- Ground, hands and helper ---------------------------------------------------

func _ground_step(delta: float, pressed: bool, in_reel: bool) -> void:
	var ls := launch_settings
	tension = 0.0
	reel_speed = 0.0
	var previous := line_length
	if _standing >= 0.0:
		# Standing up into the wind; a tug lifts it when it's upright.
		_standing += delta / ls.stand_up_time
		_place_kite(_stand_pose(), delta)
		if _standing >= 1.0:
			_standing = -1.0
			_release(true)
		return
	var near := _flat_distance(_rest_point, global_position) <= ls.pickup_reach
	if packing and near:
		_begin_held(true)
		return
	if pressed and near:
		_begin_held(false)
		return
	if pressed and not in_reel:
		_standing = 0.0
		_begin_blend()
		_place_kite(_stand_pose(), delta)
		return
	if in_reel and not near:
		_rest_point = _move_along_floor(_rest_point, _ground_spot(), ls.haul_speed * handling, delta)
	# A kite put down from the walk grows back to its full size.
	kite.pack_shrink = move_toward(kite.pack_shrink, 1.0, delta / ls.pose_blend_time)
	_place_kite(_lying_pose(), delta)
	if not is_instance_valid(line):
		line_rate = 0.0  # no line tied yet (the gear check)
		return
	line_length = hand_position().distance_to(kite.bridle_position()) + ls.ground_line_slack
	line_rate = (line_length - previous) / delta


func _held_step(delta: float, in_pull: bool, pressed: bool, released: bool) -> void:
	var ls := launch_settings
	tension = 0.0
	reel_speed = 0.0
	var previous := line_length
	var slack := ls.ground_line_slack
	if packing:
		if _pack_wait <= 0.0:
			# Wind the last of the line and stow the kite at the hand.
			_pack_progress = minf(_pack_progress + delta / ls.pack_time, 1.0)
			var t := smoothstep(0.0, 1.0, _pack_progress)
			var chest := _lift_pose(1.0)
			_lift = 1.0
			_place_kite(chest.interpolate_with(Transform3D(chest.basis, hand_position()), t), delta)
			kite.pack_shrink = 1.0 - t
			slack *= 1.0 - t
			if _pack_progress >= 1.0:
				_finish_pack()
				return
		else:
			_place_kite(_lift_pose(_lift), delta)
	elif _caught:
		if pressed:
			_caught = false  # take it back up to launch again
		else:
			_lift = move_toward(_lift, 0.0, delta / ls.lift_time)
			if _lift <= 0.0:
				_put_down()
				return
		_place_kite(_lift_pose(_lift), delta)
	else:
		if released:
			_release(false)
			return
		_lift = move_toward(_lift, 1.0 if in_pull else 0.0, delta / ls.lift_time)
		if _lift <= 0.0 and not in_pull:
			_put_down()
			return
		_place_kite(_lift_pose(_lift), delta)
	line_length = hand_position().distance_to(kite.bridle_position()) + slack
	line_rate = (line_length - previous) / delta


func _helper_step(delta: float, pressed: bool, in_reel: bool) -> void:
	var ls := launch_settings
	tension = 0.0
	reel_speed = 0.0
	var previous := line_length
	if in_reel or packing:
		_helper_home = true
	if _helper_fetch:
		# Walking over to the kite first; it stays where it lies.
		if _helper_home:
			_helper_fetch = false
			kite_state = KiteState.GROUNDED
			_send_helper_back()
			return
		if _flat_distance(_helper_point, _rest_point) > 0.05:
			var from := _helper_point
			_helper_point = _move_along_floor(_helper_point, _rest_point, ls.helper_walk_speed, delta)
			_place_helper(_helper_point - from)
			line_rate = 0.0
			return
		_helper_fetch = false
		_begin_blend()
	var goal := _ground_spot() if _helper_home else _helper_goal
	if _flat_distance(_helper_point, goal) > 0.05:
		_helper_point = _move_along_floor(_helper_point, goal, ls.helper_walk_speed, delta)
	elif _helper_home:
		# Back at the flyer: hand the kite over (or put it down).
		_send_helper_back()
		if packing:
			_begin_held(true)
		else:
			_rest_point = _helper_point
			_put_down()
		return
	elif pressed:
		_send_helper_back()
		_release(true)
		return
	_place_kite(_helper_pose(), delta)
	_place_helper()
	line_length = hand_position().distance_to(kite.bridle_position()) + ls.ground_line_slack
	line_rate = (line_length - previous) / delta


func _call_helper() -> void:
	if kite_state != KiteState.GROUNDED or _standing >= 0.0 or not has_kite():
		return
	kite_state = KiteState.HELPER
	_helper_home = false
	_helper_goal = _helper_spot()
	_helper_idle = false
	# Already out (standing by): walk over to the kite. Otherwise start at it.
	_helper_fetch = helper.visible and _flat_distance(_helper_point, _rest_point) > 0.05
	if not _helper_fetch:
		_helper_point = _rest_point
		_begin_blend()
	_place_helper()


## The helper lets go of the kite: they walk back and stand beside the flyer.
func _send_helper_back() -> void:
	_helper_idle = true
	_helper_rest = _helper_stand_spot()


## Walk to the stand spot beside the flyer; there, watch the kite.
func _helper_idle_step(delta: float) -> void:
	if not helper.visible:
		_helper_idle = false
		return
	var from := _helper_point
	if _flat_distance(_helper_point, _helper_rest) > 0.05:
		_helper_point = _move_along_floor(_helper_point, _helper_rest, launch_settings.helper_walk_speed, delta)
		_place_helper(_helper_point - from)
		return
	var look := (kite.global_position - _helper_point) if has_kite() else _downwind()
	_place_helper(look)


## Where the helper stands while not holding the kite: beside the flyer (on the
## side away from the other flyer), else the other side, else just behind.
func _helper_stand_spot() -> Vector3:
	var down := _downwind()
	var right := down.cross(Vector3.UP).normalized()
	var d := launch_settings.helper_stand_distance
	var feet := global_position
	var space := get_world_3d().direct_space_state
	for dir: Vector3 in [right * _helper_side, -right * _helper_side, -down]:
		var p := feet + dir * d
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, 1))
		if floor_hit.is_empty() or absf((floor_hit["position"] as Vector3).y - feet.y) > 0.3:
			continue
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			feet + Vector3.UP * 0.5, p + Vector3.UP * 0.5, 1))
		if wall.is_empty():
			return Vector3(p.x, (floor_hit["position"] as Vector3).y, p.z)
	return feet + right * _helper_side * d


## Pick the kite up (or catch it from the air) into the flyer's hands.
func _begin_held(caught: bool) -> void:
	kite.set_held(true)
	kite.nosedive = false
	kite.lift_scale = 1.0
	kite.trim_boost_deg = 0.0
	kite_state = KiteState.HELD
	_caught = caught
	_lift = 1.0 if caught else 0.0
	if caught:
		_rest_point = _ground_spot()
		_rest_nose = _downwind()
	_launching = false
	_tug_left = 0.0
	_depower = 0.0
	_pack_progress = 0.0
	hook_active = false
	_begin_blend()


## Lay the kite down where it is (from the hands or the helper).
func _put_down() -> void:
	kite_state = KiteState.GROUNDED
	_caught = false
	_lift = 0.0
	_begin_blend()


## Let go: the kite flies from here. A tug pulls the line taut and hard for a moment.
func _release(tug: bool) -> void:
	kite.set_held(false, _held_velocity.limit_length(3.0))
	kite_state = KiteState.FLYING
	_launching = true
	_caught = false
	# Let go on a taut line, so the wind fills the sail against it straight away.
	var path := hand_position().distance_to(kite.bridle_position())
	line_length = path
	_prev_path = path
	_tug_left = launch_settings.tug_time if tug else 0.0
	_slack_time = 0.0
	_drop = 0.0
	_depower = 0.0
	_over_speed_time = 0.0
	kite_launched.emit(self)


## The kite came down softly: it lies where it touched.
func _land() -> void:
	var p := kite.global_position
	_rest_point = Vector3(p.x, _floor_y(p, p.y - LIE_HEIGHT), p.z)
	var n := kite.nose_direction()
	_rest_nose = Vector3(n.x, 0.0, n.z)
	if _rest_nose.length_squared() < 0.04:
		_rest_nose = p - global_position
	kite.set_held(true)
	kite.nosedive = false
	kite.lift_scale = 1.0
	kite.trim_boost_deg = 0.0
	kite_state = KiteState.GROUNDED
	_reset_flight()
	_begin_blend()
	kite_landed.emit(self)


func _finish_pack() -> void:
	remove_kite()
	kite_state = KiteState.PACKED
	line_length = 0.0
	kite_packed.emit(self)


# --- Flying ---------------------------------------------------------------------

func _flying_step(delta: float, in_pull: bool, pressed: bool, in_reel: bool, in_steer: float) -> void:
	var s := line_settings
	var ls := launch_settings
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

	# Reel. Reel key: wind in gently (ramping up), bridle eased off; with pull as
	# well it cranks faster. Pull alone: reel in at pull speed. Released: the spool
	# lets out just enough line to hold the payout tension.
	var previous_length := line_length
	if in_reel:
		if packing:
			reel_speed = ls.auto_reel_speed
		elif reel_speed <= 0.0:
			reel_speed = ls.reel_start_speed
		else:
			reel_speed = minf(reel_speed + ls.reel_accel * delta, ls.reel_max_speed)
	else:
		reel_speed = 0.0
	var crank := reel_speed + (s.pull_speed if in_reel and in_pull else 0.0)
	_depower = move_toward(_depower, 1.0 if in_reel else 0.0, delta / ls.depower_time)
	if in_reel:
		line_length = maxf(line_length - crank * handling * delta, REEL_MIN_LENGTH)
	elif in_pull:
		# The fight reel stops at min_length (a young kite on less keeps what it has).
		line_length = maxf(line_length - s.pull_speed * handling * delta, minf(s.min_length, previous_length))
	else:
		var young := line_length < ls.min_climb_line
		var payout_t := ls.launch_payout_tension if young else s.payout_tension
		var spring_t := s.stiffness * (path - line_length) + s.damping * path_rate
		var run := 0.0
		if spring_t > payout_t:
			var wanted := path - payout_t / s.stiffness
			run = clampf(wanted - line_length, 0.0, s.payout_max_speed * delta)
		# A young kite that has risen into the window takes line steadily.
		var rise := (kite_pos.y - hand_pos.y) / maxf(path, 0.01)
		if (young or _launching) and spring_t > ls.drop_tension_threshold and rise > sin(deg_to_rad(ls.launch_hover_elevation_deg * 0.5)):
			run = maxf(run, ls.launch_payout_speed * delta)
		if ratchet_engaged:
			run = 0.0
		line_length += run
	line_length = minf(line_length, s.max_length)

	# Tension: spring-damper on stretch. Lines only pull, never push.
	var stretch := path - line_length
	var t := 0.0
	if stretch > 0.0:
		t = maxf(s.stiffness * stretch + s.damping * path_rate, 0.0)
	# The hand (or the reel's light clutch) can only hold so much: above it the line slips.
	# A locked ratchet doesn't slip: the line just takes the strain (up to its own limit).
	var limit := s.hand_max_tension
	if in_reel and not in_pull:
		limit = ls.auto_reel_max_tension if packing else ls.reel_max_tension
	if ratchet_engaged:
		t = minf(t, s.hand_max_tension * s.ratchet_strain_factor)
	elif t > limit:
		line_length = minf(line_length + (t - limit) / s.stiffness, s.max_length)
		t = limit
	# A tug: a sharp pull on the line that helps a young kite climb.
	if pressed and _launching and not in_reel and line_length >= ls.tug_min_line:
		_tug_left = ls.tug_time
	var tug := 0.0
	if _tug_left > 0.0:
		tug = ls.tug_strength * _tug_left / ls.tug_time
		_tug_left -= delta
	tension = t + tug
	line_rate = (line_length - previous_length) / delta

	# Cranking too fast tips a depowered kite into a nosedive.
	if in_reel and crank > ls.nosedive_reel_speed and not kite.nosedive:
		_over_speed_time += delta
		if _over_speed_time >= ls.nosedive_time:
			kite.nosedive = true
			nosedive_started.emit(self)
	else:
		_over_speed_time = 0.0

	# Lift: weak in weak wind or on a short line; fades on a slack line; eased off
	# while reeling in to land.
	var air := Wind.sample_at(kite.global_position)
	var wind_speed := Vector2(air.x, air.z).length()
	var need := ls.min_launch_wind + kite_settings.launch_wind_offset
	_wind_ok = smoothstep(need, need + ls.launch_wind_band, wind_speed)
	var line_ok := smoothstep(ls.min_climb_line - ls.climb_line_band, ls.min_climb_line, line_length)
	var launch_factor := lerpf(ls.weak_wind_lift, 1.0, _wind_ok) * lerpf(ls.short_line_lift, 1.0, line_ok)
	if not in_pull and tension < ls.drop_tension_threshold:
		_slack_time += delta
	else:
		_slack_time = 0.0
	_drop = move_toward(_drop, 1.0 if _slack_time > ls.drop_delay else 0.0, delta / ls.drop_fade_time)
	kite.lift_scale = launch_factor * lerpf(1.0, ls.drop_lift, _drop) * lerpf(1.0, ls.landing_lift, _depower)
	# A kite on a short line hovers low in the window while it takes line: the
	# launch trim lifts it toward the hover elevation and no higher. While landing,
	# the eased bridle holds it on the landing glide path instead.
	var height := kite.global_position.y - hand_pos.y
	var elev := rad_to_deg(asin(clampf(height / maxf(kite.global_position.distance_to(hand_pos), 0.01), -1.0, 1.0)))
	var hover := ls.launch_hover_elevation_deg
	var launch_trim := ls.launch_trim_deg * (1.0 - line_ok) * smoothstep(hover + 10.0, hover - 10.0, elev)
	var glide_trim := clampf((ls.landing_elevation_deg - elev) * ls.landing_trim_gain,
		-kite_settings.trim_angle_deg, ls.launch_trim_deg)
	kite.trim_boost_deg = lerpf(launch_trim, glide_trim, _depower)

	kite.set_tether(pull_dir, tension, hand_pos)
	kite.steer_input = in_steer
	kite.pulling = in_pull
	kite.handling = handling
	if _launching and height > ls.tug_max_height:
		_launching = false

	# Resting on a floor, bumping along on its line: it has landed. A young kite
	# hanging still under the hand (no wind to lift it) is put down.
	var speed := kite.linear_velocity.length()
	if not kite.nosedive and kite.floor_contact_time > ls.settle_time and speed < ls.touchdown_speed:
		_land()
		return
	if _launching and elev < -15.0 and speed < 1.0 and kite.global_position.distance_to(hand_pos) < ls.pickup_reach:
		_hang_time += delta
		if _hang_time > ls.hang_settle_time:
			_land()
			return
	else:
		_hang_time = 0.0
	# Reeled right into the hand: catch it.
	if (in_reel and not kite.nosedive and kite.global_position.distance_to(hand_pos) < ls.catch_distance
			and kite.linear_velocity.length() < ls.catch_speed):
		_begin_held(true)
		return
	_update_warning(delta, in_reel, crank)


func _update_warning(delta: float, in_reel: bool, crank: float) -> void:
	var ls := launch_settings
	_vy = lerpf(_vy, kite.linear_velocity.y, 1.0 - exp(-6.0 * delta))
	var nose_y := kite.nose_direction().y
	var w := Warning.NONE
	# The automatic pack-up flies the kite and winds in on its own (the controls are locked):
	# nothing to warn about, and "pull to climb" would be advice nobody can take.
	if packing:
		w = Warning.NONE
	elif in_reel and crank > ls.nosedive_reel_speed * ls.reel_warn_fraction:
		w = Warning.REEL_TOO_FAST
	elif kite.nosedive or (_vy < -ls.dive_warn_speed and nose_y < -0.2):
		w = Warning.DIVING
	elif _vy < -ls.sink_warn_speed and nose_y > 0.3:
		w = Warning.SINKING
	elif _wind_ok < 0.5:
		w = Warning.WEAK_WIND
	if w != _warn_candidate:
		_warn_candidate = w
		_warn_time = 0.0
	_warn_time += delta
	if _warn_time >= ls.warn_delay or w == Warning.REEL_TOO_FAST:
		warning = _warn_candidate


## Steering that keeps the nose up (used while packing up and by the landing aid). `damping`
## (seconds) eases off as the nose swings back, so it doesn't overshoot from side to side.
func _nose_up_steer(damping := 0.0) -> float:
	if not has_kite_in_air():
		return 0.0
	var face := kite.face_direction()
	var up := Vector3.UP - face * face.dot(Vector3.UP)
	if up.length_squared() < 1e-4:
		return 0.0
	var ang := kite.nose_direction().signed_angle_to(up.normalized(), face)
	ang -= kite.angular_velocity.dot(face) * damping
	return clampf(-ang * 2.0, -1.0, 1.0)


func _handle_touch(speed: float, normal: Vector3) -> void:
	if kite_state != KiteState.FLYING or not has_kite():
		return
	var ls := launch_settings
	var floor_like := absf(normal.y) > 0.6
	if kite.nosedive or (floor_like and speed > ls.crash_speed):
		kite.report_crash()
	elif floor_like and speed <= ls.touchdown_speed:
		_land()


func _on_kite_touched(k: Kite, speed: float, normal: Vector3) -> void:
	if k == kite:
		_touch_pending = true
		_touch_speed = speed
		_touch_normal = normal


func _on_kite_crashed(k: Kite) -> void:
	if k != kite or kite_state != KiteState.FLYING:
		return
	# Resting slowly on a floor is a landing, not a crash. While packing up, so is
	# resting slowly against anything else (a wall): it's down, so haul it in.
	if (not k.nosedive and k.linear_velocity.length() < launch_settings.touchdown_speed
			and (absf(k.contact_normal.y) > 0.6 or packing)):
		_land()
		return
	var was_nosedive := k.nosedive
	k.nosedive = false
	_spawn_dust(k.global_position)
	kite_crashed.emit(self)
	if was_nosedive:
		nosedive_crashed.emit(self)
	if packing and kite == k:
		_land()  # it's down anyway: haul it in and pack up


# --- Line, poses, helpers -------------------------------------------------------

func _update_line(delta: float) -> void:
	if not is_instance_valid(line) or not has_kite():
		return
	line.set_total_length(line_length)
	line.start_anchor = hand_position()
	line.end_anchor = kite.bridle_position()
	line.floor_center = global_position
	line.floor_radius = line_settings.standing_floor_radius
	line.simulate(delta)


func _spawn_kite() -> void:
	remove_kite()
	kite_life += 1
	kite = KITE_SCENE.instantiate() as Kite
	kite.settings = kite_settings
	kite.body_color = kite_body_color
	kite.top_color = kite_top_color
	kite.tail_color = kite_tail_color
	kite.outline_color = kite_outline_color
	kite.look = kite_look()
	tail = flight_tail()
	kite.tail = tail
	kite.tail_settings = tail_settings
	kite.handling = handling
	kite.top_level = true
	add_child(kite)
	kite.crashed.connect(_on_kite_crashed)
	kite.touched.connect(_on_kite_touched)


## How this flyer's kite is drawn: the kite's model, colourway and frame, in the colours the
## match gave this flyer.
func kite_look() -> KiteModel.Look:
	var look := KiteModel.look_of(kite_type, kite_second) if kite_type else KiteModel.Look.new()
	look.body = kite_body_color
	look.top = kite_top_color
	look.tail = kite_tail_color
	look.outline = kite_outline_color
	return look


static var _classic_rules: KiteType

## The tail for the next kite: one tied on by hand, else the kite's own choice (picked in the
## workshop, its own tail, or the one that suits today's wind).
func flight_tail() -> KiteTail:
	var rules := kite_type
	if rules == null:
		if _classic_rules == null:
			_classic_rules = KiteType.new()  # its default tail ranges are the Classic's
		rules = _classic_rules
	if tail_override:
		return rules.fit_tail(tail_override)
	return rules.flight_tail(tail_need(), tail_settings)


## Ties a tail on by hand (null: back to the kite's own choice), on the kite in use too.
func set_tail_override(t: KiteTail) -> void:
	tail_override = t
	tail = flight_tail()
	if is_instance_valid(kite):
		kite.set_tail(tail)


## What today's wind asks of the tail, 0-1 (TailSettings.need_for).
func tail_need() -> float:
	var speed := Wind.current.base_speed() if Wind.current and Wind.current.settings else 6.5
	return tail_settings.need_for(speed)


## Whether the tail in use suits the wind (TailSettings.Verdict).
func tail_verdict() -> TailSettings.Verdict:
	var t := tail if tail else flight_tail()
	return tail_settings.verdict(t.strength(tail_settings), tail_need())


## The short message after the launch about the tail and the wind.
func tail_message() -> String:
	return tail_settings.text_for(tail_verdict())


func _make_line() -> void:
	line = KiteLine.new()
	line.name = "Line"
	add_child(line)
	line.setup(line_settings, line_color, hand_position(), kite.bridle_position(), line_length)


func _reset_flight() -> void:
	tension = 0.0
	line_rate = 0.0
	reel_speed = 0.0
	hook_active = false
	_launching = false
	_caught = false
	_standing = -1.0
	_tug_left = 0.0
	_slack_time = 0.0
	_drop = 0.0
	_depower = 0.0
	_hang_time = 0.0
	_over_speed_time = 0.0
	_touch_pending = false
	warning = Warning.NONE
	_warn_candidate = Warning.NONE
	_warn_time = 0.0


## Move a held kite toward `target`, blending smoothly from where it was.
func _place_kite(target: Transform3D, delta: float) -> void:
	var x := target
	if _pose_blend < 1.0:
		_pose_blend = minf(_pose_blend + delta / launch_settings.pose_blend_time, 1.0)
		x = _pose_from.interpolate_with(target, smoothstep(0.0, 1.0, _pose_blend))
	_held_velocity = (x.origin - kite.global_position) / delta
	kite.move_to(x)


func _begin_blend() -> void:
	_pose_from = kite.global_transform
	_pose_blend = 0.0


func _downwind() -> Vector3:
	return Wind.current.mean_direction() if Wind.current else -global_basis.z


## Where a fresh kite lies: in front of the feet, downwind.
func _ground_spot() -> Vector3:
	return global_position + _downwind() * launch_settings.ground_distance


## Lying on its back, nose pointing along _rest_nose.
func _lying_pose() -> Transform3D:
	var nose := Vector3(_rest_nose.x, 0.0, _rest_nose.z)
	if nose.length_squared() < 1e-4:
		nose = _downwind()
	nose = nose.normalized()
	return Transform3D(Basis(nose.cross(Vector3.UP), nose, Vector3.UP), _rest_point + Vector3.UP * LIE_HEIGHT)


## In the flyer's hands, from lying on the ground (0) to up at chest height (1).
func _lift_pose(t: float) -> Transform3D:
	var down := _downwind()
	var ls := launch_settings
	var chest := Transform3D(_kite_basis(-down),
		global_position + down * ls.hold_distance + Vector3.UP * ls.chest_height)
	return _lying_pose().interpolate_with(chest, smoothstep(0.0, 1.0, t))


## Carried at the flyer's side by the spine, nose up, the sail facing out; the right fist
## (launch_settings.carry_hand) holds the spine below the middle, where the CharacterModel
## puts it.
func _carry_pose() -> Transform3D:
	var ls := launch_settings
	var frame := global_transform.orthonormalized()
	var turn := deg_to_rad(ls.carry_turn_deg)
	var lean := deg_to_rad(ls.carry_lean_deg)
	var face := frame.basis * Vector3(cos(turn), 0.0, -sin(turn))
	var nose := frame.basis * Vector3(0.0, cos(lean), -sin(lean))
	nose = (nose - face * nose.dot(face)).normalized()
	var drawn := kite_settings.near_visual_scale * ls.carry_scale
	var spine := frame * ls.carry_hand + face * CARRY_GRIP_DEPTH
	return Transform3D(Basis(nose.cross(face), nose, face),
		spine - nose * (CARRY_GRIP * kite_settings.height * drawn))


## Stood up on its tail where it lies, face to the flyer, ready for a tug.
func _stand_pose() -> Transform3D:
	var to_flyer := global_position - _rest_point
	to_flyer.y = 0.0
	var face := to_flyer.normalized() if to_flyer.length_squared() > 0.01 else -_downwind()
	return Transform3D(_kite_basis(face), _rest_point + Vector3.UP * (kite_settings.height * 0.5 + 0.15))


func _helper_pose() -> Transform3D:
	return Transform3D(_kite_basis(_helper_facing()), _helper_point + Vector3.UP * launch_settings.helper_hold_height)


func _helper_facing() -> Vector3:
	var to_flyer := global_position - _helper_point
	to_flyer.y = 0.0
	return to_flyer.normalized() if to_flyer.length_squared() > 0.01 else -_downwind()


## Show the helper with their front toward `look` (flat); by default toward the flyer.
func _place_helper(look := Vector3.ZERO) -> void:
	look.y = 0.0
	var face := look.normalized() if look.length_squared() > 1e-6 else _helper_facing()
	helper.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), _helper_point - face * 0.35)
	helper.visible = true


## The furthest point downwind (up to helper_distance) on the floor the flyer
## stands on, stopping at an edge or a wall.
func _helper_spot() -> Vector3:
	var ls := launch_settings
	var down := _downwind()
	var feet := global_position
	var best := feet + down * minf(ls.ground_distance, ls.helper_distance)
	var space := get_world_3d().direct_space_state
	var d := ls.ground_distance
	while d <= ls.helper_distance + 0.01:
		var p := feet + down * d
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, 1))
		if floor_hit.is_empty() or absf((floor_hit["position"] as Vector3).y - feet.y) > 0.3:
			break
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			best + Vector3.UP * 0.5, p + Vector3.UP * 0.5, 1))
		if not wall.is_empty():
			break
		best = Vector3(p.x, (floor_hit["position"] as Vector3).y, p.z)
		d += 0.5
	return best


## One step of moving along the floor toward `goal` (horizontally) at `speed`:
## climbs walls and steps in its way, settles down onto lower floors.
func _move_along_floor(p: Vector3, goal: Vector3, speed: float, delta: float) -> Vector3:
	var flat := goal - p
	flat.y = 0.0
	if flat.length() < 0.01:
		return p
	var dir := flat.normalized()
	var step := minf(speed * delta, flat.length())
	var climb := launch_settings.haul_climb_speed * delta
	var space := get_world_3d().direct_space_state
	var probe := p + Vector3.UP * 0.25
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe + dir * (step + 0.3), 1))
	if not wall.is_empty():
		return p + Vector3.UP * climb
	var next := p + dir * step
	var floor_level := _floor_y(next, next.y)
	next.y = floor_level if floor_level >= next.y else maxf(next.y - climb, floor_level)
	return next


## Height of the floor under `p` (searching down from a little above it), or `fallback`.
func _floor_y(p: Vector3, fallback: float) -> float:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 80.0, 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() else fallback


func _spawn_dust(pos: Vector3) -> void:
	var puff := DustPuff.new()
	puff.color = crash_dust_color
	add_child(puff)
	puff.global_position = pos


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
			piece.floor_center = global_position
			piece.floor_radius = line_settings.standing_floor_radius
			piece.simulate(delta)
		if float(d["time"]) > limit:
			_free_debris(d)
			_debris.remove_at(i)


func _free_debris(d: Dictionary) -> void:
	for key in ["kite", "line"]:
		if is_instance_valid(d[key]):
			(d[key] as Node).queue_free()


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Basis with the sail's front face pointing along `face` and the nose as close to up as possible.
static func _kite_basis(face: Vector3) -> Basis:
	var z := face.normalized()
	var y := (Vector3.UP - z * Vector3.UP.dot(z)).normalized()
	return Basis(y.cross(z), y, z)
