@tool
class_name CharacterModel
extends Node3D
## A rigged character (assets/characters/*.gltf) drawn with light toon shading
## and a soft dark outline. It only reads game state and never drives it:
##   FLYER      a child of a Flyer. The left fist holds the spool (latai) the whole
##              match; the right fist pinches the line just above it, so the string
##              runs from the spool, through the right hand, up to the kite. The right
##              hand also lifts the kite for a hand launch, and carries it at the side by
##              its spine on the walk to the spot (walking or jogging with the flyer's
##              speed). Cheers and sulks.
##   HELPER     a child of a Flyer's Helper: walks, carries and holds up the kite.
##   SPECTATOR  anywhere under a Match: idles, cheers the player's cuts.
## Hands: ArmIK (grip mode) closes each fist on its object, HandPose curls the fingers.
## Face: the model's expression shape keys (happy, focused, sad) follow the moment:
## focused at the launch and while the lines are crossed, happy after a cut it made and
## on a win, sad when its kite is cut and on a loss.
## Everything here is drawing only: the line's physics stay pinned to the Flyer's Hand.

enum Role { FLYER, HELPER, SPECTATOR }

const TOON_SHADER := preload("res://src/characters/toon.gdshader")
const OUTLINE_SHADER := preload("res://src/characters/outline.gdshader")
const LOOPING := ["idle", "walk", "run", "pull", "hold_line", "hold_kite", "hold_high", "cheer", "sad", "tease"]
## Expression shape keys built by tools/blender/make_characters.py.
const EXPRESSIONS: Array[StringName] = [&"happy", &"focused", &"sad"]
## Materials of bare skin (by name suffix): they get the skin shading.
const SKIN_SUFFIXES := ["_face", "_skin", "_ear", "_hand"]
const RIGHT := 0
const LEFT := 1
## Where things pass through each closed fist, in the hand bone's axes (Y along the
## hand, Z toward the thumb, the palm on -X for the right hand and +X for the left).
## Geometry of the hands built by tools/blender/make_characters.py.
const LINE_HOLE := Vector3(-0.018, 0.066, 0.0)
const SPOOL_HOLE := Vector3(0.024, 0.068, 0.0)
const FIST_HOLE_LEFT := Vector3(0.018, 0.066, 0.0)
## Half the width of the fist along the line: where the string goes in and comes out.
const FIST_HALF_WIDTH := 0.03
## From the hole through the fist to the back of the fingers: how far off a kite's
## sail the fist holds the spine, so it doesn't poke through the paper.
const FIST_GRIP_DEPTH := 0.035
## Kite grip points in the kite mesh's own units (x across, y up the spine): the
## helper's two hands, and the flyer's right hand on the spine.
const KITE_GRIPS := [Vector3(0.17, -0.12, 0.0), Vector3(-0.17, -0.12, 0.0)]
const SPINE_GRIP := Vector3(0.0, -0.22, 0.0)
## The elbows bend toward these points (character frame: x right, y up, -z forward).
const POLES := [Vector3(0.45, 0.75, 0.35), Vector3(-0.42, 0.7, 0.3)]

## The character model (a glTF scene with a Skeleton3D and an AnimationPlayer).
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
@export var role: Role = Role.FLYER
## A spectator cheers the player's cuts and sulks at their losses by itself. Off when something
## else (a neighbour's Npc) picks its reactions through react().
@export var reacts_to_cuts := true
## Arms and fingers follow objects (two-bone IK and finger poses). Off for people who never
## hold anything (neighbours far off): they cost less each frame.
@export var hands := true
## Casts a shadow (off for people far off: each casts one per cascade).
@export var casts_shadow := true
## Steps the animation this many times a second (0: every frame). People far off move fine
## at a lower rate and cost less.
@export_range(0.0, 60.0, 1.0) var anim_rate := 0.0
## Farther than `far_distance` m from the camera, the whole skeleton (animation, arm IK and
## fingers) steps only `far_rate` times a second: on macOS each skeleton update makes the GPU
## wait, and at that distance 30 steps look the same as 60 (0: always every frame).
@export_range(0.0, 60.0, 1.0) var far_rate := 30.0
@export_range(0.0, 200.0, 0.5) var far_distance := 14.0
## While standing (not walking), show baked still poses instead of the skinned body: the idle
## pose, and two poses of each cheer, sulk and tease flipped in time with it. No skinning to
## draw, and the poses are shared by everyone with the same model. For people far off.
@export var still_when_idle := false
## How long it must stand before it turns still, s (after a walk).
@export_range(0.0, 5.0, 0.05) var still_after := 0.6

