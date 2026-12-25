class_name KiteModel
extends RefCounted
## Builds a kite's mesh from its parts (docs/sprint3c-design.md): the paper sail with a
## slight billow, the bamboo spine, the bamboo bow bent back a little, the corner patches and
## the model's own marks (eyes, quarters, big corners, stars, lines), the two-leg thread
## bridle, the paper flap and the tail (ribbons or a bow chain), and the Festival Star's
## tassels. Sizes are real; the kite node draws the mesh bigger (KiteSettings.visual_scale).
##
## One surface, vertex coloured, with kite_paper.gdshader: COLOR.a is how much a part glows
## in the sun (paper yes, bamboo and thread no), UV.x how far down a tail part it is (the
## tail flutters), UV.y that strand's flutter phase.
##
## The sail lies in the local XY plane: +Y is the nose, +Z the front face (toward the flyer),
## +X the right wing. The billow and the bent bow push the paper back (-Z).

enum Model { CLASSIC, TWIN_EYES, FOUR_COLOURS, GREEN_CORNERS, FESTIVAL_STAR, NIGHT_HAWK }

## Bamboo and thread colours (the design notes).
const BAMBOO := Color("c9a86a")
const THREAD := Color("ede6d6")
const OUTLINE := Color("3b3036")
const SHADER := preload("res://src/kite/kite_paper.gdshader")
const TAILS: TailSettings = preload("res://tuning/tails.tres")
const BOW_STEPS := 16
const RINGS := 5
## The parts the gear check fits one by one (KiteAssembly); a look draws only those it has.
enum Part { SPINE = 1, BOW = 2, BRIDLE = 4, LINE = 8, TAIL = 16 }
const ALL_PARTS := 31
## The bit for each of KiteAssembly's parts.
const PART_BITS := {"spine": Part.SPINE, "bow": Part.BOW, "bridle": Part.BRIDLE, "line": Part.LINE,
	"tail": Part.TAIL}
## Where the corners and the bow's middle sit, as fractions of the height from the centre:
## nose, wing tips, bottom corner, bow middle. The Night Hawk has a sharper top.
const SHAPES := {
	Model.CLASSIC: [0.52, 0.02, -0.48, 0.24],
	Model.NIGHT_HAWK: [0.58, 0.06, -0.42, 0.30],
}
## The Festival Star's stars, as fractions of (width, height), all below the bow.
const STARS := [Vector2(-0.25, -0.03), Vector2(0.25, -0.03), Vector2(-0.12, -0.15),
	Vector2(0.12, -0.15), Vector2(-0.06, -0.30), Vector2(0.06, -0.30), Vector2(0.0, 0.40)]


## Everything the mesh is built from.
class Look:
	var model := 0
	var width := 1.5
	var height := 1.55
	var body := Color("d7263d")
	var top := Color("f6c431")
	var tail := Color("f6c431")
	## Transparent: a shade darker than the paper under the patch.
	var patch := Color(0, 0, 0, 0)
	var mark := Color(0, 0, 0, 0)
	var mark2 := Color(0, 0, 0, 0)
	var quarters := PackedColorArray()
	var stick := Color("c9a86a")
	## Spine and bow thickness, as a multiple of the standard frame's.
	var stick_width := 1.0
	var thread := Color("ede6d6")
	var outline := Color("3b3036")
	## The dark border string, as a fraction of the width (0: none).
	var outline_width := 0.0
	## The tail tied on (null: the paper flap).
	var tail_shape: KiteTail
	var bridle_height := 0.5
	var billow := 0.03
	var bend := 0.06
	## How much the paper glows in the sun (the Twin Eyes' thin paper more, the Night Hawk's
	## matt paper less).
	var glow := 0.7
	## 0: full colour. Up to 1: deep in shadow (locked kites in the shop).
	var shadow := 0.0
	## The parts drawn (Part bits). Without the tail only the paper flap shows.
	var parts := ALL_PARTS
	## A length of flying line drawn from the bridle's knot when the LINE part is on, m (0: none;
	## in flight the KiteLine is the line).
	var line_stub := 0.0
	var line_color := Color("ede6d6")

	func set_variant(v: KiteVariant) -> void:
		if v == null:
			return
		body = v.body_color
		top = v.top_color
		tail = v.tail_color
		patch = v.patch_color
		mark = v.mark_color
		mark2 = v.mark2_color
		quarters = v.quarters


