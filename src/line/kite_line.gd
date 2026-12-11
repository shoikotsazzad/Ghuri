class_name KiteLine
extends Node3D
## The string: a Verlet particle chain with gravity and wind drag on every
## particle and distance constraints between neighbours (rope: resists stretch,
## not compression). Either end can be pinned (to the hand, to the kite bridle)
## or free (a cut piece). It is drawn as a camera-facing ribbon.
## The chain is used for rendering and line-vs-line contact; line tension
## itself is computed by the Flyer.

var settings: LineSettings
var color := Color(0.75, 0.10, 0.15)

## Particle positions (world space) and positions one step ago.
var points := PackedVector3Array()
var prev_points := PackedVector3Array()
## Rest length of one segment, m.
var segment_length := 1.0
var pin_start := true
var pin_end := true
## Where pinned ends are held. The owner updates these before simulate().
var start_anchor := Vector3.ZERO
var end_anchor := Vector3.ZERO
## Remaining strength while lines saw at each other (1 = fresh, 0 = cut).
var health := 1.0
## Seconds since this piece was cut loose (loose pieces fade out).
var loose_time := 0.0
## Near the flyer the string rests on the floor they stand on (a roof), not the ground.
var floor_center := Vector3.ZERO
## Horizontal radius around floor_center where that floor applies, m. 0 = off.
var floor_radius := 0.0
## Drawing only: points (world space) the string is drawn through in place of the
## pinned hand end: from the spool, into the fist and out between thumb and finger.
## The drawn string then starts at the last one and bends over to the simulated string
## (LineSettings.lead_blend_distance). Set every frame by the flyer's CharacterModel;
## empty = start at the pinned end. Simulation and line contact never see these.
var lead_points := PackedVector3Array()

var _mesh := ImmediateMesh.new()
var _mesh_instance := MeshInstance3D.new()
var _material := StandardMaterial3D.new()


func _init() -> void:
	top_level = true


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh_instance.mesh = _mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	add_child(_mesh_instance)


