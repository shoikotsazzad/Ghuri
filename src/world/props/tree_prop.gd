@tool
class_name TreeProp
extends StaticBody3D
## A procedural tree: a round canopy tree (mango/banyan), a palm (narikel), or a
## bamboo clump. The trunk and branches are tapered tubes with a bark texture; the
## leaves are alpha-cutout cards painted by tools/textures/make_foliage.py. Both
## sway in the wind (sway.gdshaderinc). The shape is seeded from the tree's
## position, so every tree differs but stays the same between runs.
## Kites crash into the trunk and canopy: the collision shapes are simple and
## don't depend on the drawn shape.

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
## Palette colour of the leaves (the painted texture is multiplied by it).
@export var leaf_color := Color(0.25, 0.42, 0.16):
	set(value):
		leaf_color = value
		_rebuild()
@export var trunk_color := Color(0.36, 0.26, 0.18):
	set(value):
		trunk_color = value
		_rebuild()
## Shape variation. 0 = derived from the position.
@export var shape_seed := 0:
	set(value):
		shape_seed = value
		_rebuild()
## How far the top leans in full wind, as a fraction of the height.
@export_range(0.0, 0.2, 0.001) var sway := 0.025:
	set(value):
		sway = value
		_rebuild()
## Beyond this distance from the camera the tree draws its far version: half the leaf cards
## (each a little bigger), m. 0 = always the full tree.
@export_range(0.0, 300.0, 1.0) var lod_distance := 45.0:
	set(value):
		lod_distance = value
		_rebuild()
## Extra lean in a gust, as a fraction of the height (bamboo bends far; a mango crown hardly).
@export_range(0.0, 0.1, 0.001) var gust_lean := -1.0:
	set(value):
		gust_lean = value
		_rebuild()
## Soft dark patch on the ground under the canopy (fake ambient occlusion).
@export var contact_shadow := true:
	set(value):
		contact_shadow = value
		_rebuild()

const FOLIAGE_SHADER := preload("res://src/world/props/foliage.gdshader")
const BARK_SHADER := preload("res://src/world/props/bark.gdshader")
const LEAF_TEX := preload("res://assets/textures/foliage/leaves_broad.png")
const FROND_TEX := preload("res://assets/textures/foliage/palm_frond.png")
const BAMBOO_TEX := preload("res://assets/textures/foliage/bamboo_leaves.png")
const BARK_TEX := preload("res://assets/textures/bark014_color.jpg")
const BARK_NORMAL := preload("res://assets/textures/bark014_normal.jpg")

var _parts: Node3D
var _shapes: Array[CollisionShape3D] = []
var _rng := RandomNumberGenerator.new()
var _bark: SurfaceTool
var _leaves: SurfaceTool
## The far version's leaves: every other card, bigger, and every frond.
var _far: SurfaceTool
var _cards := 0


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
	_rng.seed = shape_seed if shape_seed != 0 else int(position.x * 131.0 + position.z * 71.0 + height * 17.0)
	if contact_shadow:
		var blob := ContactShadow.new()
		blob.circle = true
		blob.size = Vector2(height * 0.08, height * 0.08)
		blob.spread = height * (0.3 if kind == Kind.ROUND else 0.16)
		blob.strength = 0.7
		blob.position = Vector3(0, BlockProp.CONTACT_LIFT, 0)
		_parts.add_child(blob)
	_bark = SurfaceTool.new()
	_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_leaves = SurfaceTool.new()
	_leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	_far = SurfaceTool.new()
	_far.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cards = 0
	var leaf_tex: Texture2D = LEAF_TEX
	var bamboo := false
	match kind:
		Kind.ROUND:
			_build_round()
		Kind.PALM:
			_build_palm()
			leaf_tex = FROND_TEX
		Kind.BAMBOO:
			_build_bamboo()
			leaf_tex = BAMBOO_TEX
			bamboo = true
	_add_collision()
	_bark.generate_tangents()
	var bark_material := _bark_material(bamboo)
	var leaf_material := _leaf_material(leaf_tex)
	var near := _mesh(_leaves, bark_material, leaf_material)
	if lod_distance <= 0.0:
		return
	# Far away: half the leaf cards, and the switch has a margin so it doesn't flicker.
	near.visibility_range_end = lod_distance
	near.visibility_range_end_margin = 4.0
	var far := _mesh(_far, bark_material, leaf_material)
	far.visibility_range_begin = lod_distance
	far.visibility_range_begin_margin = 4.0


func _mesh(leaves: SurfaceTool, bark_material: Material, leaf_material: Material) -> MeshInstance3D:
	var mesh := _bark.commit()
	leaves.commit(mesh)
	mesh.surface_set_material(0, bark_material)
	mesh.surface_set_material(1, leaf_material)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_parts.add_child(mi)
	return mi


