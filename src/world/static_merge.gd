class_name StaticMerge
extends RefCounted
## Fewer draw calls for a location's blocks (the rooftop town has hundreds, in about 130
## colours): at run time every BlockProp's box and contact shadow is baked into one mesh per
## surface (dirt, plaster...), per chunk of the world, and the originals are hidden. Each
## vertex carries its block's colour and thin-wall flag (COLOR) and its height above the
## block's base and below its top (UV2), which surface.gdshader reads when `merged` is on, so
## the merged blocks look the same. Collision stays on the blocks; the editor shows them one
## by one. On macOS the OpenGL renderer runs through a translation layer where every draw call
## costs CPU time, so this matters most there.

## Walls thinner than this get chipped plaster (as surface.gdshader decides for single blocks).
const THIN_WALL := 0.6

static var _merged_materials: Dictionary = {}


## Merge the blocks under `root`, except `skip` and everything under it (a door that swings).
## `chunk`: size of a world chunk, m. Returns how many mesh parts were merged.
static func merge(root: Node3D, skip: Array[Node], chunk := 256.0) -> int:
	var groups := {}
	var merged := 0
	for block: BlockProp in _blocks(root, skip):
		var parts := block.merge_parts()
		var box: MeshInstance3D = parts.get("box")
		var contact: MeshInstance3D = parts.get("contact")
		if box and box.mesh and box.mesh.get_surface_count() == 1:
			_add(groups, box, merged_material(block.surface), chunk, block)
			merged += 1
		if contact and contact.mesh and contact.mesh.get_surface_count() == 1:
			var cm: Material = contact.material_override if contact.material_override else contact.mesh.surface_get_material(0)
			if cm:
				_add(groups, contact, cm, chunk, null)
				merged += 1
	var holder := Node3D.new()
	holder.name = "MergedBlocks"
	root.add_child(holder)
	for key: String in groups:
		var g: Dictionary = groups[key]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g["arrays"])
		am.surface_set_material(0, g["material"])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.cast_shadow = g["shadow"]
		holder.add_child(mi)
	return merged


## The material merged blocks of a surface share: the surface's own material reading its
## tint from the vertices (or, for plain colour, a material using the vertex colour).
static func merged_material(s: BlockProp.Surface) -> Material:
	if _merged_materials.has(s):
		return _merged_materials[s]
	var m: Material
	if s == BlockProp.Surface.PLAIN:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.vertex_color_is_srgb = false  # albedo_color isn't converted either
		plain.roughness = 0.95
		plain.metallic_specular = 0.12
		m = plain
	else:
		var sm := (load(BlockProp.SURFACE_MATERIALS[s]) as ShaderMaterial).duplicate() as ShaderMaterial
		sm.set_shader_parameter("merged", true)
		m = sm
	_merged_materials[s] = m
	return m


## Add one part to its group (by material, shadow and chunk). `block`: the block whose box this
## is (its colour and heights go into the vertices), or null for a contact shadow.
static func _add(groups: Dictionary, part: MeshInstance3D, mat: Material, chunk: float, block: BlockProp) -> void:
	var xf := part.global_transform
	var cell := Vector2i(floori(xf.origin.x / chunk), floori(xf.origin.z / chunk))
	var src := part.mesh.surface_get_arrays(0)
	var key := "%d|%d|%d|%s" % [mat.get_instance_id(), int(part.cast_shadow), _channels(src, block != null), cell]
	if not groups.has(key):
		groups[key] = {"material": mat, "shadow": part.cast_shadow, "arrays": _empty(src, block != null)}
	_append(groups[key]["arrays"], src, xf, block)
	part.visible = false


## Which channels a surface has, as bits (parts merge only with the same channels).
static func _channels(src: Array, tinted: bool) -> int:
	var bits := 0
	for i in Mesh.ARRAY_MAX:
		if src[i] != null:
			bits |= 1 << i
	if tinted:
		bits |= (1 << Mesh.ARRAY_COLOR) | (1 << Mesh.ARRAY_TEX_UV2)
	return bits


