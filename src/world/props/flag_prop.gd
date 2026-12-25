@tool
class_name FlagProp
extends Node3D
## A flag on a bamboo pole, for the roofs and the field. The cloth is a small grid moved by
## flag.gdshader from the live wind (the same wind_sway the trees read): it turns to the wind,
## droops in light air and flutters in gusts. Drawing only: no collision, no physics.
## The origin is the pole's foot.

const SHADER := preload("res://src/world/props/flag.gdshader")

## Pole height above the origin, m.
@export_range(0.5, 12.0, 0.05) var pole_height := 3.2:
	set(v):
		pole_height = v
		_queue_build()
## Pole radius, m.
@export_range(0.01, 0.1, 0.005) var pole_radius := 0.028:
	set(v):
		pole_radius = v
		_queue_build()
## Flag length (out from the pole) and height, m.
@export_range(0.2, 4.0, 0.05) var flag_length := 1.1:
	set(v):
		flag_length = v
		_queue_build()
@export_range(0.1, 3.0, 0.05) var flag_height := 0.66:
	set(v):
		flag_height = v
		_queue_build()
## Field and disc colours (faded: kites are the only saturated colours). A disc radius of 0
## makes a plain flag.
@export var field_color := Color("4d6e5a"):
	set(v):
		field_color = v
		_queue_build()
@export var disc_color := Color("a85446"):
	set(v):
		disc_color = v
		_queue_build()
@export_range(0.0, 0.4, 0.01) var disc_radius := 0.2:
	set(v):
		disc_radius = v
		_queue_build()
## Pole colour (weathered bamboo).
@export var pole_color := Color("8a7656"):
	set(v):
		pole_color = v
		_queue_build()
## How hard it flutters (1 = normal).
@export_range(0.0, 3.0, 0.05) var flutter := 1.0:
	set(v):
		flutter = v
		_queue_build()
## Grid size of the cloth (columns along the length, rows down the height).
@export_range(2, 32) var columns := 12:
	set(v):
		columns = v
		_queue_build()
@export_range(1, 16) var rows := 4:
	set(v):
		rows = v
		_queue_build()
## Hidden past this distance from the camera, m (0 = always drawn).
@export_range(0.0, 600.0, 1.0) var draw_distance := 220.0:
	set(v):
		draw_distance = v
		_queue_build()

var _pending := false


func _ready() -> void:
	_build()


func _queue_build() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_build.call_deferred()


func _build() -> void:
	_pending = false
	for c in get_children():
		if c.has_meta(&"flag_part"):
			remove_child(c)
			c.queue_free()
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = pole_radius * 0.8
	cyl.bottom_radius = pole_radius
	cyl.height = pole_height
	cyl.radial_segments = 6
	cyl.rings = 1
	var pm := StandardMaterial3D.new()
	pm.albedo_color = pole_color
	pm.roughness = 1.0
	cyl.material = pm
	pole.mesh = cyl
	pole.position.y = pole_height * 0.5
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_part(pole)

	var cloth := MeshInstance3D.new()
	cloth.mesh = _cloth_mesh()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"flag_length", flag_length)
	m.set_shader_parameter(&"flag_height", flag_height)
	m.set_shader_parameter(&"field_color", field_color)
	m.set_shader_parameter(&"disc_color", disc_color)
	m.set_shader_parameter(&"disc_radius", disc_radius)
	m.set_shader_parameter(&"flutter", flutter)
	cloth.material_override = m
	cloth.position = Vector3(0.0, pole_height - 0.04, 0.0)
	# A thin cloth moving in the vertex shader would shadow itself in stripes; flags this small
	# need no shadow of their own.
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The vertex shader swings the cloth round the pole: keep it from being culled.
	cloth.custom_aabb = AABB(Vector3(-flag_length, -flag_length - flag_height, -flag_length),
		Vector3(flag_length * 2.0, flag_length + flag_height + 0.3, flag_length * 2.0))
	_part(cloth)
	if draw_distance > 0.0:
		for c in [pole, cloth]:
			(c as GeometryInstance3D).visibility_range_end = draw_distance
			(c as GeometryInstance3D).visibility_range_end_margin = 10.0


func _part(n: Node3D) -> void:
	n.set_meta(&"flag_part", true)
	add_child(n)  # not saved: built again on load


func _cloth_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in rows + 1:
		for i in columns + 1:
			var u := float(i) / columns
			var v := float(j) / rows
			verts.append(Vector3(u * flag_length, -v * flag_height, 0.0))
			uvs.append(Vector2(u, v))
			normals.append(Vector3(0.0, 0.0, 1.0))
	for j in rows:
		for i in columns:
			var a := j * (columns + 1) + i
			var b := a + 1
			var c := a + columns + 1
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