# --- Shapes ---------------------------------------------------------------------

func _build_round() -> void:
	var h := height
	var fork := h * _rng.randf_range(0.32, 0.42)
	var r0 := h * 0.034
	var lean := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)) * h * 0.03
	var top := Vector3(0, fork, 0) + lean
	_tube([Vector3.ZERO, Vector3(0, fork * 0.5, 0) + lean * 0.4, top], [r0 * 1.25, r0, r0 * 0.82], 7)
	var canopy_center := top + Vector3(0, h * 0.24, 0)
	var canopy_radius := h * 0.36
	var clumps: Array[Vector4] = []  # xyz centre, w radius
	var branches := _rng.randi_range(3, 5)
	var a0 := _rng.randf() * TAU
	for i in branches:
		var a := a0 + TAU * i / branches + _rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(a), 0, sin(a))
		var length := h * _rng.randf_range(0.3, 0.42)
		var up := _rng.randf_range(0.8, 1.35)
		var mid := top + (out * 0.45 + Vector3(0, up * 0.55, 0)) * length
		var tip := top + (out * 0.85 + Vector3(0, up * 0.75, 0)) * length
		_tube([top, mid, tip], [r0 * 0.6, r0 * 0.38, r0 * 0.16], 5)
		clumps.append(Vector4(tip.x, tip.y + h * 0.04, tip.z, h * _rng.randf_range(0.15, 0.21)))
		# a side branch from the middle
		var sa := a + _rng.randf_range(0.6, 1.1) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var stip := mid + (Vector3(cos(sa), 0, sin(sa)) * 0.6 + Vector3(0, 0.45, 0)) * length * 0.55
		_tube([mid, stip], [r0 * 0.3, r0 * 0.1], 4)
		clumps.append(Vector4(stip.x, stip.y + h * 0.02, stip.z, h * _rng.randf_range(0.12, 0.17)))
	# fill the top and the middle so the canopy reads as one irregular mass
	for i in 5:
		var p := canopy_center + Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(-0.1, 0.5), _rng.randf_range(-0.45, 0.45)) * canopy_radius
		clumps.append(Vector4(p.x, p.y, p.z, h * _rng.randf_range(0.16, 0.22)))
	for c in clumps:
		var centre := Vector3(c.x, c.y, c.z)
		var cards := int(16 + c.w * 4.0)
		for j in cards:
			var p := centre + _random_in_sphere() * c.w * 0.8
			var outward := (p - canopy_center).normalized()
			var n := (outward * 0.6 + _random_unit() * 0.7).normalized()
			_card(p, n, c.w * _rng.randf_range(1.3, 1.8), canopy_center, canopy_radius)


func _build_palm() -> void:
	var h := height
	var bend_dir := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized()
	var bend := h * _rng.randf_range(0.03, 0.09)
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var segs := 7
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(Vector3(0, h * 0.93 * t, 0) + bend_dir * bend * sin(t * PI * 0.85) * (0.3 + t))
		radii.append(h * lerpf(0.022, 0.014, t) * (1.25 if i == 0 else 1.0))
	_tube(pts, radii, 7)
	var crown := pts[segs]
	var fronds := _rng.randi_range(12, 16)
	var a0 := _rng.randf() * TAU
	for i in fronds:
		var a := a0 + TAU * i / fronds + _rng.randf_range(-0.2, 0.2)
		var rise := _rng.randf_range(-0.25, 0.75)  # some point up, some droop
		_frond(crown, Vector3(cos(a), 0, sin(a)), h * _rng.randf_range(0.26, 0.34), rise)


func _build_bamboo() -> void:
	var h := height
	var culms := _rng.randi_range(12, 18)
	var clump_r := clampf(h * 0.06, 0.4, 1.2)
	for i in culms:
		var a := _rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * clump_r * sqrt(_rng.randf())
		var out := Vector3(cos(a), 0, sin(a))
		var ch := h * _rng.randf_range(0.7, 1.0)
		var lean := _rng.randf_range(0.08, 0.3)
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		var segs := 6
		for k in segs + 1:
			var t := float(k) / segs
			pts.append(base + out * ch * lean * t * t + Vector3(0, ch * t, 0))
			radii.append(lerpf(0.045, 0.02, t))
		_tube(pts, radii, 5)
		# leaf sprays hang from the upper half
		for k in range(segs / 2, segs + 1):
			var p := pts[k]
			for m in 2:
				var n := (out * 0.7 + _random_unit() * 0.6 + Vector3(0, -0.2, 0)).normalized()
				_card(p + _random_in_sphere() * 0.4 + Vector3(0, -0.2, 0), n,
					_rng.randf_range(1.0, 1.5) * clampf(h / 9.0, 0.6, 1.4), Vector3(0, h * 0.7, 0), h * 0.4)


