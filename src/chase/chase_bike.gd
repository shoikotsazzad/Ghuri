class_name ChaseBike
extends Node3D
## The bike a flyer rides in a chase: a placeholder built in code from simple shapes (a
## diamond frame in worn green paint, a swept handlebar, a saddle, a rear carrier, cranks and
## two spoked wheels), in the characters' toon shading with vertex colours. Three meshes: the
## frame and one per wheel, so it costs six draw calls with its outline. Local -Z is forward
## and the origin is on the ground under the pedals. The rider stands on the pedals
## (STAND_HEIGHT up) with both fists on the grips (grip_point()). Drawing only.

const TOON_SHADER := preload("res://src/characters/toon.gdshader")
const OUTLINE_SHADER := preload("res://src/characters/outline.gdshader")
# Sizes, m (geometry, not tuning): a 24-inch wheel bike, as boys ride round town.
const WHEEL_RADIUS := 0.31
const REAR_AXLE := Vector3(0.0, WHEEL_RADIUS, 0.46)
const FRONT_AXLE := Vector3(0.0, WHEEL_RADIUS, -0.53)
const PEDALS := Vector3(0.0, 0.27, 0.0)
const SEAT_TOP := Vector3(0.0, 0.76, 0.13)
const HEAD_TOP := Vector3(0.0, 0.84, -0.42)
const HEAD_BOTTOM := Vector3(0.0, 0.64, -0.46)
const BAR := Vector3(0.0, 0.97, -0.35)
const BAR_HALF := 0.27
## How far up the rider's feet are, standing on the pedals.
const STAND_HEIGHT := 0.29

@export var frame_color := Color("41604c")
@export var metal_color := Color("9a9890")
@export var rubber_color := Color("2b2729")
@export var saddle_color := Color("4a3428")
@export var outline_color := Color("3b3036")
@export_range(0.0, 0.02, 0.0005) var outline_width := 0.003

var _wheels: Array[MeshInstance3D] = []
var _turn := 0.0


func _ready() -> void:
	var mat := _material()
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	frame.mesh = _build_frame()
	frame.material_override = mat
	add_child(frame)
	for axle: Vector3 in [REAR_AXLE, FRONT_AXLE]:
		var w := MeshInstance3D.new()
		w.name = "Wheel"
		w.mesh = _build_wheel()
		w.material_override = mat
		w.position = axle
		add_child(w)
		_wheels.append(w)


## The bike rolled `distance` metres: the wheels turn.
func roll(distance: float) -> void:
	_turn = fmod(_turn - distance / WHEEL_RADIUS, TAU)
	for w in _wheels:
		w.basis = Basis(Vector3.RIGHT, _turn)


## The middle of a grip on the handlebar, world space: side -1 left, +1 right.
func grip_point(side: float) -> Vector3:
	return global_transform * (BAR + Vector3(side * (BAR_HALF - 0.04), 0.0, 0.05))


## The handlebar's direction (left to right), world space.
func bar_axis() -> Vector3:
	return global_basis.x.normalized()


func _material() -> ShaderMaterial:
	var toon := ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("use_vertex_color", true)
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", outline_color)
	outline.set_shader_parameter("width", outline_width)
	outline.set_shader_parameter("width_per_metre", outline_width * 0.08)
	toon.next_pass = outline
	return toon