@export_group("Look")
@export var outline_color := Color("3b3036")
## Outline width up close, m (it grows a little with distance).
@export_range(0.0, 0.05, 0.0005) var outline_width := 0.006
## Outline width on the hands, as a share of outline_width (fingers are thin).
@export_range(0.1, 1.0, 0.05) var hand_outline_scale := 0.45
## Outline width on the hair clumps, as a share of outline_width.
@export_range(0.1, 1.0, 0.05) var hair_outline_scale := 0.6
## Outline width round the face (head), as a share of outline_width: a thick line round the
## jaw and cheeks reads like a sticker.
@export_range(0.1, 1.0, 0.05) var face_outline_scale := 0.5
## Outline colour on bare skin (face, ears, arms, legs, hands): a warm dark brown, softer
## than outline_color against skin.
@export var skin_outline_color := Color("4a302a")
## Strength of the painted cloth folds (assets/characters/textures/folds_*.png): the
## fold maps' neutral grey (0.8) times this is 1.
@export_range(0.5, 2.0, 0.01) var fold_gain := 1.25
## Bare skin (face, ears, arms, legs, hands) gets its own shading, set by the fields below:
## width of the soft step between its lit and shaded side.
@export_range(0.01, 0.6, 0.01) var skin_band_softness := 0.22
## Tint of the skin's shaded side (warmer than cloth's cool shade).
@export var skin_shade_tint := Color(0.88, 0.77, 0.78)
## Colour of the band where the light turns on skin (light scattering under the skin).
@export var skin_terminator := Color(0.8, 0.38, 0.3)
## Strength of that band (0: none).
@export_range(0.0, 1.0, 0.01) var skin_terminator_strength := 0.12
## Shine of the skin (Godot's SPECULAR; low, so faces never look plastic).
@export_range(0.0, 1.0, 0.01) var skin_specular := 0.12
## Colour saturation of the skin textures (1: as painted). Warm sunlight and the colour
## grade push brown skin toward orange; a little less keeps it natural.
@export_range(0.5, 1.2, 0.01) var skin_saturation := 0.82
## Multiplied into the clothes (tops, sleeves, bottoms): neighbours wearing the same model
## in other colours. White leaves them as painted.
@export var outfit_tint := Color.WHITE
## Wood of the spool until the flyer's spool type dresses it, and the red knobs at the ends of
## its handle.
@export var spool_color := Color("8a5a3c")
@export var spool_tip_color := Color("b8322c")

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
## How far an expression goes (1: the full shape key), and how quickly the face changes
## to it, per second.
@export_range(0.0, 1.0, 0.01) var expression_strength := 1.0
@export_range(0.5, 20.0, 0.1) var expression_rate := 4.0
## How dark the lines an expression brings get (smile lines, the frown between the brows,
## forehead folds: assets/characters/textures/face_lines_*.png), at its full weight.
@export_range(0.0, 1.0, 0.01) var expression_line_strength := 1.0
## Colour of a full-strength expression line (multiplied into the skin).
@export var expression_line_tint := Color(0.5, 0.38, 0.36)
## After the kite leaves the hand at a launch, how long the face stays focused, s.
@export_range(0.0, 10.0, 0.1) var focus_after_launch := 2.5

@export_group("Hands")
## Where the left fist holds the spool's handle (character frame: x right, y up,
## -z forward), m. The drum sits to its right, in front of the belly.
@export var spool_grip := Vector3(-0.085, 1.02, -0.33)
## Which way the spool's handle runs from the left fist to the drum (character frame).
@export var spool_axle := Vector3(0.95, 0.0, 0.3)
## Where the right fist pinches the line, just above the spool (character frame), m.
@export var line_pinch := Vector3(0.17, 1.17, -0.37)
## The right fist's move while pulling: up and back (character frame), m.
@export var pull_offset := Vector3(0.03, 0.05, 0.09)
## The right fist's move while reeling in: down toward the spool (character frame), m.
@export var reel_offset := Vector3(-0.03, -0.035, 0.03)
## The right fist's flick up and forward as the kite leaves the hand at a launch, m.
@export var launch_flick := Vector3(0.0, 0.16, -0.1)
## How much the left fingers ease off the spool while line runs out (0 tight, 1 open).
@export_range(0.0, 1.0, 0.01) var let_out_looseness := 0.35
## Line running out faster than this counts as letting out, m/s.
@export_range(0.0, 5.0, 0.05) var let_out_rate := 0.3
## How quickly the fists follow those moves, per second.
@export_range(0.5, 30.0, 0.5) var hand_follow_rate := 8.0
## How far the flyer steps toward a kite held up for a hand launch, m (arms are short).
@export_range(0.0, 0.6, 0.01) var held_step := 0.22

static var _toon_cache: Dictionary = {}

var _model: Node3D
var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _ik: Array[ArmIK] = []
var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []
var _pose: HandPose
var _hand_bones := PackedInt32Array([-1, -1])
var _chest := -1
var _weights := [0.0, 0.0]
var _spool: Latai
var _flyer: Flyer
var _match: Match
var _current := ""
var _mood := ""
var _mood_time := 0.0
var _last_state := -1
var _launch_time := 0.0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _rest_position := Vector3.ZERO
var _step := 0.0
## The right fist: on the line (0) or on the kite (1).
var _on_kite := 0.0
var _offset := Vector3.ZERO
## The mesh with the expression shape keys, each key's index on it, and their weights.
var _face: MeshInstance3D
var _expr_index := {}
var _expr_weight := {}
## This model's own face material (the expression lines follow its own weights), or null.
var _face_material: ShaderMaterial
var _focus_time := 0.0
## Time since the animation last stepped (anim_rate).
var _anim_wait := 0.0
## Stepping the whole skeleton by hand while far from the camera (far_rate), and the time
## since its last step.
var _far := false
var _far_wait := 0.0
## still_when_idle: the skinned meshes, their still copies, and whether the copies show.
var _skinned: Array[MeshInstance3D] = []
var _still: Array[MeshInstance3D] = []
var _is_still := false
var _still_failed := false
var _idle_for := 0.0
## The baked pose on show ("idle", "cheer0", "cheer1"...) and how long its animation has run.
var _still_pose := ""
var _pose_anim := ""
var _pose_time := 0.0

