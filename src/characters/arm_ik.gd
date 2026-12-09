class_name ArmIK
extends SkeletonModifier3D
## Two-bone IK for an arm (or a leg): bends the chain root -> middle -> end so
## the end bone's head (the wrist) reaches `target`, with the joint (elbow)
## bending toward `pole`. Runs after the animation; `influence` fades it in and out.
##
## Grip mode (`use_grip`): `target` is where an object passes through the closed
## fist (`grip_hole`, in the hand bone's axes: Y along the hand, Z toward the
## thumb), and the hand turns so its thumb side lies along `grip_axis`. The wrist
## is placed back from the grip to suit, so the fist really closes on the object.

@export var root_bone := "upper_arm_R"
@export var middle_bone := "forearm_R"
@export var end_bone := "hand_R"
## Where the wrist should go (global), or in grip mode where the grip should be.
@export var target: Node3D
## The elbow bends toward this point (global).
@export var pole: Node3D
## Optional, outside grip mode: the hand turns to point toward this (global), by `aim_amount`.
@export var aim: Node3D
@export_range(0.0, 1.0, 0.01) var aim_amount := 0.7

## Grip mode on or off.
var use_grip := false
## Where the object passes through the fist, in the hand bone's axes, m.
var grip_hole := Vector3.ZERO
## Global direction the object runs through the fist, from the little finger to the thumb.
var grip_axis := Vector3.UP
## 0: the hand stays in line with the forearm and only rolls toward grip_axis.
## 1: its thumb side points exactly along grip_axis and the wrist bends to suit.
var grip_twist := 0.0

var _root := -1
var _middle := -1
var _end := -1


func _ready() -> void:
	_resolve()


func _resolve() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_root = sk.find_bone(root_bone)
	_middle = sk.find_bone(middle_bone)
	_end = sk.find_bone(end_bone)


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or target == null or pole == null:
		return
	if _root < 0 or _middle < 0 or _end < 0:
		_resolve()
		if _root < 0 or _middle < 0 or _end < 0:
			return
	var to_skel := sk.global_transform.affine_inverse()
	var t: Vector3 = to_skel * target.global_position
	var p: Vector3 = to_skel * pole.global_position
	var g_root := sk.get_bone_global_pose(_root)
	var g_mid := sk.get_bone_global_pose(_middle)
	var g_end := sk.get_bone_global_pose(_end)
	var a := g_root.origin
	var b := g_mid.origin
	var c := g_end.origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	var hand := Basis()
	if use_grip:
		# The wrist sits back from the grip by the hole's offset, which depends on how the
		# hand turns, which follows the forearm: a few passes settle it.
		var axis := (to_skel.basis * grip_axis).normalized()
		var fore := (t - a).normalized()
		for i in 3:
			hand = _grip_basis(fore, axis)
			var elbow_i := _elbow(a, t - hand * grip_hole, p, l1, l2, b, c)
			fore = (_wrist(a, t - hand * grip_hole, l1, l2, c) - elbow_i).normalized()
		hand = _grip_basis(fore, axis)
		t -= hand * grip_hole
	var elbow := _elbow(a, t, p, l1, l2, b, c)
	var wrist := _wrist(a, t, l1, l2, c)
	var q1 := Quaternion((b - a).normalized(), (elbow - a).normalized())
	var root_basis := Basis(q1) * g_root.basis
	var mid_basis := Basis(q1) * g_mid.basis
	var forearm := Basis(q1) * (c - b)
	var q2 := Quaternion(forearm.normalized(), (wrist - elbow).normalized())
	mid_basis = Basis(q2) * mid_basis
	var end_basis := Basis(q2) * Basis(q1) * g_end.basis
	if use_grip:
		end_basis = hand
	elif aim and aim_amount > 0.0:
		# Bone Y runs along the bone (from the wrist to the fingertips).
		var want := (to_skel * aim.global_position - wrist).normalized()
		var have := end_basis.y.normalized()
		if want.length_squared() > 0.5:
			var q3 := Quaternion().slerp(Quaternion(have, want), aim_amount)
			end_basis = Basis(q3) * end_basis
	sk.set_bone_global_pose(_root, Transform3D(root_basis, a))
	sk.set_bone_global_pose(_middle, Transform3D(mid_basis, elbow))
	sk.set_bone_global_pose(_end, Transform3D(end_basis, wrist))


## Where the wrist ends up reaching for `t` (short of it when out of reach).
static func _wrist(a: Vector3, t: Vector3, l1: float, l2: float, c: Vector3) -> Vector3:
	var to_t := t - a
	var d := clampf(to_t.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := to_t.normalized() if to_t.length_squared() > 1e-8 else (c - a).normalized()
	return a + dir * d


## The elbow for a wrist reaching toward `t`, bent toward the pole `p`.
static func _elbow(a: Vector3, t: Vector3, p: Vector3, l1: float, l2: float, b: Vector3, c: Vector3) -> Vector3:
	var to_t := t - a
	var d := clampf(to_t.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var dir := to_t.normalized() if to_t.length_squared() > 1e-8 else (c - a).normalized()
	var to_p := p - a
	var n := to_p - dir * to_p.dot(dir)
	if n.length_squared() < 1e-8:
		n = (b - a) - dir * (b - a).dot(dir)
	n = n.normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	return a + dir * (l1 * cos_a) + n * (l1 * sqrt(1.0 - cos_a * cos_a))


## Hand basis (bone axes: X = Y x Z) for a grip: between "in line with the forearm,
## rolled toward the axis" and "thumb side exactly along the axis", by grip_twist.
func _grip_basis(fore: Vector3, axis: Vector3) -> Basis:
	var straight := _square(fore, axis, true)
	if grip_twist <= 0.0:
		return straight
	var exact := _square(axis, fore, false)
	if grip_twist >= 1.0:
		return exact
	return Basis(Quaternion(straight).slerp(Quaternion(exact), grip_twist))


## Basis keeping `keep` exactly (as Y if keep_is_y, else as Z), the other axis squared to it.
static func _square(keep: Vector3, other: Vector3, keep_is_y: bool) -> Basis:
	var o := other - keep * other.dot(keep)
	if o.length_squared() < 1e-6:
		o = Vector3.UP - keep * keep.y
		if o.length_squared() < 1e-6:
			o = Vector3.BACK - keep * keep.z
	o = o.normalized()
	var y := keep if keep_is_y else o
	var z := o if keep_is_y else keep
	return Basis(y.cross(z), y, z)