func _build_frame() -> ArrayMesh:
	var m := _MeshBuilder.new()
	var tube := 0.018
	# The diamond: top tube, down tube, seat tube, then the stays to the back axle each side.
	m.tube(SEAT_TOP + Vector3(0, -0.02, 0), HEAD_TOP + Vector3(0, -0.03, 0), tube, frame_color)
	m.tube(PEDALS, HEAD_BOTTOM, tube * 1.15, frame_color)
	m.tube(PEDALS, SEAT_TOP, tube, frame_color)
	m.tube(HEAD_BOTTOM, HEAD_TOP, tube * 1.2, frame_color)
	for s: float in [-1.0, 1.0]:
		var axle := REAR_AXLE + Vector3(s * 0.05, 0, 0)
		m.tube(PEDALS + Vector3(s * 0.03, 0, 0), axle, tube * 0.7, frame_color)
		m.tube(SEAT_TOP + Vector3(s * 0.02, -0.03, 0), axle, tube * 0.65, frame_color)
		# The fork blades, and a mudguard stay.
		m.tube(HEAD_BOTTOM + Vector3(s * 0.035, 0, 0), FRONT_AXLE + Vector3(s * 0.05, 0, 0), tube * 0.75, frame_color)
	# Stem, swept-back handlebar and grips.
	var stem_top := BAR + Vector3(0, 0, -0.03)
	m.tube(HEAD_TOP, stem_top, 0.014, metal_color)
	for s: float in [-1.0, 1.0]:
		var bend := BAR + Vector3(s * 0.13, 0, -0.03)
		var end := BAR + Vector3(s * BAR_HALF, 0.0, 0.07)
		m.tube(stem_top, bend, 0.011, metal_color)
		m.tube(bend, end, 0.011, metal_color)
		var grip_in := BAR + Vector3(s * (BAR_HALF - 0.11), 0.0, 0.035)
		m.tube(grip_in, end + Vector3(s * 0.01, 0, 0.003), 0.017, rubber_color)
	# Seat post and saddle.
	m.tube(SEAT_TOP, SEAT_TOP + Vector3(0, 0.07, 0.015), 0.012, metal_color)
	m.box(Transform3D(Basis(Vector3.RIGHT, -0.08), SEAT_TOP + Vector3(0, 0.095, 0.03)), Vector3(0.13, 0.05, 0.24), saddle_color)
	# The rear carrier (every town bike has one) on two struts.
	var rack := REAR_AXLE + Vector3(0, WHEEL_RADIUS + 0.1, -0.02)
	m.box(Transform3D(Basis.IDENTITY, rack), Vector3(0.13, 0.015, 0.32), metal_color)
	for s: float in [-1.0, 1.0]:
		m.tube(REAR_AXLE + Vector3(s * 0.06, 0, 0), rack + Vector3(s * 0.06, 0, 0.12), 0.007, metal_color)
	# Chainring, cranks and pedals (level, the rider standing).
	m.ring(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), PEDALS + Vector3(0.06, 0, 0)), 0.085, 0.008, metal_color)
	for s: float in [-1.0, 1.0]:
		var foot := PEDALS + Vector3(s * 0.1, 0.0, s * 0.15)
		m.tube(PEDALS + Vector3(s * 0.07, 0, 0), foot, 0.01, metal_color)
		m.box(Transform3D(Basis.IDENTITY, foot + Vector3(s * 0.04, 0, 0)), Vector3(0.09, 0.02, 0.055), rubber_color)
	return m.commit()


func _build_wheel() -> ArrayMesh:
	var m := _MeshBuilder.new()
	var side := Basis(Vector3.FORWARD, PI * 0.5)  # the torus axis along X
	m.ring(Transform3D(side, Vector3.ZERO), WHEEL_RADIUS - 0.022, 0.022, rubber_color)
	m.ring(Transform3D(side, Vector3.ZERO), WHEEL_RADIUS - 0.05, 0.008, metal_color)
	m.tube(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.018, metal_color)
	for i in 10:
		var a := TAU * i / 10.0
		var x := 0.03 if i % 2 == 0 else -0.03
		m.tube(Vector3(x, 0, 0), Vector3(0.0, cos(a), sin(a)) * (WHEEL_RADIUS - 0.055), 0.0035, metal_color)
	return m.commit()


## Gathers shapes into one mesh with a colour on every vertex.
class _MeshBuilder:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func tube(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
		var axis := b - a
		var length := axis.length()
		if length < 1e-4:
			return
		var c := CylinderMesh.new()
		c.top_radius = radius
		c.bottom_radius = radius
		c.height = length
		c.radial_segments = 8
		c.rings = 1
		c.cap_top = false
		c.cap_bottom = false
		var y := axis / length
		var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		add(c, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), color)

	func box(xf: Transform3D, size: Vector3, color: Color) -> void:
		var bm := BoxMesh.new()
		bm.size = size
		add(bm, xf, color)

	func ring(xf: Transform3D, radius: float, thickness: float, color: Color) -> void:
		var t := TorusMesh.new()
		t.inner_radius = radius - thickness
		t.outer_radius = radius + thickness
		t.rings = 24
		t.ring_segments = 6
		add(t, xf, color)

	func add(mesh: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
		var arr := mesh.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base := verts.size()
		var nb := xf.basis.inverse().transposed()
		for i in v.size():
			verts.append(xf * v[i])
			normals.append((nb * n[i]).normalized())
			colors.append(color)
		for i in idx:
			indices.append(base + i)

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_COLOR] = colors
		arr[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return mesh