# --- Mesh pieces ----------------------------------------------------------------

## A tapered tube through `pts` with radius `radii` at each point, UVs in metres.
func _tube(pts: Array, radii: Array, sides: int) -> void:
	var rings: Array = []
	var dist := 0.0
	var prev_x := Vector3.RIGHT
	for i in pts.size():
		var p: Vector3 = pts[i]
		var dir: Vector3
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			dir = (pts[i + 1] - pts[i - 1]).normalized()
		if i > 0:
			dist += (pts[i] - pts[i - 1]).length()
		var x := (prev_x - dir * prev_x.dot(dir))
		if x.length_squared() < 1e-6:
			x = dir.cross(Vector3.FORWARD)
		x = x.normalized()
		prev_x = x
		var z := dir.cross(x)
		var r: float = radii[i]
		var ring: Array = []
		for s in sides + 1:
			var ang := TAU * s / sides
			var n := x * cos(ang) + z * sin(ang)
			ring.append([p + n * r, n, Vector2(float(s) / sides * TAU * r, dist)])
		rings.append(ring)
	for i in rings.size() - 1:
		var ra: Array = rings[i]
		var rb: Array = rings[i + 1]
		for s in sides:
			var quad := [ra[s], rb[s], rb[s + 1], ra[s], rb[s + 1], ra[s + 1]]
			for v in quad:
				var pos: Vector3 = v[0]
				var ao := clampf(0.55 + 0.45 * pos.y / maxf(height * 0.4, 0.5), 0.55, 1.0)
				_bark.set_color(Color(0, 0, ao, 1))
				_bark.set_normal(v[1])
				_bark.set_uv(v[2])
				_bark.add_vertex(pos)


## A square leaf card at `p` facing `n`, with normals bent out of the canopy.
func _card(p: Vector3, n: Vector3, size: float, centre: Vector3, radius: float) -> void:
	_cards += 1
	var spin := _rng.randf() * TAU
	var phase := _rng.randf()
	_card_into(_leaves, p, n, size, spin, phase, centre, radius)
	if _cards % 2 == 0:
		_card_into(_far, p, n, size * 1.4, spin, phase, centre, radius)


func _card_into(st: SurfaceTool, p: Vector3, n: Vector3, size: float, spin: float, phase: float,
		centre: Vector3, radius: float) -> void:
	var t := n.cross(Vector3.UP)
	if t.length_squared() < 1e-4:
		t = n.cross(Vector3.RIGHT)
	t = t.normalized()
	var b := n.cross(t).normalized()
	var u := (t * cos(spin) + b * sin(spin)) * size * 0.5
	var v := (b * cos(spin) - t * sin(spin)) * size * 0.5
	var corners := [p - u - v, p + u - v, p + u + v, p - u + v]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for idx: int in [0, 1, 2, 0, 2, 3]:
		var c: Vector3 = corners[idx]
		var outward := c - centre
		var dist := outward.length() / maxf(radius, 0.01)
		var normal := (outward.normalized() * 0.75 + n * 0.25).normalized()
		var ao := clampf(0.25 + 0.75 * dist + 0.15 * (c.y - centre.y) / maxf(radius, 0.01), 0.15, 1.0)
		st.set_color(Color(1.0, phase, ao, 1.0))
		st.set_normal(normal)
		st.set_uv(uvs[idx])
		st.add_vertex(c)


## A palm frond from `crown` going out along `out`: a strip folded into a V along
## its rachis, arching up then drooping under its own weight.
func _frond(crown: Vector3, out: Vector3, length: float, rise: float) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var width := length * 0.3
	var segs := 7
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var p := crown + out * length * t + Vector3.UP * length * (rise * 0.6 * t - 0.75 * t * t)
		var w := width * 0.5 * sin(PI * minf(t * 1.1 + 0.05, 1.0))
		var fold := Vector3.UP * w * 0.35
		rows.append([p - side * w - fold, p + Vector3.UP * 0.02, p + side * w - fold, t])
	var phase := _rng.randf()
	for i in segs:
		var ra: Array = rows[i]
		var rb: Array = rows[i + 1]
		var ta: float = ra[3]
		var tb: float = rb[3]
		for half in 2:
			var a0: Vector3 = ra[half]
			var a1: Vector3 = ra[half + 1]
			var b0: Vector3 = rb[half]
			var b1: Vector3 = rb[half + 1]
			var v0 := 0.5 * half
			var v1 := v0 + 0.5
			var verts := [[a0, Vector2(ta, v0)], [b0, Vector2(tb, v0)], [b1, Vector2(tb, v1)],
				[a0, Vector2(ta, v0)], [b1, Vector2(tb, v1)], [a1, Vector2(ta, v1)]]
			for vv: Array in verts:
				var pos: Vector3 = vv[0]
				var normal := ((pos - crown).normalized() * 0.5 + Vector3.UP * 0.6).normalized()
				var ao := clampf(0.45 + 0.55 * (pos - crown).length() / length, 0.4, 1.0)
				for st: SurfaceTool in [_leaves, _far]:
					st.set_color(Color(1.0, phase, ao, 1.0))
					st.set_normal(normal)
					st.set_uv(vv[1])
					st.add_vertex(pos)