## Lay the string out straight from `a` to `b` with the given total rest length.
func setup(line_settings: LineSettings, line_color: Color, a: Vector3, b: Vector3, total_length: float) -> void:
	settings = line_settings
	color = line_color
	var n := settings.segments
	points.resize(n + 1)
	prev_points.resize(n + 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		points[i] = p
		prev_points[i] = p
	start_anchor = a
	end_anchor = b
	set_total_length(total_length)
	health = 1.0


func segment_count() -> int:
	return points.size() - 1


func set_total_length(total: float) -> void:
	segment_length = maxf(total * (1.0 + settings.visual_slack), 0.01) / maxf(segment_count(), 1)


## True while the string connects a hand to a kite (only these can fight).
func is_fighting() -> bool:
	return pin_start and pin_end


func simulate(dt: float) -> void:
	var n := segment_count()
	if n < 1:
		return
	var gravity := Vector3.DOWN * 9.8 * settings.string_gravity_scale
	var damping := settings.string_damping
	var coupling := settings.string_wind_coupling
	var dt2 := dt * dt
	for i in n + 1:
		if (i == 0 and pin_start) or (i == n and pin_end):
			# Pinned ends move with their anchor; remember where they were for velocity.
			prev_points[i] = points[i]
			continue
		var p := points[i]
		var step := (p - prev_points[i]) * damping
		var air := Wind.sample_at(p) - step / dt
		prev_points[i] = p
		points[i] = p + step + (gravity + air * coupling) * dt2
	for _iter in settings.constraint_iterations:
		if pin_start:
			points[0] = start_anchor
		if pin_end:
			points[n] = end_anchor
		for i in n:
			var a := points[i]
			var b := points[i + 1]
			var delta := b - a
			var d := delta.length()
			if d <= segment_length or d < 1e-6:
				continue
			var wa := 0.0 if (i == 0 and pin_start) else 1.0
			var wb := 0.0 if (i + 1 == n and pin_end) else 1.0
			var w := wa + wb
			if w == 0.0:
				continue
			var corr := delta * ((d - segment_length) / d / w)
			points[i] = a + corr * wa
			points[i + 1] = b - corr * wb
	if pin_start:
		points[0] = start_anchor
	if pin_end:
		points[n] = end_anchor
	var r2 := floor_radius * floor_radius
	for i in n + 1:
		var q := points[i]
		var lowest := 0.03
		if r2 > 0.0 and Vector2(q.x - floor_center.x, q.z - floor_center.z).length_squared() < r2:
			lowest = maxf(lowest, floor_center.y + 0.03)
		if q.y < lowest:
			q.y = lowest
			points[i] = q


## Velocity of a particle over the last step, m/s.
func point_velocity(i: int, dt: float) -> Vector3:
	return (points[i] - prev_points[i]) / dt


## Push the point at parameter t of segment `seg` by `delta`, spread over the two
## segment ends (pinned ends do not move). The contact is inelastic: velocity
## heading back against the push is removed, other motion is kept. Used to keep
## touching lines resting on each other.
func nudge(seg: int, t: float, delta: Vector3) -> void:
	var n := segment_count()
	var wa := (1.0 - t) * (0.0 if (seg == 0 and pin_start) else 1.0)
	var wb := t * (0.0 if (seg + 1 == n and pin_end) else 1.0)
	var norm := wa * wa + wb * wb
	if norm < 1e-6 or delta.length_squared() < 1e-12:
		return
	var dir := delta.normalized()
	_push(seg, delta * (wa / norm), dir)
	_push(seg + 1, delta * (wb / norm), dir)


func _push(i: int, move: Vector3, dir: Vector3) -> void:
	if move.length_squared() < 1e-14:
		return
	var step := points[i] - prev_points[i]
	step -= dir * minf(step.dot(dir), 0.0)
	points[i] = points[i] + move
	prev_points[i] = points[i] - step


## Online: draw this copy of the friend's line toward where their PC says it lies. `targets`
## run evenly from the hand end to the kite end; each free particle moves `weight` (0..1) of
## the way to its matching point. It moves without gaining speed, so the chain stays calm.
func pull_toward(targets: PackedVector3Array, weight: float) -> void:
	var n := segment_count()
	var m := targets.size() - 1
	if n < 1 or m < 1 or weight <= 0.0:
		return
	for i in n + 1:
		if (i == 0 and pin_start) or (i == n and pin_end):
			continue
		var f := float(i) / n * m
		var k := mini(int(f), m - 1)
		var move := (targets[k].lerp(targets[k + 1], f - k) - points[i]) * weight
		points[i] += move
		prev_points[i] += move


## The particles at `count` evenly spaced places from the hand end to the kite end (for
## sending the line's shape).
func sample_points(count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := segment_count()
	if n < 1 or count < 2:
		return out
	for k in count:
		var f := float(k) / (count - 1) * n
		var i := mini(int(f), n - 1)
		out.append(points[i].lerp(points[i + 1], f - i))
	return out


## Split the string at segment `seg`. This node keeps the start side (its end
## becomes free); a new KiteLine holding the end side (its start free) is
## returned. The caller adds it to the tree.
func cut_at(seg: int) -> KiteLine:
	var n := segment_count()
	seg = clampi(seg, 0, n - 1)
	var piece := KiteLine.new()
	piece.settings = settings
	piece.color = color
	piece.points = points.slice(seg + 1)
	piece.prev_points = prev_points.slice(seg + 1)
	piece.segment_length = segment_length
	piece.pin_start = false
	piece.pin_end = pin_end
	piece.end_anchor = end_anchor
	points = points.slice(0, seg + 1)
	prev_points = prev_points.slice(0, seg + 1)
	pin_end = false
	health = 0.0
	piece.health = 0.0
	return piece


func _process(_delta: float) -> void:
	refresh()


## Rebuild the drawn ribbon now (it also rebuilds every frame). The CharacterModel calls
## this after moving the lead points, so the string never lags a frame behind the hand.
func refresh() -> void:
	if not is_inside_tree():
		return
	_mesh.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null or points.size() < 2 or settings == null:
		return
	var cam_pos := cam.global_position
	var px := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var c := color
	if loose_time > 0.0:
		c.a = clampf(1.0 - (loose_time - 3.0) / 3.0, 0.0, 1.0)
	# What gets drawn: the lead points (spool, into the fist) in place of the pinned hand
	# end. The string's first stretch bends over to start where they end (out of the
	# fist) and merges into the simulated string further out.
	var draw := points
	if pin_start and not lead_points.is_empty():
		var last_lead := lead_points.size() - 1
		draw = lead_points.slice(0, last_lead)
		var shift := lead_points[last_lead] - points[0]
		var total := 0.0
		for i in range(1, points.size()):
			total += points[i].distance_to(points[i - 1])
		var blend := maxf(minf(settings.lead_blend_distance, total * 0.5), 0.001)
		var along := 0.0
		for i in points.size():
			if i > 0:
				along += points[i].distance_to(points[i - 1])
			draw.append(points[i] + shift * (1.0 - smoothstep(0.0, blend, along)))
	var last := draw.size() - 1
	var from_hand := 0.0
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i in draw.size():
		var p := draw[i]
		if i > 0:
			from_hand += p.distance_to(draw[i - 1])
		var tangent := draw[mini(i + 1, last)] - draw[maxi(i - 1, 0)]
		var to_cam := cam_pos - p
		var dist := to_cam.length()
		var side := tangent.cross(to_cam)
		if side.length_squared() < 1e-10:
			side = Vector3.RIGHT
		var width := settings.visual_width
		if pin_start and settings.hand_width_distance > 0.0:
			# Thread-thin in the fingers, full drawn width a little way out.
			width = lerpf(settings.hand_visual_width, settings.visual_width,
				smoothstep(0.0, settings.hand_width_distance, from_hand))
		var half := maxf(width, dist * px * settings.min_pixel_width) * 0.5
		side = side.normalized() * half
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(p + side)
		_mesh.surface_set_color(c)
		_mesh.surface_add_vertex(p - side)
	_mesh.surface_end()
