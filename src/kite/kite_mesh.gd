extends RefCounted
## Builds the ghuri mesh: a diamond on its point with a curved bow, two-tone
## paper, a small triangular tail flap and bamboo sticks. The sail lies in the
## local XY plane; +Y is the nose, +Z is the front face (toward the flyer).

const BOW_STEPS := 10


static func build(w: float, h: float, body: Color, top: Color, tail: Color, stick: Color,
		outline := Color("3b3036"), outline_width := 0.0) -> ArrayMesh:
	var t := Vector3(0, 0.52 * h, 0)
	var r := Vector3(0.5 * w, 0.02 * h, 0)
	var b := Vector3(0, -0.48 * h, 0)
	var l := Vector3(-0.5 * w, 0.02 * h, 0)
	var bow_mid := Vector3(0, 0.24 * h, 0)
	var bow := PackedVector3Array()
	for i in BOW_STEPS + 1:
		var s := float(i) / BOW_STEPS
		bow.append(l.lerp(bow_mid, s).lerp(bow_mid.lerp(r, s), s))

	var mesh := ArrayMesh.new()
	# Top cap: from the nose down to the bow.
	var top_tris := PackedVector3Array()
	for i in BOW_STEPS:
		top_tris.append_array([t, bow[i + 1], bow[i]])
	_add_surface(mesh, top_tris, _paper(top))
	# Body: from the bow down to the bottom corner.
	var body_tris := PackedVector3Array()
	for i in BOW_STEPS:
		body_tris.append_array([b, bow[i], bow[i + 1]])
	_add_surface(mesh, body_tris, _paper(body))
	# Tail flap.
	var lift := Vector3(0, 0.03 * h, 0.001)
	_add_surface(mesh, PackedVector3Array([
		b + lift, b + Vector3(0.13 * w, -0.17 * h, 0.001), b + Vector3(-0.13 * w, -0.17 * h, 0.001)]), _paper(tail))
	# Sticks: spine and bow as thin strips just in front of the paper.
	var sticks := PackedVector3Array()
	var half := 0.008 * w
	var front := Vector3(0, 0, 0.006)
	sticks.append_array(_strip(t + front, b + front, half))
	for i in BOW_STEPS:
		sticks.append_array(_strip(bow[i] + front, bow[i + 1] + front, half))
	_add_surface(mesh, sticks, _paper(stick, 0.0))
	# Border string around the sail: a dark edge so the kite holds its shape against bright haze.
	if outline_width > 0.0:
		var edge := PackedVector3Array()
		var ow := outline_width * w * 0.5
		var lift_front := Vector3(0, 0, 0.004)
		var corners := [t, r, b, l]
		for i in 4:
			var a: Vector3 = corners[i]
			var c: Vector3 = corners[(i + 1) % 4]
			# Inset toward the centre so the border sits on the paper edge.
			var inward := (-(a + c) * 0.5).normalized() * ow
			edge.append_array(_strip(a + inward + lift_front, c + inward + lift_front, ow))
		_add_surface(mesh, edge, _paper(outline, 0.0))
	return mesh


static func _strip(a: Vector3, b: Vector3, half: float) -> PackedVector3Array:
	var side := (b - a).cross(Vector3.BACK).normalized() * half
	return PackedVector3Array([a - side, b - side, b + side, a - side, b + side, a + side])


static func _add_surface(mesh: ArrayMesh, tris: PackedVector3Array, mat: Material) -> void:
	var normals := PackedVector3Array()
	normals.resize(tris.size())
	normals.fill(Vector3.BACK)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tris
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


static func _paper(c: Color, glow := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		# Thin paper glows a little when backlit by the sky.
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m
