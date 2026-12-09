@tool
class_name CharacterModel
extends Node3D
## A rigged character (assets/characters/*.gltf) drawn with light toon shading
## and a soft dark outline. It only reads game state and never drives it:
##   FLYER      a child of a Flyer: holds the line in the right hand (IK onto the
##              Flyer's Hand marker, where the line is attached), the spool in the
##              left; lifts and launches the kite, pulls, cheers or sulks.
##   HELPER     a child of a Flyer's Helper: walks, carries and holds up the kite.
##   SPECTATOR  anywhere under a Match: idles, cheers the player's cuts.

enum Role { FLYER, HELPER, SPECTATOR }

const TOON_SHADER := preload("res://src/characters/toon.gdshader")
const OUTLINE_SHADER := preload("res://src/characters/outline.gdshader")
const LOOPING := ["idle", "walk", "run", "pull", "hold_line", "hold_kite", "hold_high", "cheer", "sad"]
## Kite grip points in the kite mesh's own units (x across, y up the spine).
const KITE_GRIPS := [Vector3(0.17, -0.12, 0.0), Vector3(-0.17, -0.12, 0.0)]

## The character model (a glTF scene with a Skeleton3D and an AnimationPlayer).
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
@export var role: Role = Role.FLYER

@export_group("Look")
@export var outline_color := Color("3b3036")
## Outline width up close, m (it grows a little with distance).
@export_range(0.0, 0.05, 0.0005) var outline_width := 0.006
## Colour of the spool and of the thread from the spool to the line hand.
@export var spool_color := Color("8a5a3c")
@export var thread_color := Color("efe6d6")

@export_group("Motion")
## Speed the walk animation is made for, m/s (the walk plays faster or slower to match).
@export_range(0.3, 3.0, 0.05) var walk_speed := 1.2
## Above this speed the run animation plays, m/s.
@export_range(1.0, 6.0, 0.05) var run_threshold := 2.4
## Cross-fade between animations, s.
@export_range(0.0, 1.0, 0.01) var blend_time := 0.25
## How long a cheer or a sulk lasts after a cut, s.
@export_range(0.5, 10.0, 0.1) var reaction_time := 3.0
## How quickly the hands move onto (or off) the line and the kite, per second.
@export_range(0.5, 20.0, 0.1) var hand_blend_rate := 6.0

static var _toon_cache: Dictionary = {}

var _model: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _ik: Array[ArmIK] = []
var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []
var _aims: Array[Marker3D] = []
var _spool: Node3D
var _spool_drum: Node3D
var _thread: MeshInstance3D
var _flyer: Flyer
var _match: Match
var _current := ""
var _mood := ""
var _mood_time := 0.0
var _last_state := -1
var _launch_time := 0.0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _spin := 0.0


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	match role:
		Role.FLYER:
			_flyer = get_parent() as Flyer
		Role.HELPER:
			_flyer = get_parent().get_parent() as Flyer if get_parent() else null
	var n := get_parent()
	while n and not n is Match:
		n = n.get_parent()
	_match = n as Match
	if _match:
		_match.scored.connect(_on_scored)
	if role == Role.FLYER and _flyer:
		# The Flyer readies after its children: hide its plain spool once it has.
		_flyer.ready.connect(func() -> void: _flyer.spool.visible = false, CONNECT_ONE_SHOT)
		_build_spool()
	_last_pos = global_position