## The look of a kite type (with its workshop build, if it is one): its size, model, colours
## (`second`: the next colourway, for player 2), frame and the tail it shows when not flying.
static func look_of(k: KiteType, second := false) -> Look:
	var look := Look.new()
	if k == null:
		return look
	var s := k.kite_settings
	if s:
		look.width = s.width
		look.height = s.height
		look.outline_width = s.outline_width
		look.bridle_height = s.bridle_height
		look.billow = s.billow_depth
		look.bend = s.bow_bend
	look.model = k.model
	look.set_variant(k.variant(second))
	look.stick = k.stick_color
	look.stick_width = k.stick_width
	look.glow = k.paper_glow
	look.tail_shape = k.shown_tail()
	return look


## The mesh for a look, with its material on.
static func build(look: Look, phase := 0.0) -> ArrayMesh:
	return KiteModel.new(look)._build(phase)


## A material for a kite's mesh (one each, so each kite's tail flutters in its own time).
static func material(look: Look, phase := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"glow", look.glow)
	m.set_shader_parameter(&"flutter", TAILS.flutter)
	m.set_shader_parameter(&"flutter_speed", TAILS.flutter_speed)
	m.set_shader_parameter(&"flutter_waves", TAILS.flutter_waves)
	m.set_shader_parameter(&"phase", phase)
	m.set_shader_parameter(&"trail_back", TAILS.trail_back)
	return m


var _look: Look
var _w := 1.5
var _h := 1.55
var _t := Vector2.ZERO
var _r := Vector2.ZERO
var _b := Vector2.ZERO
var _l := Vector2.ZERO
var _bow_mid := Vector2.ZERO
var _bow := PackedVector2Array()
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()


func _init(look: Look) -> void:
	_look = look
	_w = look.width
	_h = look.height
	var shape: Array = SHAPES.get(look.model, SHAPES[Model.CLASSIC])
	_t = Vector2(0.0, shape[0] * _h)
	_r = Vector2(0.5 * _w, shape[1] * _h)
	_b = Vector2(0.0, shape[2] * _h)
	_l = Vector2(-0.5 * _w, shape[1] * _h)
	_bow_mid = Vector2(0.0, shape[3] * _h)
	for i in BOW_STEPS + 1:
		var s := float(i) / BOW_STEPS
		_bow.append(_l.lerp(_bow_mid, s).lerp(_bow_mid.lerp(_r, s), s))


func _build(phase: float) -> ArrayMesh:
	_sail()
	_patches()
	_marks()
	_frame()
	_bridle()
	_line_stub()
	_border()
	_tail()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material(_look, phase))
	return mesh


# --- The sail's surface ------------------------------------------------------------

## Where the bow crosses this x, m.
func _bow_y(x: float) -> float:
	var s := clampf((x / (0.5 * _w) + 1.0) * 0.5, 0.0, 1.0)
	return (1.0 - s) * (1.0 - s) * _l.y + 2.0 * s * (1.0 - s) * _bow_mid.y + s * s * _r.y


## How far back the paper sits at (x, y): the bow bent back toward the wing tips, and a
## billow that is nothing on the edges, the spine and the bow.
func _depth(x: float, y: float) -> float:
	var hx := absf(x) / (0.5 * _w)
	var dy := y - _l.y
	var n := hx + (dy / maxf(_t.y - _l.y, 0.01) if dy > 0.0 else -dy / maxf(_l.y - _b.y, 0.01))
	var edge := clampf(1.0 - n, 0.0, 1.0)
	var spine := smoothstep(0.0, 0.12, hx)
	var bow := smoothstep(0.0, 0.08 * _h, absf(y - _bow_y(x)))
	return -(_look.billow * _w * 2.0 * edge * spine * bow + _look.bend * 0.5 * _w * hx * hx)