## The animations baked for still_when_idle: the key poses to bake ("at", a share of the loop,
## from the keys in tools/blender/make_characters.py) and the order they show in, spread evenly
## over the loop. Cheer: crouch, jump, crouch, jump wide. Tease: point, laugh.
const STILL_POSES := {
	"idle": {"at": [0.0], "order": [0]},
	"cheer": {"at": [0.0, 8.0 / 30.0, 22.0 / 30.0], "order": [0, 1, 0, 2]},
	"sad": {"at": [0.0], "order": [0]},
	"tease": {"at": [0.0, 7.0 / 28.0], "order": [0, 1]},
}
## Baked poses per model file: {path: {"cheer0": Array[ArrayMesh] (one per skinned mesh)...}}.
static var _baked := {}
## The person baking each model's poses now: {path: CharacterModel}.
static var _baking := {}
## True while this one bakes (its animation is held).
var _baking_now := false


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	_rest_position = position
	match role:
		Role.FLYER:
			_flyer = get_parent() as Flyer
		Role.HELPER:
			_flyer = get_parent().get_parent() as Flyer if get_parent() else null
	var n := get_parent()
	while n and not n is Match:
		n = n.get_parent()
	_match = n as Match
	if _match and reacts_to_cuts:
		_match.scored.connect(_on_scored)
	if role == Role.FLYER and _flyer:
		# The Flyer readies after its children: hide its plain spool once it has.
		_flyer.ready.connect(func() -> void: _flyer.spool.visible = false, CONNECT_ONE_SHOT)
		_spool = Latai.new()
		_spool.wood_color = spool_color
		_spool.tip_color = spool_tip_color
		_spool.outline_color = outline_color
		_spool.thread_color = _flyer.line_color
		_spool.top_level = true
		add_child(_spool, false, Node.INTERNAL_MODE_FRONT)
	_last_pos = global_position


## Cheer, sulk or tease (an animation name) for `seconds`, then back to what it was doing.
func react(mood: String, seconds: float) -> void:
	_mood = mood
	_mood_time = seconds


## The cheer, sulk or tease of the moment ("" for none).
func mood() -> String:
	return _mood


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
	_pose = null
	_current = ""
	_skinned.clear()
	_still.clear()
	_is_still = false
	_still_pose = ""
	if model == null:
		return
	_model = model.instantiate() as Node3D
	add_child(_model, false, Node.INTERNAL_MODE_FRONT)
	_skeleton = _find(_model, "Skeleton3D") as Skeleton3D
	_anim = _find(_model, "AnimationPlayer") as AnimationPlayer
	_face = null
	_face_material = null
	_expr_index.clear()
	_expr_weight.clear()
	for mi in _find_all(_model, "MeshInstance3D"):
		_apply_toon(mi as MeshInstance3D)
		var m := mi as MeshInstance3D
		if _face == null and m.mesh and m.find_blend_shape_by_name(EXPRESSIONS[0]) >= 0:
			_face = m
			for e in EXPRESSIONS:
				_expr_index[e] = m.find_blend_shape_by_name(e)
				_expr_weight[e] = 0.0
				if _expr_index[e] >= 0:
					m.set_blend_shape_value(_expr_index[e], 0.0)
	if _anim:
		for anim_name in LOOPING:
			if _anim.has_animation(anim_name):
				_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		if anim_rate > 0.0 and not Engine.is_editor_hint():
			_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		play("idle")
	if _skeleton == null or not hands:
		return
	_hand_bones = PackedInt32Array([_skeleton.find_bone("hand_R"), _skeleton.find_bone("hand_L")])
	_chest = _skeleton.find_bone("chest")
	for side in ["R", "L"]:
		var target := Marker3D.new()
		var pole := Marker3D.new()
		for m in [target, pole]:
			m.top_level = true
			add_child(m, false, Node.INTERNAL_MODE_FRONT)
		var ik := ArmIK.new()
		ik.root_bone = "upper_arm_" + side
		ik.middle_bone = "forearm_" + side
		ik.end_bone = "hand_" + side
		ik.target = target
		ik.pole = pole
		ik.use_grip = true
		ik.grip_hole = LINE_HOLE if side == "R" else FIST_HOLE_LEFT
		ik.influence = 0.0
		_skeleton.add_child(ik)  # a normal child: the skeleton only runs those as modifiers
		_ik.append(ik)
		_targets.append(target)
		_poles.append(pole)
	# Fingers after the arms (they only turn the finger bones, so the order is free).
	_pose = HandPose.new()
	_skeleton.add_child(_pose)
	if not Engine.is_editor_hint():
		_skeleton.skeleton_updated.connect(_on_skeleton_updated)


