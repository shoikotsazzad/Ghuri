class_name PowerLines
extends MeshInstance3D
## The wires along the street for the Power Line Warning mission: two per span, hung from the
## ends of the existing poles' cross-arms (the location's "PoleArm*" blocks) with a sag in the
## middle, drawn as thin tubes in one mesh. It also answers how close a point is to them.
## Only the mission adds them (a normal match has bare poles).

const TUBE_SIDES := 4
const SPAN_STEPS := 14

## Each wire: {"a": Vector3, "b": Vector3, "sag": float}.
var wires: Array[Dictionary] = []
## Everything within this of a wire is inside `_reach_box` (set by build()).
var _reach_box := AABB()


## Hang the wires between the location's pole arms, in order along the street. False when the
## location has fewer than two.
func build(location: Node3D, settings: SafetySettings, reach: float) -> bool:
	var arms: Array[Node3D] = []
	for n in location.find_children("PoleArm*", "", true, false):
		if n is Node3D and n.get("size") is Vector3:
			arms.append(n as Node3D)
	if arms.size() < 2:
		return false
	arms.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.z < b.global_position.z)
	wires.clear()
	for i in arms.size() - 1:
		for side: float in [-1.0, 1.0]:
			wires.append({"a": _wire_end(arms[i], side, settings), "b": _wire_end(arms[i + 1], side, settings),
				"sag": settings.wire_sag})
	var box := AABB(wires[0]["a"], Vector3.ZERO)
	for w in wires:
		box = box.expand(w["a"]).expand(w["b"])
	box.position.y -= settings.wire_sag
	box.size.y += settings.wire_sag
	_reach_box = box.grow(reach)
	mesh = _tubes(settings.wire_radius)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = settings.wire_color
	mat.roughness = 0.7
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED  # thin tubes: no need to get the winding right
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


## The point on wire `w` at `t` (0 at one pole, 1 at the next).
static func wire_point(w: Dictionary, t: float) -> Vector3:
	return (w["a"] as Vector3).lerp(w["b"], t) + Vector3.DOWN * float(w["sag"]) * 4.0 * t * (1.0 - t)


## Distance from `p` to the nearest wire, m (INF when it is far off).
func distance_to(p: Vector3) -> float:
	if not _reach_box.has_point(p):
		return INF
	var best := INF
	for w in wires:
		var a: Vector3 = w["a"]
		var ab: Vector3 = (w["b"] as Vector3) - a
		var flat := Vector2(ab.x, ab.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(flat) / maxf(flat.length_squared(), 1e-6), 0.0, 1.0)
		best = minf(best, p.distance_to(wire_point(w, t)))
	return best


## The nearest any of `points` comes to a wire, m (INF when all are far off).
func nearest(points: PackedVector3Array) -> float:
	var best := INF
	for p in points:
		best = minf(best, distance_to(p))
	return best


func _wire_end(arm: Node3D, side: float, settings: SafetySettings) -> Vector3:
	var size: Vector3 = arm.get("size")
	var along := arm.global_basis.x.normalized()
	var top := size.y + settings.wire_radius
	return arm.global_position + along * side * (size.x * 0.5 - settings.wire_inset) + Vector3.UP * top


## One mesh of thin tubes along every wire.
func _tubes(radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w in wires:
		var rings: Array[PackedVector3Array] = []
		for s in SPAN_STEPS + 1:
			var t := float(s) / SPAN_STEPS
			var c := wire_point(w, t)
			var ahead := wire_point(w, minf(t + 0.01, 1.0)) - wire_point(w, maxf(t - 0.01, 0.0))
			var side := ahead.cross(Vector3.UP).normalized()
			var up := side.cross(ahead).normalized()
			var ring := PackedVector3Array()
			for k in TUBE_SIDES:
				var ang := TAU * k / TUBE_SIDES
				ring.append(c + (side * cos(ang) + up * sin(ang)) * radius)
			rings.append(ring)
		for s in SPAN_STEPS:
			for k in TUBE_SIDES:
				var k2 := (k + 1) % TUBE_SIDES
				var a := rings[s][k]
				var b := rings[s][k2]
				var c := rings[s + 1][k2]
				var d := rings[s + 1][k]
				var n := (a + b - rings[s][(k + 2) % TUBE_SIDES] - rings[s][(k + 3) % TUBE_SIDES]).normalized()
				for v in [a, b, c, a, c, d]:
					st.set_normal(n)
					st.add_vertex(v)
	return st.commit()