## A point on the paper, `front` metres in front of it.
func _on(p: Vector2, front := 0.0) -> Vector3:
	return Vector3(p.x, p.y, _depth(p.x, p.y) + front)


func _normal_at(p: Vector2) -> Vector3:
	var e := 0.01
	var dx := (_depth(p.x + e, p.y) - _depth(p.x - e, p.y)) / (2.0 * e)
	var dy := (_depth(p.x, p.y + e) - _depth(p.x, p.y - e)) / (2.0 * e)
	return Vector3(-dx, -dy, 1.0).normalized()


func _add(p: Vector3, n: Vector3, c: Color, glow: float, d := 0.0, phase := 0.0) -> void:
	_verts.append(p)
	_normals.append(n)
	var col := c.darkened(_look.shadow) if _look.shadow > 0.0 else c
	_colors.append(Color(col.r, col.g, col.b, glow))
	_uvs.append(Vector2(d, phase))


## A paper triangle lying on the sail.
func _paper_tri(a: Vector2, b: Vector2, c: Vector2, col: Color, front := 0.0) -> void:
	for p in [a, b, c]:
		_add(_on(p, front), _normal_at(p), col, 1.0)


## A flat shape on the sail (2D triangles), cut finer so it follows the billow.
func _decal(tris: PackedVector2Array, col: Color, front: float, steps := 2) -> void:
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var ab := (tris[k + 1] - a) / steps
		var ac := (tris[k + 2] - a) / steps
		for i in steps:
			for j in steps - i:
				var p := a + ab * i + ac * j
				_paper_tri(p, p + ab, p + ac, col, front)
				if i + j < steps - 1:
					_paper_tri(p + ab, p + ab + ac, p + ac, col, front)


func _sail() -> void:
	var quartered := _look.model == Model.FOUR_COLOURS and _look.quarters.size() >= 4
	var half := int(BOW_STEPS * 0.5)
	for i in BOW_STEPS:
		var top := _look.top
		var body := _look.body
		if quartered:
			top = _look.quarters[0] if i < half else _look.quarters[1]
			body = _look.quarters[2] if i < half else _look.quarters[3]
		_fan(_t, _bow[i], _bow[i + 1], top)
		_fan(_b, _bow[i + 1], _bow[i], body)


## One wedge of a fan from a corner out to the bow, in rings so it can billow.
func _fan(apex: Vector2, a: Vector2, b: Vector2, col: Color) -> void:
	for j in RINGS:
		var s0 := float(j) / RINGS
		var s1 := float(j + 1) / RINGS
		var a1 := apex.lerp(a, s1)
		var b1 := apex.lerp(b, s1)
		if j == 0:
			_paper_tri(apex, a1, b1, col)
		else:
			var a0 := apex.lerp(a, s0)
			var b0 := apex.lerp(b, s0)
			_paper_tri(a0, a1, b1, col)
			_paper_tri(a0, b1, b0, col)


# --- Patches and marks -------------------------------------------------------------

## A triangle over a corner, reaching `f` of the way along both its edges.
func _corner(c: Vector2, e1: Vector2, e2: Vector2, f: float) -> PackedVector2Array:
	return PackedVector2Array([c, c.lerp(e1, f), c.lerp(e2, f)])


func _patch_color(under: Color) -> Color:
	return _look.patch if _look.patch.a > 0.0 else under.darkened(0.14)


## The small paper patches that hold each corner to its stick.
func _patches() -> void:
	var f := 0.13
	var top := _look.quarters[0] if _look.model == Model.FOUR_COLOURS and _look.quarters.size() >= 4 else _look.top
	_decal(_corner(_t, _l, _r, f), _patch_color(top), 0.0015, 1)
	_decal(_corner(_b, _l, _r, f), _patch_color(_look.body), 0.0015, 1)
	if _look.model != Model.GREEN_CORNERS:
		_decal(_corner(_l, _t, _b, f), _patch_color(_look.body), 0.0015, 2)
		_decal(_corner(_r, _t, _b, f), _patch_color(_look.body), 0.0015, 2)


