class_name HandPose
extends SkeletonModifier3D
## Curls the fingers of both hands into a shape: relaxed, a grip round a handle, the
## spool grip (fingers round the handle, the thumb laid along it against the drum's
## disc), a pinch on a thread, a fist, or holding a thin spar. Runs after the
## animation (fingers are never keyed). The rig's bone roll makes a positive turn
## about a finger bone's local X curl it toward the palm; the thumb's base also swings
## across the palm about its local Z.

enum Shape { RELAXED, GRIP, PINCH, FIST, HOLD, SPOOL }

const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
const SIDES := ["R", "L"]
## Extra curl over the relaxed rest pose, degrees. Thumb: three joints, then the
## base swing across the palm. Other fingers: the three joints, knuckle first.
const SHAPES := {
	Shape.RELAXED: [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	# Round the spool's handle (about 12 mm radius), thumb wrapped over the fingers.
	Shape.GRIP: [14.0, 24.0, 20.0, 18.0, 62.0, 52.0, 26.0, 66.0, 56.0, 28.0, 68.0, 60.0, 30.0, 70.0, 62.0, 32.0],
	# Round a thread, the thumb pressed on the side of the bent index finger.
	Shape.PINCH: [10.0, 20.0, 14.0, 26.0, 56.0, 68.0, 32.0, 68.0, 80.0, 40.0, 72.0, 84.0, 42.0, 74.0, 86.0, 44.0],
	Shape.FIST: [20.0, 32.0, 26.0, 30.0, 82.0, 92.0, 50.0, 84.0, 94.0, 52.0, 86.0, 94.0, 52.0, 88.0, 94.0, 52.0],
	# Round a thin spar (the kite's spine), a little looser than a fist.
	Shape.HOLD: [14.0, 22.0, 18.0, 22.0, 64.0, 72.0, 36.0, 68.0, 76.0, 38.0, 70.0, 80.0, 40.0, 72.0, 82.0, 42.0],
	# The spool's handle: fingers round it as in GRIP, the thumb straight and swung out
	# along the handle, its pad on the far side, against the drum's disc.
	Shape.SPOOL: [-4.0, 2.0, 4.0, -38.0, 62.0, 52.0, 26.0, 66.0, 56.0, 28.0, 68.0, 60.0, 30.0, 70.0, 62.0, 32.0],
}

## How quickly the fingers move to a new shape, per second.
@export_range(0.5, 40.0, 0.5) var speed := 10.0

## Shape per hand: [right, left].
var shapes: Array[Shape] = [Shape.RELAXED, Shape.RELAXED]
## Per hand: 0 = the shape as given, 1 = fully relaxed (a grip easing off).
var looseness: Array[float] = [0.0, 0.0]

var _bones: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _rest: Array = [[], []]
var _cur: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]


func _resolve(sk: Skeleton3D) -> bool:
	for s in 2:
		var bones := PackedInt32Array()
		var rest: Array[Quaternion] = []
		for f in FINGERS:
			for j in 3:
				var i := sk.find_bone("%s_0%d_%s" % [f, j + 1, SIDES[s]])
				if i < 0:
					return false  # an older model without finger bones
				bones.append(i)
				rest.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
		_bones[s] = bones
		_rest[s] = rest
		var cur := PackedFloat32Array()
		cur.resize(16)
		_cur[s] = cur
	return true


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _bones[0].is_empty() and not _resolve(sk):
		return
	var k := 1.0 - exp(-speed * delta)
	for s in 2:
		var target: Array = SHAPES[shapes[s]]
		var keep := 1.0 - clampf(looseness[s], 0.0, 1.0)
		var cur := _cur[s]
		for v in 16:
			cur[v] = lerpf(cur[v], float(target[v]) * keep, k)
		_cur[s] = cur
		var bones := _bones[s]
		var rest: Array = _rest[s]
		# Thumb: values 0..2 curl, 3 swings the base across the palm.
		for j in 3:
			var q := Quaternion(Vector3.RIGHT, deg_to_rad(cur[j]))
			if j == 0:
				q = Quaternion(Vector3.BACK, deg_to_rad(cur[3])) * q
			sk.set_bone_pose_rotation(bones[j], rest[j] * q)
		# Index, middle, ring, little finger.
		for b in range(3, 15):
			sk.set_bone_pose_rotation(bones[b], rest[b] * Quaternion(Vector3.RIGHT, deg_to_rad(cur[b + 1])))