static func _blocks(root: Node, skip: Array[Node]) -> Array[BlockProp]:
	var out: Array[BlockProp] = []
	for c in root.get_children():
		if c in skip:
			continue
		if c is BlockProp:
			out.append(c)
		out.append_array(_blocks(c, skip))
	return out


## Empty arrays with the channels of `src` (plus colour and UV2 for tinted boxes).
static func _empty(src: Array, tinted: bool) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for i in Mesh.ARRAY_MAX:
		var wanted: bool = src[i] != null or (tinted and (i == Mesh.ARRAY_COLOR or i == Mesh.ARRAY_TEX_UV2))
		if not wanted:
			continue
		match i:
			Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL:
				out[i] = PackedVector3Array()
			Mesh.ARRAY_TANGENT:
				out[i] = PackedFloat32Array()
			Mesh.ARRAY_COLOR:
				out[i] = PackedColorArray()
			Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2:
				out[i] = PackedVector2Array()
	out[Mesh.ARRAY_INDEX] = PackedInt32Array()  # merged meshes are always indexed
	return out


## Add one surface's arrays, moved into world space by `xf`. A block's box also gets its
## colour (alpha 1 on a thin wall) and its heights above the base and below the top.
static func _append(dst: Array, src: Array, xf: Transform3D, block: BlockProp) -> void:
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var base := (dst[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var normal_basis := xf.basis.inverse().transposed()
	var v: PackedVector3Array = dst[Mesh.ARRAY_VERTEX]
	for p in verts:
		v.append(xf * p)
	dst[Mesh.ARRAY_VERTEX] = v
	if dst[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = dst[Mesh.ARRAY_NORMAL]
		for q: Vector3 in src[Mesh.ARRAY_NORMAL]:
			n.append((normal_basis * q).normalized())
		dst[Mesh.ARRAY_NORMAL] = n
	if dst[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = dst[Mesh.ARRAY_TANGENT]
		var st: PackedFloat32Array = src[Mesh.ARRAY_TANGENT]
		for i in range(0, st.size(), 4):
			var d := (xf.basis * Vector3(st[i], st[i + 1], st[i + 2])).normalized()
			t.append_array([d.x, d.y, d.z, st[i + 3]])
		dst[Mesh.ARRAY_TANGENT] = t
	if dst[Mesh.ARRAY_TEX_UV] != null:
		var uv: PackedVector2Array = dst[Mesh.ARRAY_TEX_UV]
		uv.append_array(src[Mesh.ARRAY_TEX_UV])
		dst[Mesh.ARRAY_TEX_UV] = uv
	if block:
		var thin := minf(block.size.x, block.size.z) < THIN_WALL
		var c := Color(block.color.r, block.color.g, block.color.b, 1.0 if thin else 0.0)
		var cols: PackedColorArray = dst[Mesh.ARRAY_COLOR]
		var uv2: PackedVector2Array = dst[Mesh.ARRAY_TEX_UV2]
		# The unit meshes are centred: y from -0.5 to 0.5, scaled to the block's height.
		for p in verts:
			cols.append(c)
			uv2.append(Vector2((p.y + 0.5) * block.size.y, (0.5 - p.y) * block.size.y))
		dst[Mesh.ARRAY_COLOR] = cols
		dst[Mesh.ARRAY_TEX_UV2] = uv2
	elif dst[Mesh.ARRAY_COLOR] != null:
		var cols2: PackedColorArray = dst[Mesh.ARRAY_COLOR]
		cols2.append_array(src[Mesh.ARRAY_COLOR])
		dst[Mesh.ARRAY_COLOR] = cols2
	var idx: PackedInt32Array = dst[Mesh.ARRAY_INDEX]
	if src[Mesh.ARRAY_INDEX] != null:
		for i: int in src[Mesh.ARRAY_INDEX]:
			idx.append(base + i)
	else:
		for i in verts.size():
			idx.append(base + i)
	dst[Mesh.ARRAY_INDEX] = idx