func _marks() -> void:
	match _look.model:
		Model.TWIN_EYES:
			var radius := minf(0.2, 0.145 * _w)
			for side: float in [-1.0, 1.0]:
				var cx := side * (radius + 0.025 * _w)
				var c := Vector2(cx, _bow_y(cx) - radius - 0.03 * _h)
				_disc(c, radius, _mark(_look.mark, _look.top), 0.0025)
				if _look.mark2.a > 0.0:
					_disc(c, radius * 0.42, _look.mark2, 0.0035)
		Model.GREEN_CORNERS:
			for c: Vector2 in [_l, _r]:
				var band := _corner(c, _t, _b, 0.40)
				var inner := _corner(c, _t, _b, 0.32)
				_decal(band, _mark(_look.mark2, _look.top), 0.002, 3)
				_decal(inner, _mark(_look.mark, _look.top), 0.003, 3)
		Model.FESTIVAL_STAR:
			var col := _mark(_look.mark, _look.top)
			for f: Vector2 in STARS:
				var c := Vector2(f.x * _w, f.y * _h)
				# The last star sits on the gold top in the body's colour.
				_star(c, 0.055, col if f.y < 0.3 else _look.body, 0.0025)
		Model.NIGHT_HAWK:
			var lw := 0.02 * _w
			_line_on([_t, _b], lw, _mark(_look.mark, Color("efe3c8")), 0.002, 10)
			_line_on(Array(_bow), lw, _mark(_look.mark2, _mark(_look.mark, Color("efe3c8"))), 0.0025, 1)


func _mark(c: Color, fallback: Color) -> Color:
	return c if c.a > 0.0 else fallback


func _disc(c: Vector2, radius: float, col: Color, front: float) -> void:
	var tris := PackedVector2Array()
	var n := 28
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		tris.append_array([c, c + Vector2(cos(a), sin(a)) * radius, c + Vector2(cos(b), sin(b)) * radius])
	_decal(tris, col, front, 2)


func _star(c: Vector2, radius: float, col: Color, front: float) -> void:
	var tris := PackedVector2Array()
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		var b := PI * 0.5 + TAU * (i + 1) / 10.0
		var ra := radius if i % 2 == 0 else radius * 0.42
		var rb := radius * 0.42 if i % 2 == 0 else radius
		tris.append_array([c, c + Vector2(cos(a), sin(a)) * ra, c + Vector2(cos(b), sin(b)) * rb])
	_decal(tris, col, front, 1)


## A painted line along points on the paper, each segment cut `steps` times.
func _line_on(points: Array, half: float, col: Color, front: float, steps := 1) -> void:
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var side := (b - a).orthogonal().normalized() * half
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			var q := a.lerp(b, float(k + 1) / steps)
			_paper_tri(p - side, q - side, q + side, col, front)
			_paper_tri(p - side, q + side, p + side, col, front)


# --- Bamboo, thread, border ----------------------------------------------------------

## A square tube along 3D points (bamboo or thread): no glow, no flutter.
func _tube(points: Array, radius: float, col: Color, glow := 0.0, d_of := Callable()) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var dir := (b - a).normalized()
		var s1 := dir.cross(Vector3.BACK)
		if s1.length_squared() < 1e-6:
			s1 = Vector3.RIGHT
		s1 = s1.normalized()
		var s2 := dir.cross(s1).normalized()
		var ring := [s1 + s2, s1 - s2, -s1 - s2, -s1 + s2]
		var da := 0.0 if not d_of.is_valid() else float(d_of.call(i))
		var db := 0.0 if not d_of.is_valid() else float(d_of.call(i + 1))
		for k in 4:
			var o1: Vector3 = ring[k] * radius * 0.7071
			var o2: Vector3 = ring[(k + 1) % 4] * radius * 0.7071
			var n := (o1 + o2).normalized()
			_add(a + o1, n, col, glow, da)
			_add(b + o1, n, col, glow, db)
			_add(b + o2, n, col, glow, db)
			_add(a + o1, n, col, glow, da)
			_add(b + o2, n, col, glow, db)
			_add(a + o2, n, col, glow, da)


