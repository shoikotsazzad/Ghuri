@tool
class_name ScatterProp
extends MultiMeshInstance3D
## Small ground detail scattered over a rectangle: stones or grass tufts.
## Everything is one MultiMesh (one draw call) with no collision, so it never
## touches gameplay. The rectangle is centred on the node and lies in its xz
## plane; place the node at the height of the surface it decorates.

enum Kind { STONES, DRY_GRASS, GREEN_GRASS }

@export var kind: Kind = Kind.STONES:
	set(value):
		kind = value
		_rebuild()
## Size of the rectangle (x, z), m.
@export var area := Vector2(20, 20):
	set(value):
		area = value
		_rebuild()
@export_range(1, 5000) var count := 100:
	set(value):
		count = value
		_rebuild()
## Only place items within this distance of the rectangle's edge, m (0 = anywhere).
@export_range(0.0, 50.0, 0.05) var border := 0.0:
	set(value):
		border = value
		_rebuild()
## Smallest and largest size, as a multiple of the base item (stone 0.3 m, tuft 0.45 m).
@export var scale_range := Vector2(0.6, 1.4):
	set(value):
		scale_range = value
		_rebuild()
## 0 spreads items evenly; 1 gathers them in patches.
@export_range(0.0, 1.0, 0.05) var clumping := 0.5:
	set(value):
		clumping = value
		_rebuild()
## Palette colour (stones are varied around it; grass multiplies its painted texture).
@export var color := Color(0.62, 0.56, 0.48):
	set(value):
		color = value
		_rebuild()
@export var shape_seed := 1:
	set(value):
		shape_seed = value
		_rebuild()

const STONE_SIZE := 0.3
const TUFT_HEIGHT := 0.45
const TUFT_WIDTH := 0.6
const GRASS_TEXTURES := {
	Kind.DRY_GRASS: preload("res://assets/textures/foliage/grass_dry.png"),
	Kind.GREEN_GRASS: preload("res://assets/textures/foliage/grass_green.png"),
}
const FOLIAGE_SHADER := preload("res://src/world/props/foliage.gdshader")

static var _stone_mesh: ArrayMesh
static var _tuft_mesh: ArrayMesh


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed * 7919 + kind
	var noise := FastNoiseLite.new()
	noise.seed = shape_seed
	noise.frequency = 0.12
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = kind == Kind.STONES
	mm.mesh = _stone() if kind == Kind.STONES else _tuft()
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var tries := 0
	var half := area * 0.5
	while xforms.size() < count and tries < count * 40:
		tries += 1
		var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
		if border > 0.0 and minf(half.x - absf(p.x), half.y - absf(p.y)) > border:
			continue
		var n := noise.get_noise_2d(p.x + global_position.x, p.y + global_position.z) * 0.5 + 0.5
		if rng.randf() > lerpf(1.0, smoothstep(0.35, 0.75, n), clumping):
			continue
		var s := rng.randf_range(scale_range.x, scale_range.y)
		var basis := Basis(Vector3.UP, rng.randf() * TAU)
		if kind == Kind.STONES:
			basis = basis * Basis.from_scale(Vector3(
				s * rng.randf_range(0.8, 1.3), s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.8, 1.3)))
			basis = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(),
				rng.randf_range(-0.15, 0.15)) * basis
			var shade := rng.randf_range(0.8, 1.15)
			colors.append(Color(color.r * shade, color.g * shade, color.b * shade * rng.randf_range(0.95, 1.05)))
		else:
			basis = basis.scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s))
		xforms.append(Transform3D(basis, Vector3(p.x, 0.0, p.y)))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	multimesh = mm
	material_override = _stone_material() if kind == Kind.STONES else _grass_material()


func _stone_material() -> Material:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.metallic_specular = 0.15
	return m


func _grass_material() -> Material:
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo_texture", GRASS_TEXTURES[kind])
	m.set_shader_parameter("tint", Color(color.r, color.g, color.b))
	m.set_shader_parameter("tint_gain", 1.5)
	m.set_shader_parameter("plant_height", TUFT_HEIGHT)
	m.set_shader_parameter("sway_amount", 0.08)
	m.set_shader_parameter("gust_lean", 0.12)
	m.set_shader_parameter("flutter", 0.02)
	m.set_shader_parameter("ao_floor", 0.55)
	m.set_shader_parameter("translucency", 0.2)
	m.set_shader_parameter("same_normal_both_sides", true)
	return m


## A lumpy, faceted rock about STONE_SIZE across, its base slightly below y = 0.
static func _stone() -> ArrayMesh:
	if _stone_mesh:
		return _stone_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 7
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Push each distinct vertex position in or out by the same amount (seams stay closed).
	var bump := {}
	for i in verts.size():
		var key := Vector3i((verts[i] * 1000.0).round())
		if not bump.has(key):
			bump[key] = rng.randf_range(0.78, 1.15)
		verts[i] = verts[i] * bump[key] * STONE_SIZE
		verts[i].y = verts[i].y * 0.75 + STONE_SIZE * 0.25
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# White vertex colour, so the per-instance colour comes through as is.
	st.set_color(Color.WHITE)
	for i in indices:
		st.add_vertex(verts[i])
	st.generate_normals()
	_stone_mesh = st.commit()
	return _stone_mesh


## Three crossed upright cards. Vertex colour as the foliage shader expects:
## r = flutter (tips only), g = phase, b = light (dark at the root).
static func _tuft() -> ArrayMesh:
	if _tuft_mesh:
		return _tuft_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in 3:
		var a := c * PI / 3.0 + 0.3
		var side := Vector3(cos(a), 0, sin(a)) * TUFT_WIDTH * 0.5
		var phase := c / 3.0
		var corners := [
			[-side, Vector2(0, 1), 0.0], [side, Vector2(1, 1), 0.0],
			[side + Vector3.UP * TUFT_HEIGHT, Vector2(1, 0), 1.0],
			[-side + Vector3.UP * TUFT_HEIGHT, Vector2(0, 0), 1.0]]
		for k in [0, 1, 2, 0, 2, 3]:
			var corner: Array = corners[k]
			var top: float = corner[2]
			# Normals lean up, so tufts light like the ground they grow from.
			var normal := (Vector3.UP * 3.0 + Vector3(sin(a), 0, -cos(a))).normalized()
			st.set_normal(normal)
			st.set_uv(corner[1])
			st.set_color(Color(top, phase, lerpf(0.2, 1.0, top)))
			st.add_vertex(corner[0] - Vector3.UP * 0.02)
	_tuft_mesh = st.commit()
	return _tuft_mesh