func _apply_toon(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var src_name := src.resource_name if src else ""
		var width := outline_width
		var skin := false
		for suffix in SKIN_SUFFIXES:
			skin = skin or src_name.ends_with(suffix)
		var line_color := skin_outline_color if skin else outline_color
		if src_name.ends_with("_face"):
			width *= face_outline_scale
		elif src_name.ends_with("_hand"):
			width *= hand_outline_scale
		elif src_name.ends_with("_hair"):
			width *= hair_outline_scale
		elif src_name.ends_with("_nail") or src_name.ends_with("_glasses"):
			width = 0.0  # nails and glasses frames are too thin for an outline of their own
		var cloth := outfit_tint != Color.WHITE and (src_name.ends_with("_top") or src_name.ends_with("_sleeve")
			or src_name.ends_with("_bottom"))
		var key := "%s|%s|%.4f|%.2f" % [src.get_instance_id() if src else 0, line_color.to_html(), width, fold_gain]
		if cloth:
			key += "|tint" + outfit_tint.to_html()
		if skin:
			key += "|skin%.2f%s%s%.2f%.2f%.2f" % [skin_band_softness, skin_shade_tint.to_html(), skin_terminator.to_html(),
				skin_terminator_strength, skin_specular, skin_saturation]
		if not _toon_cache.has(key):
			var toon := ShaderMaterial.new()
			toon.shader = TOON_SHADER
			if src is BaseMaterial3D:
				var base := src as BaseMaterial3D
				toon.set_shader_parameter("albedo_color", base.albedo_color * (outfit_tint if cloth else Color.WHITE))
				if base.albedo_texture:
					toon.set_shader_parameter("albedo_texture", base.albedo_texture)
					toon.set_shader_parameter("use_texture", true)
			if skin:
				toon.set_shader_parameter("band_softness", skin_band_softness)
				toon.set_shader_parameter("shade_tint", skin_shade_tint)
				toon.set_shader_parameter("terminator_color", skin_terminator)
				toon.set_shader_parameter("terminator_strength", skin_terminator_strength)
				toon.set_shader_parameter("specular_amount", skin_specular)
				toon.set_shader_parameter("saturation", skin_saturation)
				toon.set_shader_parameter("rim_strength", 0.0)
			var folds := _fold_texture(src_name)
			if folds:
				toon.set_shader_parameter("fold_texture", folds)
				toon.set_shader_parameter("fold_gain", fold_gain)
			if width > 0.0:
				var outline := ShaderMaterial.new()
				outline.shader = OUTLINE_SHADER
				outline.set_shader_parameter("outline_color", line_color)
				outline.set_shader_parameter("width", width)
				outline.set_shader_parameter("width_per_metre", 0.0005 * width / 0.006)
				toon.next_pass = outline
			_toon_cache[key] = toon
		var mat: ShaderMaterial = _toon_cache[key]
		var lines := _lines_texture(src_name)
		if lines:
			# Its own copy (the outline pass stays shared): the lines follow this model's face.
			mat = mat.duplicate() as ShaderMaterial
			mat.set_shader_parameter("use_lines", true)
			mat.set_shader_parameter("lines_texture", lines)
			mat.set_shader_parameter("line_tint", expression_line_tint)
			mat.set_shader_parameter("expression_lines", Vector3.ZERO)
			_face_material = mat
		mi.set_surface_override_material(i, mat)


## The painted expression lines for a face material ("<character>_face"), or null.
static func _lines_texture(material_name: String) -> Texture2D:
	if not material_name.ends_with("_face"):
		return null
	var path := "res://assets/characters/textures/face_lines_%s.png" % material_name.trim_suffix("_face")
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The painted folds for a clothing material ("<character>_top", "_sleeve" or "_bottom"),
## or null when it has none.
static func _fold_texture(material_name: String) -> Texture2D:
	for suffix in ["_top", "_sleeve", "_bottom"]:
		if material_name.ends_with(suffix):
			var who := material_name.trim_suffix(suffix)
			var part := "bottom" if suffix == "_bottom" else "top"
			var path := "res://assets/characters/textures/folds_%s_%s.png" % [who, part]
			return load(path) as Texture2D if ResourceLoader.exists(path) else null
	return null


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _skeleton == null:
		return
	if still_when_idle:
		_update_still(delta)
	_update_far(delta)
	if anim_rate > 0.0 and _anim and not _is_still and not _baking_now and not _far:
		_anim_wait += delta
		if _anim_wait >= 1.0 / anim_rate:
			_anim.advance(_anim_wait)
			_anim_wait = 0.0
	_mood_time = maxf(_mood_time - delta, 0.0)
	if _mood_time <= 0.0:
		_mood = ""
	var flat := global_position - _last_pos
	flat.y = 0.0
	_speed = lerpf(_speed, flat.length() / maxf(delta, 1e-4), minf(delta * 10.0, 1.0))
	_last_pos = global_position
	_weights = [0.0, 0.0]
	match role:
		Role.FLYER:
			_flyer_step(delta)
		Role.HELPER:
			_helper_step()
		Role.SPECTATOR:
			_spectator_step()
	for i in _ik.size():
		_ik[i].influence = move_toward(_ik[i].influence, _weights[i], delta * hand_blend_rate)
		_poles[i].global_position = global_transform * (POLES[i] as Vector3)
	_update_face(delta)


## far_rate: far from the camera, the animation and the skeleton's modifiers (arm IK, fingers)
## step together at far_rate, so the skeleton changes (and is skinned) only on those frames.
func _update_far(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if far_rate > 0.0 and _anim else null
	var far := cam != null and not _is_still and not _baking_now \
		and cam.global_position.distance_to(global_position) > far_distance
	if far != _far:
		_far = far
		_far_wait = 0.0
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if far or anim_rate > 0.0 \
			else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		_skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if far \
			else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	if not _far:
		return
	_far_wait += delta
	var rate := minf(far_rate, anim_rate) if anim_rate > 0.0 else far_rate
	if _far_wait >= 1.0 / rate:
		_anim.advance(_far_wait)
		_skeleton.advance(_far_wait)
		_far_wait = 0.0


## still_when_idle: baked poses while standing long enough, the skinned body while it walks.
func _update_still(delta: float) -> void:
	var standing := _speed < 0.05 and role == Role.SPECTATOR and STILL_POSES.has(_current)
	_idle_for = _idle_for + delta if standing else 0.0
	_set_still(_idle_for >= still_after)
	if not _is_still:
		return
	if _current != _pose_anim:
		_pose_anim = _current
		_pose_time = 0.0
	_pose_time += delta
	var order: Array = STILL_POSES[_pose_anim]["order"]
	var length := _anim.get_animation(_pose_anim).length if _anim.has_animation(_pose_anim) else 1.0
	var step := int(_pose_time / maxf(length / order.size(), 0.05)) % order.size()
	_show_pose("%s%d" % [_pose_anim, order[step]])


func _set_still(on: bool) -> void:
	if on == _is_still or _model == null:
		return
	if on and _still.is_empty() and not _make_still():
		return
	for mi in _skinned:
		mi.visible = not on
	for copy in _still:
		copy.visible = on
	_is_still = on
	_still_pose = ""
	if on:
		_pose_anim = ""


## Makes the still copies once this model's poses are baked (once per model file, for everyone;
## the first person of a model bakes them over a few frames). False until then, and when there
## is no renderer to bake with (headless): it stays skinned.
func _make_still() -> bool:
	if _still_failed or DisplayServer.get_name() == "headless" or _anim == null:
		_still_failed = true
		return false
	var key := model.resource_path
	if not _baked.has(key):
		var baker: Object = _baking.get(key)
		if baker == null or not is_instance_valid(baker):
			_baking[key] = self
			_bake_poses(key)
		return false
	var meshes := _skinned_meshes()
	var first: Array = (_baked[key] as Dictionary).get("idle0", [])
	if first.size() != meshes.size():
		_still_failed = true
		return false
	_skinned.clear()
	for k in meshes.size():
		var mi := meshes[k]
		var copy := MeshInstance3D.new()
		copy.mesh = first[k]  # a mesh first: it sizes the material overrides
		copy.cast_shadow = mi.cast_shadow
		for i in mi.get_surface_override_material_count():
			copy.set_surface_override_material(i, mi.get_surface_override_material(i))
		mi.get_parent().add_child(copy, false, Node.INTERNAL_MODE_BACK)
		copy.transform = mi.transform
		_skinned.append(mi)
		_still.append(copy)
	return true


func _skinned_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for n in _find_all(_model, "MeshInstance3D"):
		var mi := n as MeshInstance3D
		if mi.mesh != null and mi.skin != null:
			meshes.append(mi)
	return meshes


## Poses the skeleton in each of STILL_POSES and bakes it. The pose has to reach the renderer's
## skeleton before it can be baked, so each takes a frame (the body is hidden meanwhile).
func _bake_poses(key: String) -> void:
	_baking_now = true
	var meshes := _skinned_meshes()
	for mi in meshes:
		mi.visible = false
	var poses := {}
	var ok := true
	for anim_name: String in STILL_POSES:
		if not _anim.has_animation(anim_name):
			continue
		var at: Array = STILL_POSES[anim_name]["at"]
		var length := _anim.get_animation(anim_name).length
		for k in at.size():
			_anim.play(anim_name, 0.0)
			_anim.seek(length * float(at[k]), true)
			await get_tree().process_frame
			await get_tree().process_frame
			var pose_meshes: Array[ArrayMesh] = []
			for mi in meshes:
				var baked := mi.bake_mesh_from_current_skeleton_pose()
				if baked == null:
					ok = false
					break
				pose_meshes.append(_with_lods(baked, mi.mesh))
			if not ok:
				break
			poses["%s%d" % [anim_name, k]] = pose_meshes
		if not ok:
			break
	_baking.erase(key)
	_baking_now = false
	if ok:
		_baked[key] = poses
	else:
		_still_failed = true  # no renderer to bake with
	if _current != "":
		_anim.play(_current, 0.0)
	for mi in meshes:
		mi.visible = not _is_still


## The baked pose with the source mesh's levels of detail (baking drops them, and far people
## would draw every triangle): a bake keeps the vertices in order, so the source's simpler
## index lists fit it as they are.
static func _with_lods(baked: ArrayMesh, source: Mesh) -> ArrayMesh:
	if source == null or baked.get_surface_count() != source.get_surface_count():
		return baked
	var out := ArrayMesh.new()
	for i in baked.get_surface_count():
		var src := RenderingServer.mesh_get_surface(source.get_rid(), i)
		var lods := {}
		var count := int(src.get("index_count", 0))
		var data: PackedByteArray = src.get("index_data", PackedByteArray())
		if count > 0 and data.size() > 0:
			var wide := data.size() / count == 4
			for lod: Dictionary in src.get("lods", []):
				var bytes: PackedByteArray = lod.get("index_data", PackedByteArray())
				var idx := PackedInt32Array()
				if wide:
					idx = bytes.to_int32_array()
				else:
					idx.resize(bytes.size() / 2)
					for j in idx.size():
						idx[j] = bytes.decode_u16(j * 2)
				lods[float(lod.get("edge_length", 0.0))] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked.surface_get_arrays(i), [], lods)
		out.surface_set_material(i, baked.surface_get_material(i))
	return out


## Puts baked pose `pose_name` ("cheer1"...) on the still copies.
func _show_pose(pose_name: String) -> void:
	if pose_name == _still_pose:
		return
	var poses: Dictionary = _baked.get(model.resource_path, {})
	if not poses.has(pose_name):
		pose_name = "idle0"
		if not poses.has(pose_name):
			return
	_still_pose = pose_name
	var pose_meshes: Array = poses[pose_name]
	for k in _still.size():
		_still[k].mesh = pose_meshes[k]


## True while it stands as a still copy (still_when_idle).
func is_still() -> bool:
	return _is_still


## The baked pose on show ("idle0", "cheer1"...), or "" while skinned.
func still_pose() -> String:
	return _still_pose if _is_still else ""


## Eases the face toward the expression of the moment (one shape key at a time).
func _update_face(delta: float) -> void:
	if _face == null:
		return
	var want := _expression()
	var changed := false
	for e in EXPRESSIONS:
		var idx: int = _expr_index[e]
		if idx < 0:
			continue
		var w: float = _expr_weight[e]
		var target := expression_strength if e == want else 0.0
		if is_equal_approx(w, target):
			continue
		w = move_toward(w, target, delta * expression_rate)
		_expr_weight[e] = w
		_face.set_blend_shape_value(idx, w)
		changed = true
	if changed and _face_material:
		_face_material.set_shader_parameter("expression_lines", expression_lines())


## The weights the expression lines are drawn at (happy, focused, sad).
func expression_lines() -> Vector3:
	var k := expression_line_strength
	return Vector3(_expr_weight.get(&"happy", 0.0), _expr_weight.get(&"focused", 0.0), _expr_weight.get(&"sad", 0.0)) * k


## The expression of the moment: happy after a cut this side made and on a win, sad when
## this side's kite is cut and on a loss, focused while launching and while the lines are
## crossed, otherwise none.
func _expression() -> StringName:
	if Game.flags.has("face"):
		var forced := StringName(Game.flags["face"])
		return forced if forced in EXPRESSIONS else &""
	var mood := _mood
	if mood == "" and _match and _match.phase == Match.Phase.FINISHED:
		mood = _rest_animation()
	if mood == "cheer":
		return &"happy"
	if mood == "sad":
		return &"sad"
	if role != Role.FLYER or _flyer == null:
		return &""
	if _focus_time > 0.0:
		return &"focused"
	match _flyer.kite_state:
		Flyer.KiteState.HELD, Flyer.KiteState.HELPER:
			return &"focused"
		Flyer.KiteState.FLYING:
			if _match and (_match.phase == Match.Phase.LAUNCH or _match.cuts.is_engaged(_flyer)):
				return &"focused"
	return &""


func _flyer_step(delta: float) -> void:
	var f := _flyer
	if f == null:
		return
	var state := f.kite_state
	if _last_state == Flyer.KiteState.HELD and state == Flyer.KiteState.FLYING:
		_launch_time = 0.7
	if state == Flyer.KiteState.FLYING and _last_state in [Flyer.KiteState.HELD, Flyer.KiteState.HELPER]:
		_focus_time = focus_after_launch
	_last_state = state
	_launch_time = maxf(_launch_time - delta, 0.0)
	_focus_time = maxf(_focus_time - delta, 0.0)
	var lines := f.hand_lines()
	var flying := state == Flyer.KiteState.FLYING
	var held := state == Flyer.KiteState.HELD and is_instance_valid(f.kite)
	var carried := state == Flyer.KiteState.CARRIED and is_instance_valid(f.kite)
	var busy := held or carried or not lines.is_empty()
	# Animation of the body; the arms follow it only while the hands are free.
	if _launch_time > 0.0:
		play("launch")
	elif carried:
		_play_moving("idle")
	elif held:
		play("hold_kite")
	elif busy and state != Flyer.KiteState.NONE:
		play("pull" if (f.pull or f.reel) and flying else "hold_line")
	elif f.travel == Flyer.Travel.RUN:
		_play_moving("idle")  # chasing a cut kite
	elif f.travel == Flyer.Travel.RIDE:
		play("idle")  # standing on the bike's pedals
	elif f.travel == Flyer.Travel.GATHER:
		play("pull")  # gathering in a cut kite's loose line
	else:
		play(_rest_animation())
	# Step in toward a kite held up for a hand launch (the arms can't reach it otherwise).
	var reach := smoothstep(0.15, 0.9, f.lift_amount()) if held else 0.0
	_step = move_toward(_step, held_step * reach, delta * 0.8)
	var riding := f.travel == Flyer.Travel.RIDE and is_instance_valid(f.bike)
	position = _rest_position + Vector3(0.0, ChaseBike.STAND_HEIGHT if riding else 0.0, -_step)
	_on_kite = 1.0 if carried else reach
	# Small moves of the right fist that follow the action (drawing only).
	var want := Vector3.ZERO
	if flying and f.controls_enabled or flying and f.packing:
		if f.reel:
			want += reel_offset
		elif f.pull:
			want += pull_offset
	if _launch_time > 0.0:
		want += launch_flick * sin(PI * (1.0 - _launch_time / 0.7))
	_offset = _offset.lerp(want, 1.0 - exp(-hand_follow_rate * delta))
	var letting_out := flying and not f.pull and not f.reel and f.line_rate > let_out_rate
	_pose.looseness[LEFT] = let_out_looseness if letting_out else 0.0
	if _spool:
		if _spool.thread_color != f.line_color:
			_spool.thread_color = f.line_color
		if f.spool_type:
			_spool.set_type(f.spool_type)
		_spool.ratchet_engaged = f.ratchet_engaged
		_spool.pay_out(f.line_rate * delta)
		_spool.set_line_out(f.line_length)
	if _spool:
		_spool.visible = not riding
	if riding:
		# Both fists on the bike's grips, the bar running through them (the spool tucked away).
		_weights = [1.0, 1.0]
		for i in 2:
			_ik[i].grip_hole = LINE_HOLE if i == RIGHT else FIST_HOLE_LEFT
			_ik[i].grip_axis = f.bike.bar_axis()
			_ik[i].grip_twist = 1.0
			_targets[i].global_position = f.bike.grip_point(1.0 if i == RIGHT else -1.0)
		_set_shapes(HandPose.Shape.GRIP, HandPose.Shape.GRIP)
		return
	if not busy:
		# Hands free (between kites, after the match): the spool rides in the left fist.
		_set_shapes(HandPose.Shape.FIST if _current == "cheer" else HandPose.Shape.RELAXED, HandPose.Shape.SPOOL)
		return
	_weights = [1.0, 1.0]
	var body := _body_shift()
	# Left fist round the spool's handle, the handle running exactly along the axle.
	_ik[LEFT].grip_hole = SPOOL_HOLE
	_ik[LEFT].grip_twist = 1.0
	_ik[LEFT].grip_axis = (_skeleton.global_basis * spool_axle).normalized()
	_targets[LEFT].global_position = _skeleton.global_transform * (spool_grip + body)
	# Right fist on the line just above the spool, or on the kite's spine.
	var pinch := _skeleton.global_transform * (line_pinch + body + _offset)
	var line_axis := _line_axis(pinch, lines)
	var target := pinch
	var axis := line_axis
	if _on_kite > 0.0:
		var spine := _spine_grip(f.kite)
		target = pinch.lerp(spine.origin, _on_kite)
		axis = line_axis.slerp(spine.basis.y, _on_kite) if line_axis.dot(spine.basis.y) > -0.99 else spine.basis.y
	_targets[RIGHT].global_position = target
	_ik[RIGHT].grip_hole = LINE_HOLE
	_ik[RIGHT].grip_axis = axis
	_ik[RIGHT].grip_twist = _on_kite
	_set_shapes(HandPose.Shape.HOLD if _on_kite > 0.5 else HandPose.Shape.PINCH, HandPose.Shape.SPOOL)


## How far the chest has moved from its rest pose in the current animation (skeleton
## space), so the hands stay with the body as it leans.
func _body_shift() -> Vector3:
	if _chest < 0:
		return Vector3.ZERO
	return _skeleton.get_bone_global_pose(_chest).origin - _skeleton.get_bone_global_rest(_chest).origin


## The way the line runs through the right fist: up from the spool and out toward
## the kite, a little toward the sky so the thumb stays on top.
func _line_axis(pinch: Vector3, lines: Array[KiteLine]) -> Vector3:
	var d_in := (pinch - _spool.drum_center()).normalized() if _spool else Vector3.UP
	var d_out := Vector3.ZERO
	if not lines.is_empty() and lines[0].points.size() > 1:
		var pts := lines[0].points
		var far := pts[pts.size() - 1]
		for i in range(1, pts.size()):
			if pts[i].distance_to(pts[0]) > 0.6:
				far = pts[i]
				break
		d_out = (far - pinch).normalized()
	var axis := d_in + d_out + Vector3.UP * 0.3
	return axis.normalized() if axis.length_squared() > 1e-4 else Vector3.UP


## Where the right fist holds a kite up: on its spine below the middle, on the flyer's
## side of the sail, the spine running through the fist (basis.y = up the spine).
func _spine_grip(kite: Kite) -> Transform3D:
	var visual := kite.get_node_or_null("Visual") as Node3D
	var xf := visual.global_transform if visual else kite.global_transform
	var size := Vector3(kite.settings.width, kite.settings.height, 1.0)
	var basis := xf.basis.orthonormalized()
	var point := xf * (SPINE_GRIP * size)
	var toward_me := basis.z if basis.z.dot(global_position - point) > 0.0 else -basis.z
	return Transform3D(basis, point + toward_me * FIST_GRIP_DEPTH)


## After the IK: the spool goes into the left fist as it ended up, and each string in
## the hand is drawn from the spool, in through the right fist and out toward the kite.
func _on_skeleton_updated() -> void:
	if role != Role.FLYER or _flyer == null or _spool == null or _hand_bones[LEFT] < 0:
		return
	if not _skeleton.is_inside_tree():
		return  # the scene is being changed: its last skeleton update comes after it left
	var sk_xf := _skeleton.global_transform
	var left := sk_xf * _skeleton.get_bone_global_pose(_hand_bones[LEFT])
	var in_hand := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), SPOOL_HOLE)
	_spool.global_transform = Transform3D(left.basis.orthonormalized(), left.origin) * in_hand
	var right := sk_xf * _skeleton.get_bone_global_pose(_hand_bones[RIGHT])
	right.basis = right.basis.orthonormalized()
	var in_fist := right * (LINE_HOLE - Vector3(0, 0, FIST_HALF_WIDTH))
	var out_fist := right * (LINE_HOLE + Vector3(0, 0, FIST_HALF_WIDTH))
	var pinching := _ik[RIGHT].influence > 0.5 and _on_kite < 0.5
	for line in _flyer.hand_lines():
		if pinching:
			line.lead_points = PackedVector3Array([_spool.thread_exit(in_fist), in_fist, out_fist])
		elif line.points.size() > 1:
			line.lead_points = PackedVector3Array([_spool.thread_exit(line.points[line.points.size() - 1])])
		line.refresh()