## The spine and the bow, in front of the paper.
func _frame() -> void:
	var radius := 0.007 * _w * _look.stick_width
	var front := radius + 0.003
	if _look.parts & Part.SPINE:
		var spine: Array = []
		for k in 7:
			spine.append(_on(_t.lerp(_b, k / 6.0), front))
		_tube(spine, radius, _look.stick)
	if _look.parts & Part.BOW:
		var bow: Array = []
		for p in _bow:
			bow.append(_on(p, front))
		_tube(bow, radius * 0.85, _look.stick)


## The bridle's two thread legs, from the spine (at the bow and near the bottom) to the knot
## where the line is tied, in front of the sail (Kite.bridle_position).
func _bridle() -> void:
	if not _look.parts & Part.BRIDLE:
		return
	var knot := _knot()
	var radius := 0.003
	var front := 0.007 * _w * _look.stick_width * 2.0 + 0.004
	var upper := _on(Vector2(0.0, _bow_mid.y), front)
	var lower := _on(_b.lerp(_bow_mid, 0.2), front)
	_tube([upper, knot], radius, _look.thread)
	_tube([lower, knot], radius, _look.thread)


## Where the bridle's legs meet and the line is tied.
func _knot() -> Vector3:
	return Vector3(0.0, _h * (-0.06 + (_look.bridle_height - 0.5) * 0.3), 0.12)


## The start of the flying line, knotted to the bridle (the gear check's picture only).
func _line_stub() -> void:
	if _look.line_stub <= 0.0 or not _look.parts & Part.LINE:
		return
	var knot := _knot()
	var dir := Vector3(0.35, -0.55, 0.75).normalized()
	_tube([knot, knot + dir * _look.line_stub * 0.5, knot + dir * _look.line_stub + Vector3(0.0, -0.04, 0.0)],
		0.004, _look.line_color)


## The dark border string round the sail, so the kite keeps its shape against bright haze.
func _border() -> void:
	if _look.outline_width <= 0.0:
		return
	var ow := _look.outline_width * _w * 0.5
	var corners := [_t, _r, _b, _l]
	for i in 4:
		var a: Vector2 = corners[i]
		var c: Vector2 = corners[(i + 1) % 4]
		var inward := (-(a + c) * 0.5).normalized() * ow
		var side := (c - a).orthogonal().normalized() * ow
		var steps := 8
		for k in steps:
			var p := a.lerp(c, float(k) / steps) + inward
			var q := a.lerp(c, float(k + 1) / steps) + inward
			for tri in [[p - side, q - side, q + side], [p - side, q + side, p + side]]:
				for v: Vector2 in tri:
					_add(_on(v, 0.004), _normal_at(v), _look.outline, 0.0)


# --- The tail ------------------------------------------------------------------------

## A point hanging `d` metres below the bottom corner (trailing back a little), `x` across.
func _hang(x: float, d: float, from: Vector2 = Vector2.INF, front := 0.001) -> Vector3:
	var root := _b if from == Vector2.INF else from
	var base := _on(root, front)
	return Vector3(root.x + x, root.y - d, base.z - TAILS.trail_back * d)


