@tool
class_name TreeProp
extends StaticBody3D
## Placeholder tree made of primitives: a round canopy tree (mango/banyan),
## a palm (tal/narikel), or a bamboo clump. Kites crash into the trunk and canopy.

enum Kind { ROUND, PALM, BAMBOO }

@export var kind: Kind = Kind.ROUND:
	set(value):
		kind = value
		_rebuild()
## Overall height of the tree, m.
@export_range(1.0, 40.0, 0.1) var height := 9.0:
	set(value):
		height = value
		_rebuild()
@export var leaf_color := Color(0.25, 0.42, 0.16):
	set(value):
		leaf_color = value
		_rebuild()
@export var trunk_color := Color(0.36, 0.26, 0.18):
	set(value):
		trunk_color = value
		_rebuild()
## Soft dark patch on the ground under the canopy (fake ambient occlusion).
@export var contact_shadow := true:
	set(value):
		contact_shadow = value
		_rebuild()

var _parts: Node3D
var _shapes: Array[CollisionShape3D] = []


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _parts:
		_parts.queue_free()
	for cs in _shapes:
		cs.queue_free()
	_shapes.clear()
	_parts = Node3D.new()
	add_child(_parts, false, Node.INTERNAL_MODE_FRONT)
	if contact_shadow:
		var blob := ContactShadow.new()
		blob.circle = true
		blob.size = Vector2(height * 0.08, height * 0.08)
		blob.spread = height * (0.3 if kind == Kind.ROUND else 0.16)
		blob.strength = 0.7
		blob.position = Vector3(0, BlockProp.CONTACT_LIFT, 0)
		_parts.add_child(blob)
	match kind:
		Kind.ROUND:
			var trunk_h := height * 0.45
			_add_cylinder(Vector3.ZERO, height * 0.035, trunk_h, trunk_color, true)
			_add_sphere(Vector3(0, trunk_h + height * 0.22, 0), Vector3(height * 0.62, height * 0.5, height * 0.62), leaf_color, true)
			_add_sphere(Vector3(height * 0.16, trunk_h + height * 0.12, height * 0.08), Vector3(height * 0.4, height * 0.32, height * 0.4), leaf_color.darkened(0.08), false)
		Kind.PALM:
			_add_cylinder(Vector3.ZERO, height * 0.022, height * 0.94, trunk_color, true)
			var top := Vector3(0, height * 0.94, 0)
			_add_sphere(top, Vector3.ONE * height * 0.12, leaf_color.darkened(0.2), true)
			for i in 8:
				var a := TAU * i / 8.0
				var leaf := MeshInstance3D.new()
				var m := BoxMesh.new()
				m.size = Vector3(height * 0.05, height * 0.012, height * 0.34)
				m.material = BlockProp.material_for(leaf_color)
				leaf.mesh = m
				leaf.position = top + Vector3(sin(a), -0.35, cos(a)) * height * 0.15
				leaf.rotation = Vector3(0.45, a, 0.0)
				_parts.add_child(leaf)
		Kind.BAMBOO:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(position.x * 13.0 + position.z * 7.0)
			for i in 9:
				var off := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)) * height * 0.07
				var h := height * rng.randf_range(0.7, 1.0)
				var stalk := _add_cylinder(off, height * 0.012, h, leaf_color.lightened(0.15), i < 3)
				stalk.rotation = Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
			_add_sphere(Vector3(0, height * 0.82, 0), Vector3(height * 0.35, height * 0.3, height * 0.35), leaf_color, true)


func _add_cylinder(base: Vector3, radius: float, h: float, c: Color, collide: bool) -> Node3D:
	var holder := Node3D.new()
	holder.position = base
	_parts.add_child(holder)
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius * 0.8
	m.bottom_radius = radius
	m.height = h
	m.radial_segments = 8
	m.material = BlockProp.material_for(c)
	mi.mesh = m
	mi.position = Vector3(0, h * 0.5, 0)
	holder.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = radius
		s.height = h
		cs.shape = s
		cs.position = base + Vector3(0, h * 0.5, 0)
		add_child(cs, false, Node.INTERNAL_MODE_FRONT)
		_shapes.append(cs)
	return holder


func _add_sphere(center: Vector3, dims: Vector3, c: Color, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = dims.x * 0.5
	m.height = dims.y
	m.radial_segments = 12
	m.rings = 6
	m.material = BlockProp.material_for(c)
	mi.mesh = m
	mi.position = center
	_parts.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = minf(dims.x, dims.y) * 0.45
		cs.shape = s
		cs.position = center
		add_child(cs, false, Node.INTERNAL_MODE_FRONT)
		_shapes.append(cs)