## Play an animation by name (cross-faded), if the model has it.
func play(anim_name: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(anim_name):
		return
	_anim.speed_scale = speed
	if anim_name != _current:
		_current = anim_name
		_anim.play(anim_name, blend_time)


func current_animation() -> String:
	return _current


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _model:
		_model.queue_free()
		_model = null
	_ik.clear()
	_targets.clear()
	_poles.clear()
	_aims.clear()
	_current = ""
	if model == null:
		return
	_model = model.instantiate() as Node3D
	add_child(_model, false, Node.INTERNAL_MODE_FRONT)
	_skeleton = _find(_model, "Skeleton3D") as Skeleton3D
	_anim = _find(_model, "AnimationPlayer") as AnimationPlayer
	for mi in _find_all(_model, "MeshInstance3D"):
		_apply_toon(mi as MeshInstance3D)
	if _anim:
		for anim_name in LOOPING:
			if _anim.has_animation(anim_name):
				_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		play("idle")
	if _skeleton:
		for side in ["R", "L"]:
			var target := Marker3D.new()
			var pole := Marker3D.new()
			var aim := Marker3D.new()
			for m in [target, pole, aim]:
				m.top_level = true
				add_child(m, false, Node.INTERNAL_MODE_FRONT)
			var ik := ArmIK.new()
			ik.root_bone = "upper_arm_" + side
			ik.middle_bone = "forearm_" + side
			ik.end_bone = "hand_" + side
			ik.target = target
			ik.pole = pole
			ik.aim = aim
			ik.influence = 0.0
			_skeleton.add_child(ik)  # a normal child: the skeleton only runs those as modifiers
			_ik.append(ik)
			_targets.append(target)
			_poles.append(pole)
			_aims.append(aim)


func _apply_toon(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key := "%s|%s|%.4f" % [src.get_instance_id() if src else 0, outline_color.to_html(), outline_width]
		if not _toon_cache.has(key):
			var toon := ShaderMaterial.new()
			toon.shader = TOON_SHADER
			if src is BaseMaterial3D:
				var base := src as BaseMaterial3D
				toon.set_shader_parameter("albedo_color", base.albedo_color)
				if base.albedo_texture:
					toon.set_shader_parameter("albedo_texture", base.albedo_texture)
					toon.set_shader_parameter("use_texture", true)
			var outline := ShaderMaterial.new()
			outline.shader = OUTLINE_SHADER
			outline.set_shader_parameter("outline_color", outline_color)
			outline.set_shader_parameter("width", outline_width)
			toon.next_pass = outline
			_toon_cache[key] = toon
		mi.set_surface_override_material(i, _toon_cache[key])


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _skeleton == null:
		return
	_mood_time = maxf(_mood_time - delta, 0.0)
	if _mood_time <= 0.0:
		_mood = ""
	var flat := global_position - _last_pos
	flat.y = 0.0
	_speed = lerpf(_speed, flat.length() / maxf(delta, 1e-4), minf(delta * 10.0, 1.0))
	_last_pos = global_position
	var hands := [0.0, 0.0]
	match role:
		Role.FLYER:
			hands = _flyer_step(delta)
		Role.HELPER:
			hands = _helper_step()
		Role.SPECTATOR:
			_spectator_step()
	for i in _ik.size():
		_ik[i].influence = move_toward(_ik[i].influence, hands[i], delta * hand_blend_rate)
		var side := 1.0 if i == 0 else -1.0
		_poles[i].global_position = global_transform * Vector3(0.3 * side, 0.7, 0.6)
		# By default the fists point forward and a little up from the wrist targets.
		if i != 0 or role != Role.FLYER:
			_aims[i].global_position = _targets[i].global_position + global_basis * Vector3(0, 0.3, -1.0)


## Returns the IK weights for the right and left hand.
func _flyer_step(delta: float) -> Array:
	var f := _flyer
	if f == null:
		return [0.0, 0.0]
	var state := f.kite_state
	if _last_state == Flyer.KiteState.HELD and state == Flyer.KiteState.FLYING:
		_launch_time = 0.7
	_last_state = state
	_launch_time = maxf(_launch_time - delta, 0.0)
	var hands := [0.0, 0.0]
	var line_hand := _wrist_target_for(f.hand.global_position, "upper_arm_R")
	match state:
		Flyer.KiteState.FLYING, Flyer.KiteState.GROUNDED, Flyer.KiteState.HELPER:
			play("pull" if (f.pull or f.reel) and state == Flyer.KiteState.FLYING else "hold_line")
			_targets[0].global_position = line_hand
			# The fist points along the line, toward the kite.
			var to_kite := (f.kite_position() - f.hand.global_position).normalized()
			_aims[0].global_position = f.hand.global_position + (to_kite + global_basis * Vector3(0, 0, -0.6)).normalized()
			hands = [1.0, 0.0]
		Flyer.KiteState.HELD:
			play("hold_kite")
			var reach := smoothstep(0.15, 0.9, f.lift_amount())
			if _set_kite_targets(f.kite):
				hands = [reach, reach]
		_:
			play(_rest_animation())
	if _launch_time > 0.0:
		play("launch")
		hands = [0.0, 0.0]
	_update_spool(delta, state)
	return hands


func _helper_step() -> Array:
	var f := _flyer
	if f == null or not f.helper.visible:
		return [0.0, 0.0]
	var carrying := (f.kite_state == Flyer.KiteState.HELPER and is_instance_valid(f.kite)
		and f.kite.global_position.distance_to(global_position + Vector3.UP * 1.5) < 1.2)
	if _speed > run_threshold:
		play("run", _speed / (walk_speed * 2.4))
	elif _speed > 0.25:
		play("walk", clampf(_speed / walk_speed, 0.5, 1.8))
	else:
		play("hold_high" if carrying else "idle")
	if carrying and _set_kite_targets(f.kite):
		return [1.0, 1.0]
	return [0.0, 0.0]


func _spectator_step() -> void:
	play(_rest_animation())


## Idle, or a cheer or sulk after a cut or at the end of the match.
func _rest_animation() -> String:
	if _mood != "":
		return _mood
	if _match and _match.phase == Match.Phase.FINISHED:
		var mine := _flyer if _flyer else _match.player
		if role == Role.SPECTATOR:
			mine = _match.player
		if _match.result == Match.Result.DRAW or mine == null:
			return "idle"
		var won := ((_match.result == Match.Result.PLAYER_WIN and mine == _match.player)
			or (_match.result == Match.Result.RIVAL_WIN and mine == _match.rival))
		return "cheer" if won else "sad"
	return "idle"


func _on_scored(attacker: Flyer, victim: Flyer) -> void:
	var mine := _flyer if role == Role.FLYER else (_match.player if role == Role.SPECTATOR else null)
	if mine == null:
		return
	if victim == mine:
		_mood = "sad"
		_mood_time = reaction_time
	elif attacker == mine:
		_mood = "cheer"
		_mood_time = reaction_time


## Hand targets on the kite's spar. False when there is no kite to hold.
func _set_kite_targets(kite: Kite) -> bool:
	if not is_instance_valid(kite):
		return false
	var visual := kite.get_node_or_null("Visual") as Node3D
	var xf := visual.global_transform if visual else kite.global_transform
	var size := Vector3(kite.settings.width, kite.settings.height, 1.0)
	_targets[0].global_position = xf * (KITE_GRIPS[0] * size)
	_targets[1].global_position = xf * (KITE_GRIPS[1] * size)
	return true


## The wrist goes a hand's width short of the point, so the fist closes on it.
func _wrist_target_for(point: Vector3, shoulder_bone: String) -> Vector3:
	var b := _skeleton.find_bone(shoulder_bone)
	if b < 0:
		return point
	var shoulder := _skeleton.global_transform * _skeleton.get_bone_global_pose(b).origin
	return point - (point - shoulder).normalized() * 0.06


func _build_spool() -> void:
	_spool = Node3D.new()
	_spool.top_level = true
	add_child(_spool, false, Node.INTERNAL_MODE_FRONT)
	_spool_drum = Node3D.new()
	_spool.add_child(_spool_drum)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = spool_color
	wood.roughness = 0.8
	var string_mat := StandardMaterial3D.new()
	string_mat.albedo_color = thread_color
	var parts := [
		[0.045, 0.1, string_mat, 0.0],  # thread wound on the drum
		[0.062, 0.012, wood, 0.055],  # end discs
		[0.062, 0.012, wood, -0.055],
		[0.011, 0.26, wood, 0.0],  # handle through the middle
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = p[0]
		cyl.bottom_radius = p[0]
		cyl.height = p[1]
		cyl.radial_segments = 12
		cyl.rings = 1
		cyl.material = p[2]
		mi.mesh = cyl
		mi.position = Vector3(0, p[3], 0)
		_spool_drum.add_child(mi)
	_thread = MeshInstance3D.new()
	var line := CylinderMesh.new()
	line.top_radius = 0.0018
	line.bottom_radius = 0.0018
	line.height = 1.0
	line.radial_segments = 4
	line.rings = 1
	var tm := StandardMaterial3D.new()
	tm.albedo_color = thread_color
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.material = tm
	_thread.mesh = line
	_thread.top_level = true
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_thread, false, Node.INTERNAL_MODE_FRONT)


## The spool sits in the left fist, its axle across the body, and turns with the line.
func _update_spool(delta: float, state: int) -> void:
	if _spool == null:
		return
	var w := _skeleton.find_bone("hand_L")
	var tip := _skeleton.find_bone("forearm_L")
	if w < 0 or tip < 0:
		return
	var hand := _skeleton.global_transform * _skeleton.get_bone_global_pose(w)
	var palm := hand.origin + (hand.origin - _skeleton.global_transform * _skeleton.get_bone_global_pose(tip).origin).normalized() * 0.05
	var across := global_basis.x
	_spool.global_transform = Transform3D(Basis(Vector3.UP, across, Vector3.UP.cross(across)), palm)
	_spin += _flyer.line_rate * delta / 0.045
	_spool_drum.rotation = Vector3(0, _spin, 0)
	var has_line := _flyer.has_kite() and state != Flyer.KiteState.HELD
	_thread.visible = has_line
	if has_line:
		var a := palm
		var b := _flyer.hand.global_position
		var d := b - a
		if d.length() > 0.01:
			var y := d.normalized()
			var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
			_thread.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), a + d * 0.5)


static func _find(n: Node, type_name: String) -> Node:
	if n.is_class(type_name):
		return n
	for c in n.get_children():
		var r := _find(c, type_name)
		if r:
			return r
	return null


static func _find_all(n: Node, type_name: String) -> Array[Node]:
	var out: Array[Node] = []
	if n.is_class(type_name):
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_all(c, type_name))
	return out