## Walk or run to match how fast the character moves, else `still`.
func _play_moving(still: String) -> void:
	if _speed > run_threshold:
		play("run", _speed / (walk_speed * 2.4))
	elif _speed > 0.25:
		play("walk", clampf(_speed / walk_speed, 0.5, 1.8))
	else:
		play(still)


func _helper_step() -> void:
	var f := _flyer
	if f == null or not f.helper.visible:
		return
	var carrying := (f.kite_state == Flyer.KiteState.HELPER and is_instance_valid(f.kite)
		and f.kite.global_position.distance_to(global_position + Vector3.UP * 1.5) < 1.2)
	_play_moving("hold_high" if carrying else "idle")
	var holding := carrying and _set_kite_targets(f.kite)
	var shape := HandPose.Shape.HOLD if holding else HandPose.Shape.RELAXED
	_set_shapes(shape, shape)
	if holding:
		_weights = [1.0, 1.0]


func _spectator_step() -> void:
	_play_moving(_rest_animation())  # a spectator on the move walks (Npc)
	var shape := HandPose.Shape.FIST if _current == "cheer" else HandPose.Shape.RELAXED
	_set_shapes(shape, shape)


func _set_shapes(right: HandPose.Shape, left: HandPose.Shape) -> void:
	if _pose:
		_pose.shapes[RIGHT] = right
		_pose.shapes[LEFT] = left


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
	# The helper sides with its flyer (its face only: its animation doesn't use the mood).
	var mine := _match.player if role == Role.SPECTATOR else _flyer
	if mine == null:
		return
	if victim == mine:
		_mood = "sad"
		_mood_time = reaction_time
	elif attacker == mine:
		_mood = "cheer"
		_mood_time = reaction_time


## The helper's fists on the kite's frame, thumbs up the kite. False when there is no kite.
func _set_kite_targets(kite: Kite) -> bool:
	if not is_instance_valid(kite):
		return false
	var visual := kite.get_node_or_null("Visual") as Node3D
	var xf := visual.global_transform if visual else kite.global_transform
	var size := Vector3(kite.settings.width, kite.settings.height, 1.0)
	var up := xf.basis.y.normalized()
	for i in 2:
		_targets[i].global_position = xf * ((KITE_GRIPS[i] as Vector3) * size)
		_ik[i].grip_axis = up
		_ik[i].grip_twist = 0.5
	return true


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
