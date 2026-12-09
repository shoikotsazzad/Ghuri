@tool
class_name BlockProp
extends StaticBody3D
## Placeholder solid: a coloured primitive with a matching collision shape.
## The origin is the bottom centre (spheres are centred), so props sit on the
## surface they are placed on. Generated children are internal, not saved.

enum Kind { BOX, CYLINDER, CONE, PRISM, SPHERE }

@export var kind: Kind = Kind.BOX:
	set(value):
		kind = value
		_rebuild()
## Width (x), height (y), depth (z), m. Cylinders, cones and spheres use x as diameter.
@export var size := Vector3(4, 4, 4):
	set(value):
		size = value
		_rebuild()
@export var color := Color(0.82, 0.78, 0.72):
	set(value):
		color = value
		_rebuild()
@export var has_collision := true:
	set(value):
		has_collision = value
		_rebuild()
@export var cast_shadow := true:
	set(value):
		cast_shadow = value
		_rebuild()
## Soft dark ring on the surface around the prop's base (fake ambient occlusion).
## Spheres never get one. Turn it off for slabs, roofs and things that don't touch a floor.
@export var contact_shadow := true:
	set(value):
		contact_shadow = value
		_rebuild()
## How far the contact shadow reaches past the prop's footprint, m.
@export_range(0.05, 10.0, 0.05) var contact_spread := 0.6:
	set(value):
		contact_spread = value
		_rebuild()

## Contact shadows float this far above the surface so they don't flicker into it, m.
const CONTACT_LIFT := 0.04

static var _materials: Dictionary = {}

var _mesh_instance: MeshInstance3D
var _collision: CollisionShape3D
var _contact: ContactShadow


func _ready() -> void:
	_rebuild()


static func material_for(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.95
		m.metallic_specular = 0.12
		_materials[key] = m
	return _materials[key]


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		add_child(_mesh_instance, false, Node.INTERNAL_MODE_FRONT)
		_collision = CollisionShape3D.new()
		add_child(_collision, false, Node.INTERNAL_MODE_FRONT)
	var offset := Vector3(0.0, size.y * 0.5, 0.0)
	var mesh: PrimitiveMesh
	var shape: Shape3D
	match kind:
		Kind.BOX:
			var m := BoxMesh.new()
			m.size = size
			mesh = m
			var s := BoxShape3D.new()
			s.size = size
			shape = s
		Kind.CYLINDER, Kind.CONE:
			var m := CylinderMesh.new()
			m.bottom_radius = size.x * 0.5
			m.top_radius = 0.0 if kind == Kind.CONE else size.x * 0.5
			m.height = size.y
			m.radial_segments = 12 if kind == Kind.CONE else 16
			mesh = m
			var s := CylinderShape3D.new()
			s.radius = size.x * (0.3 if kind == Kind.CONE else 0.5)
			s.height = size.y
			shape = s
		Kind.PRISM:
			var m := PrismMesh.new()
			m.size = size
			mesh = m
			var s := ConvexPolygonShape3D.new()
			var hx := size.x * 0.5
			var hy := size.y * 0.5
			var hz := size.z * 0.5
			s.points = PackedVector3Array([
				Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(0, hy, -hz),
				Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(0, hy, hz)])
			shape = s
		Kind.SPHERE:
			var m := SphereMesh.new()
			m.radius = size.x * 0.5
			m.height = size.y
			m.radial_segments = 16
			m.rings = 8
			mesh = m
			var s := SphereShape3D.new()
			s.radius = minf(size.x, size.y) * 0.5
			shape = s
			offset = Vector3.ZERO
	mesh.material = material_for(color)
	_mesh_instance.mesh = mesh
	_mesh_instance.position = offset
	_mesh_instance.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_collision.shape = shape
	_collision.position = offset
	_collision.disabled = not has_collision
	_update_contact()


func _update_contact() -> void:
	var wanted := contact_shadow and kind != Kind.SPHERE
	if not wanted:
		if _contact:
			_contact.queue_free()
			_contact = null
		return
	if _contact == null:
		_contact = ContactShadow.new()
		add_child(_contact, false, Node.INTERNAL_MODE_FRONT)
	_contact.position = Vector3(0, CONTACT_LIFT, 0)
	_contact.circle = kind == Kind.CYLINDER or kind == Kind.CONE
	_contact.size = Vector2(size.x, size.z)
	_contact.spread = contact_spread
