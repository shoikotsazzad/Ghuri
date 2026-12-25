class_name Npc
extends Node3D
## A person who isn't flying: a neighbour on a nearby roof, a spectator in the field, someone
## coming up the stairs to watch (the Clear Rooftop mission). One CharacterModel (a SPECTATOR)
## with a soft foot shadow. It can walk a path, turn to face something and react (cheer, sad,
## tease) for a while. Drawing only: nothing in the match reads it, apart from where it
## stands.

## It reached the end of the path given to walk().
signal arrived(npc: Npc)

const MODELS := {
	"main_boy": "res://assets/characters/main_boy.gltf",
	"helper_boy": "res://assets/characters/helper_boy.gltf",
	"rival_kid": "res://assets/characters/rival_kid.gltf",
	"uncle": "res://assets/characters/uncle.gltf",
}

## People far off step their animation this many times a second (CharacterModel.anim_rate).
const FAR_ANIM_RATE := 20.0

## Walking speed, m/s.
var walk_speed := 1.1
## How quickly it turns to face its way, per second.
var turn_rate := 6.0
## The model, its look and its moods.
var body: CharacterModel
## True while it walks a path.
var walking := false
var _path := PackedVector3Array()
var _next := 0
var _face_point := Vector3.INF


## A person wearing model `who` (a key of MODELS). `far`: no hand IK (a neighbour far off,
## cheaper to draw), and no reaction of its own to the match (its owner picks them).
static func make(who: String, far := false) -> Npc:
	var npc := Npc.new()
	npc.name = "Npc"
	var model := CharacterModel.new()
	model.name = "Body"
	model.role = CharacterModel.Role.SPECTATOR
	model.hands = not far
	model.reacts_to_cuts = not far
	if far:
		model.casts_shadow = false
		model.anim_rate = FAR_ANIM_RATE
		model.still_when_idle = true
	model.model = load(MODELS.get(who, MODELS["helper_boy"])) as PackedScene
	npc.body = model
	npc.add_child(model)
	var shadow := ContactShadow.new()
	shadow.name = "FootShadow"
	shadow.size = Vector2(0.55, 0.55)
	shadow.circle = true
	shadow.spread = 0.55
	shadow.position.y = 0.035
	npc.add_child(shadow)
	if far:
		# Off screen, a far person stands still (no animation or face to step).
		var seen := VisibleOnScreenNotifier3D.new()
		seen.name = "OnScreen"
		seen.aabb = AABB(Vector3(-0.6, 0.0, -0.6), Vector3(1.2, 2.0, 1.2))
		seen.screen_entered.connect(func() -> void: model.process_mode = Node.PROCESS_MODE_INHERIT)
		seen.screen_exited.connect(func() -> void: model.process_mode = Node.PROCESS_MODE_DISABLED)
		npc.add_child(seen)
	return npc


## Walk through these points (world space) in order; `arrived` when at the last.
func walk(points: PackedVector3Array) -> void:
	_path = points
	_next = 0
	walking = not points.is_empty()
	_face_point = Vector3.INF


## Turn to face this point (world space) when standing still.
func face(point: Vector3) -> void:
	_face_point = point


## Cheer, sulk or tease (an animation of the model: "cheer", "sad", "tease") for `seconds`.
func react(mood: String, seconds: float) -> void:
	if body:
		body.react(mood, seconds)


## Where its head is (world space), for a speech bubble.
func head_position() -> Vector3:
	return global_position + Vector3.UP * 1.75


func _process(delta: float) -> void:
	var look := Vector3.INF
	if walking:
		var step := walk_speed * delta
		while step > 0.0 and _next < _path.size():
			var to := _path[_next] - global_position
			var dist := to.length()
			if dist <= step:
				global_position = _path[_next]
				step -= dist
				_next += 1
			else:
				global_position += to / dist * step
				look = global_position + Vector3(to.x, 0.0, to.z)
				step = 0.0
		if _next >= _path.size():
			walking = false
			arrived.emit(self)
	elif _face_point != Vector3.INF:
		look = _face_point
	if look != Vector3.INF:
		var flat := Vector3(look.x - global_position.x, 0.0, look.z - global_position.z)
		if flat.length_squared() > 0.01:
			var want := atan2(-flat.x, -flat.z)
			rotation.y = lerp_angle(rotation.y, want, minf(delta * turn_rate, 1.0))
