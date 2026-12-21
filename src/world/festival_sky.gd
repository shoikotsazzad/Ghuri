class_name FestivalSky
extends Node3D
## A festival's sky: far kites over the roofs or the fields, each on a thin string, bobbing in
## the wind. Two draw calls (all the kites, all the strings), moved in the vertex shaders. They
## are looks only: no physics, and they never come near the fight.

const KiteMesh := preload("res://src/kite/kite_mesh.gd")
const KITE_SHADER := preload("res://src/world/festival_kite.gdshader")
const STRING_SHADER := preload("res://src/world/festival_string.gdshader")
## The shader's palette: 8 sets of paper (body, top, tail).
const MAX_SETS := 8
const STRING_STEPS := 12

var kite_count := 0


## Fly `count` kites around the downwind side of the location's player spot, in the paper
## colours `colors` (threes: body, top, tail), faded into the haze of `look`.
func build(location: Location, colors: PackedColorArray, count: int, calendar: FestivalCalendar,
		look: LookSettings) -> void:
	kite_count = count
	var heading := deg_to_rad(location.wind_settings.blow_toward_deg) if location.wind_settings else 0.0
	var down := Vector3(sin(heading), 0.0, -cos(heading))
	var side := Vector3.UP.cross(-down)
	var eye := location.player_spot.global_position + Vector3.UP * 1.5
	var sets := clampi(colors.size() / 3, 1, MAX_SETS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20

	var kites := _multimesh(_kite_mesh(), count)
	var strings := _multimesh(_string_mesh(), count)
	for i in count:
		# Spread evenly round the view with some jitter, so they never clump.
		var bearing := deg_to_rad(calendar.sky_spread_deg) * ((i + rng.randf()) / count * 2.0 - 1.0)
		var dist := rng.randf_range(calendar.sky_distance.x, calendar.sky_distance.y)
		var elev := deg_to_rad(rng.randf_range(calendar.sky_elevation_deg.x, calendar.sky_elevation_deg.y))
		var flat := down * cos(bearing) + side * sin(bearing)
		var pos := eye + (flat * cos(elev) + Vector3.UP * sin(elev)) * dist
		var size := dist * rng.randf_range(calendar.sky_size.x, calendar.sky_size.y)
		var data := Color(rng.randf(), float(i % sets), size, dist * 0.012)
		# The kite faces its flyer (upwind). The basis is upright, so the shader's bob is the
		# same in the kite's space and the string's.
		kites.set_instance_transform(i, Transform3D(Basis(side, Vector3.UP, -down).scaled(Vector3.ONE * size), pos))
		kites.set_instance_custom_data(i, data)
		# The string: y runs along it from the roof to the kite, x is its sag.
		var foot := pos - down * (pos.y - location.global_position.y) * 0.6
		foot.y = location.global_position.y + 2.0
		strings.set_instance_transform(i, Transform3D(
			Basis(Vector3.DOWN * dist * 0.03, pos - foot, side), foot))
		strings.set_instance_custom_data(i, data)

	var kite_mat := ShaderMaterial.new()
	kite_mat.shader = KITE_SHADER
	var palette := PackedVector3Array()
	for i in MAX_SETS * 3:
		var c := colors[i % (sets * 3)].srgb_to_linear()
		palette.append(Vector3(c.r, c.g, c.b))
	kite_mat.set_shader_parameter("palette", palette)
	if look:
		kite_mat.set_shader_parameter("haze_color", look.horizon_color)
		kite_mat.set_shader_parameter("haze", look.fog_max * calendar.sky_haze)
	var string_mat := ShaderMaterial.new()
	string_mat.shader = STRING_SHADER
	string_mat.set_shader_parameter("side", side)
	_show(kites, kite_mat, "Kites")
	_show(strings, string_mat, "Strings")


func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	return mm


func _show(mm: MultiMesh, material: Material, node_name: String) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves them, so leave room round the box used for culling.
	node.extra_cull_margin = 20.0
	add_child(node)


## The game's own kite shape as one surface. UV.x says which paper a
## triangle is: 0 body, 1 top, 2 tail, 3 the dark sticks and edge.
static func _kite_mesh() -> ArrayMesh:
	var src := KiteMesh.build(1.0, 1.0, Color.WHITE, Color.WHITE, Color.WHITE, Color.BLACK, Color.BLACK, 0.06)
	var which := [1.0, 0.0, 2.0, 3.0, 3.0]
	var points := PackedVector3Array()
	var parts := PackedVector2Array()
	for s in src.get_surface_count():
		var tris: PackedVector3Array = src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for p in tris:
			points.append(p)
			parts.append(Vector2(which[s], 0.0))
	return _mesh(Mesh.PRIMITIVE_TRIANGLES, points, parts)


## One string, 0..1 along y, sagging toward x. UV.y is how far up it is.
static func _string_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var parts := PackedVector2Array()
	for i in STRING_STEPS + 1:
		var t := float(i) / STRING_STEPS
		points.append(Vector3(4.0 * t * (1.0 - t), t, 0.0))
		parts.append(Vector2(0.0, t))
	return _mesh(Mesh.PRIMITIVE_LINE_STRIP, points, parts)


static func _mesh(primitive: Mesh.PrimitiveType, points: PackedVector3Array, uv: PackedVector2Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(primitive, arrays)
	return mesh