# --- Collision (same shapes as the old placeholder trees) -----------------------

func _add_collision() -> void:
	var h := height
	match kind:
		Kind.ROUND:
			var trunk_h := h * 0.45
			_add_cylinder_shape(Vector3.ZERO, h * 0.035, trunk_h)
			_add_sphere_shape(Vector3(0, trunk_h + h * 0.22, 0), Vector3(h * 0.62, h * 0.5, h * 0.62))
		Kind.PALM:
			_add_cylinder_shape(Vector3.ZERO, h * 0.022, h * 0.94)
			_add_sphere_shape(Vector3(0, h * 0.94, 0), Vector3.ONE * h * 0.12)
		Kind.BAMBOO:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(position.x * 13.0 + position.z * 7.0)
			for i in 9:
				var off := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)) * h * 0.07
				var stalk_h := h * rng.randf_range(0.7, 1.0)
				rng.randf_range(-0.12, 0.12)
				rng.randf_range(-0.12, 0.12)
				if i < 3:
					_add_cylinder_shape(off, h * 0.012, stalk_h)
			_add_sphere_shape(Vector3(0, h * 0.82, 0), Vector3(h * 0.35, h * 0.3, h * 0.35))


func _add_cylinder_shape(base: Vector3, radius: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = h
	cs.shape = s
	cs.position = base + Vector3(0, h * 0.5, 0)
	add_child(cs, false, Node.INTERNAL_MODE_FRONT)
	_shapes.append(cs)


func _add_sphere_shape(center: Vector3, dims: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = minf(dims.x, dims.y) * 0.45
	cs.shape = s
	cs.position = center
	add_child(cs, false, Node.INTERNAL_MODE_FRONT)
	_shapes.append(cs)


# --- Materials --------------------------------------------------------------------

func _leaf_material(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo_texture", tex)
	m.set_shader_parameter("tint", Color(leaf_color.r, leaf_color.g, leaf_color.b))
	m.set_shader_parameter("plant_height", height)
	m.set_shader_parameter("sway_amount", height * sway)
	m.set_shader_parameter("flutter", 0.06 if kind == Kind.ROUND else 0.1)
	m.set_shader_parameter("gust_lean", height * _gust_lean())
	m.set_shader_parameter("tint_gain", {Kind.ROUND: 1.45, Kind.PALM: 1.6, Kind.BAMBOO: 1.2}[kind])
	return m


func _bark_material(bamboo: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BARK_SHADER
	m.set_shader_parameter("albedo_texture", BARK_TEX)
	m.set_shader_parameter("normal_texture", BARK_NORMAL)
	m.set_shader_parameter("use_texture", not bamboo)
	var c := leaf_color.lightened(0.25) if bamboo else trunk_color
	m.set_shader_parameter("tint", Color(c.r, c.g, c.b))
	m.set_shader_parameter("tint_gain", 1.0 if bamboo else (1.4 if kind == Kind.PALM else 1.7))
	m.set_shader_parameter("node_spacing", 0.45 if bamboo else 0.0)
	m.set_shader_parameter("texture_scale", Vector2(1.5, 1.8) if kind == Kind.PALM else Vector2(1.2, 0.6))
	m.set_shader_parameter("plant_height", height)
	m.set_shader_parameter("sway_amount", height * sway)
	m.set_shader_parameter("gust_lean", height * _gust_lean())
	return m


## The gust lean for this kind of plant, unless set: bamboo bends far, palms stream, a round
## crown hardly moves.
func _gust_lean() -> float:
	if gust_lean >= 0.0:
		return gust_lean
	return {Kind.ROUND: 0.006, Kind.PALM: 0.014, Kind.BAMBOO: 0.03}[kind]


func _random_unit() -> Vector3:
	return _random_in_sphere().normalized()


func _random_in_sphere() -> Vector3:
	for i in 64:
		var p := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		if p.length_squared() <= 1.0 and p.length_squared() > 1e-4:
			return p
	return Vector3.UP
