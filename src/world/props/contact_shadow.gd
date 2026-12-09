@tool
class_name ContactShadow
extends MeshInstance3D
## Fake ambient occlusion: a soft dark ring lying flat on a surface. The
## Compatibility renderer has no screen-space AO, so props use this to sit on
## the ground. "Outside" darkens around a footprint (under a box, a tank or a
## person); "inside" darkens the inner edge of an area (a roof floor along its
## parapet). Colour and overall strength come from LookSettings via the Atmosphere.

## Footprint width (x) and depth (z), m. Round shapes use x as the diameter.
@export var size := Vector2(2, 2):
	set(value):
		size = value
		_rebuild()
## Round footprint (circle) instead of a rectangle.
@export var round := false:
	set(value):
		round = value
		_rebuild()
## How far the darkening reaches past the footprint edge, m.
@export_range(0.05, 20.0, 0.05) var spread := 0.6:
	set(value):
		spread = value
		_rebuild()
## Darken the inside edge of the area instead of the outside.
@export var inside := false:
	set(value):
		inside = value
		_rebuild()
## Strength of this ring, 0..1 (multiplied by the global contact strength).
@export_range(0.0, 1.0, 0.01) var strength := 1.0:
	set(value):
		strength = value
		_rebuild()

const SEGMENTS := 24
const CORNER_STEPS := 4

static var _material: ShaderMaterial


## Colour and strength for every contact shadow in the scene.
static func configure(color: Color, global_strength: float) -> void:
	shared_material().set_shader_parameter("shadow_color", color)
	shared_material().set_shader_parameter("strength", global_strength)


static func shared_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://src/world/props/contact_shadow.gdshader")
	return _material


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	if round:
		_build_round(verts, cols, hx)
	elif inside:
		_build_inside(verts, cols, hx, hz)
	else:
		_build_outside(verts, cols, hx, hz)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, shared_material())
	mesh = m


func _tri(verts: PackedVector3Array, cols: PackedColorArray, a: Vector3, b: Vector3, c: Vector3,
		aa: float, ab: float, ac: float) -> void:
	verts.append_array([a, b, c])
	cols.append_array([Color(1, 1, 1, aa * strength), Color(1, 1, 1, ab * strength), Color(1, 1, 1, ac * strength)])


func _build_round(verts: PackedVector3Array, cols: PackedColorArray, r: float) -> void:
	var r_in := r if not inside else maxf(r - spread, 0.0)
	var r_out := r + spread if not inside else r
	var a_in := 1.0 if not inside else 0.0
	var a_out := 0.0 if not inside else 1.0
	for i in SEGMENTS:
		var a0 := TAU * i / SEGMENTS
		var a1 := TAU * (i + 1) / SEGMENTS
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		if not inside:
			_tri(verts, cols, Vector3.ZERO, d1 * r_in, d0 * r_in, 1.0, 1.0, 1.0)
		_tri(verts, cols, d0 * r_in, d1 * r_in, d1 * r_out, a_in, a_in, a_out)
		_tri(verts, cols, d0 * r_in, d1 * r_out, d0 * r_out, a_in, a_out, a_out)


func _build_outside(verts: PackedVector3Array, cols: PackedColorArray, hx: float, hz: float) -> void:
	var c := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	# Footprint itself (hidden under solid props, visible under people).
	_tri(verts, cols, c[0], c[2], c[1], 1, 1, 1)
	_tri(verts, cols, c[0], c[3], c[2], 1, 1, 1)
	var normals := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]
	for i in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var n: Vector3 = normals[i]
		# Side band.
		_tri(verts, cols, a, a + n * spread, b + n * spread, 1, 0, 0)
		_tri(verts, cols, a, b + n * spread, b, 1, 0, 1)
		# Rounded corner fan at b, from this side's normal to the next side's.
		var n2: Vector3 = normals[(i + 1) % 4]
		for s in CORNER_STEPS:
			var d0 := n.slerp(n2, float(s) / CORNER_STEPS)
			var d1 := n.slerp(n2, float(s + 1) / CORNER_STEPS)
			_tri(verts, cols, b, b + d0 * spread, b + d1 * spread, 1, 0, 0)


func _build_inside(verts: PackedVector3Array, cols: PackedColorArray, hx: float, hz: float) -> void:
	var sx := minf(spread, hx)
	var sz := minf(spread, hz)
	var o := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	var i_ := [Vector3(-hx + sx, 0, -hz + sz), Vector3(hx - sx, 0, -hz + sz),
		Vector3(hx - sx, 0, hz - sz), Vector3(-hx + sx, 0, hz - sz)]
	for k in 4:
		var a: Vector3 = o[k]
		var b: Vector3 = o[(k + 1) % 4]
		var ia: Vector3 = i_[k]
		var ib: Vector3 = i_[(k + 1) % 4]
		_tri(verts, cols, a, b, ib, 1, 1, 0)
		_tri(verts, cols, a, ib, ia, 1, 0, 0)