func _tail() -> void:
	var tail := _look.tail_shape if _look.tail_shape and _look.parts & Part.TAIL else KiteTail.flap_only()
	var col := tail.color if tail.color.a > 0.0 else _look.tail
	var up := Vector3(0.0, -TAILS.trail_back, 1.0).normalized()
	if tail.flap:
		var fl := TAILS.flap_length * _h
		var fw := TAILS.flap_width * _w * 0.5
		var root := Vector3(0.0, _b.y + 0.03 * _h, _depth(0.0, _b.y + 0.03 * _h) + 0.002)
		var tip_l := _hang(-fw, fl, Vector2.INF, 0.002)
		var tip_r := _hang(fw, fl, Vector2.INF, 0.002)
		_add(root, up, _look.tail, 1.0, 0.0)
		_add(tip_r, up, _look.tail, 1.0, fl)
		_add(tip_l, up, _look.tail, 1.0, fl)
	var start := 0.06 * _h
	match tail.style:
		KiteTail.Style.RIBBONS:
			var half := TAILS.ribbon_width * 0.5
			for k in tail.count:
				var side := 0.0 if tail.count == 1 else (-1.0 if k == 0 else 1.0)
				var phase := 1.3 * k
				var steps := maxi(ceili(tail.length / 0.1), 4)
				for i in steps:
					var d0 := tail.length * i / steps
					var d1 := tail.length * (i + 1) / steps
					var x0 := side * (0.015 + 0.04 * d0)
					var x1 := side * (0.015 + 0.04 * d1)
					var p0 := _hang(x0, start + d0)
					var p1 := _hang(x1, start + d1)
					var o := Vector3(half, 0.0, 0.0)
					var u0 := start + d0
					var u1 := start + d1
					_add(p0 - o, up, col, 1.0, u0, phase)
					_add(p1 - o, up, col, 1.0, u1, phase)
					_add(p1 + o, up, col, 1.0, u1, phase)
					_add(p0 - o, up, col, 1.0, u0, phase)
					_add(p1 + o, up, col, 1.0, u1, phase)
					_add(p0 + o, up, col, 1.0, u0, phase)
		KiteTail.Style.BOW_CHAIN:
			var length := tail.chain_length(TAILS)
			var steps := maxi(ceili(length / 0.1), 4)
			var thread: Array = []
			for i in steps + 1:
				thread.append(_hang(0.0, start + length * i / steps))
			_tube(thread, 0.004, _look.thread, 0.0,
				func(i: int) -> float: return start + length * float(i) / steps)
			var bx := TAILS.bow_size.x * 0.5
			var by := TAILS.bow_size.y * 0.5
			for k in tail.count:
				var d := start + TAILS.bow_spacing * (k + 1)
				var knot := _hang(0.0, d)
				for side: float in [-1.0, 1.0]:
					_add(knot, up, col, 1.0, d)
					_add(knot + Vector3(side * bx, by, 0.0), up, col, 1.0, d)
					_add(knot + Vector3(side * bx, -by, 0.0), up, col, 1.0, d)
			# The loop at the end.
			var end := start + length
			var lr := TAILS.bow_loop * 0.5
			var c := _hang(0.0, end - lr)
			var loop: Array = []
			for i in 9:
				var a := TAU * i / 8.0
				loop.append(c + Vector3(sin(a) * lr * 0.6, cos(a) * lr, 0.0))
			_tube(loop, 0.004, _look.thread, 0.0, func(_i: int) -> float: return end)
	if _look.model == Model.FESTIVAL_STAR and TAILS.tassel_length > 0.0:
		for corner: Vector2 in [_l, _r]:
			var side := signf(corner.x)
			for k in 3:
				var off := side * (k - 1) * 0.02
				var steps := 4
				for i in steps:
					var d0 := TAILS.tassel_length * i / steps
					var d1 := TAILS.tassel_length * (i + 1) / steps
					var p0 := _hang(off + side * 0.08 * d0, d0, corner, 0.002)
					var p1 := _hang(off + side * 0.08 * d1, d1, corner, 0.002)
					var o := Vector3(0.0125, 0.0, 0.0)
					var phase := 2.0 * k + side
					_add(p0 - o, up, col, 1.0, d0, phase)
					_add(p1 - o, up, col, 1.0, d1, phase)
					_add(p1 + o, up, col, 1.0, d1, phase)
					_add(p0 - o, up, col, 1.0, d0, phase)
					_add(p1 + o, up, col, 1.0, d1, phase)
					_add(p0 + o, up, col, 1.0, d0, phase)
