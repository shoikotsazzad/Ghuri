class_name Latai
extends Node3D
## The spool (latai) a flyer holds in the left hand, built in code: a drum wound with
## the flyer's line between two eight-sided wooden discs, on a handle that runs
## through the middle with red tips. The spool type sets the wood (plain brown, darker on the
## glass-coated spool with a brass band on each disc, dark red on the ratchet spool with its
## brass wheel). Local X runs along the handle toward the drum,
## and the origin is the grip (the middle of the fist round the handle).
## The drum turns as line goes out or comes in, and the thread leaves it at
## `thread_exit()`, sliding along the drum as it winds. Drawing only: the line's
## physics never see it.

const TOON_SHADER := preload("res://src/characters/toon.gdshader")
const OUTLINE_SHADER := preload("res://src/characters/outline.gdshader")
# Sizes, m (geometry, not tuning): the plain latai, a 22 cm drum between discs 16 cm across.
const DRUM_LENGTH := 0.22
const DISC_RADIUS := 0.08
const DISC_THICKNESS := 0.014
## Radius of the bare drum and of the thread on a full spool.
const CORE_RADIUS := 0.036
const FULL_RADIUS := 0.066
const HANDLE_RADIUS := 0.011
## From the grip to the near disc, and how far the handle runs past the fist and the far disc.
const GRIP_TO_DISC := 0.042
const NEAR_STUB := 0.045
const FAR_STUB := 0.075
## Turns of the drum for the thread to slide once from one end of the drum to the other.
const TURNS_PER_PASS := 8.0
const BRASS := Color("c9a13b")

@export var wood_color := Color("8a5a3c")
@export var tip_color := Color("b8322c")
## The wound thread: the flyer's line colour.
@export var thread_color := Color(0.75, 0.10, 0.15):
	set(value):
		thread_color = value
		if _thread:
			_thread.material_override = _toon(thread_color, _glitter_texture() if glitter else _thread_texture())
@export var outline_color := Color("3b3036")
## Outline width up close, m (thinner than on the body: the spool is small).
@export_range(0.0, 0.02, 0.0005) var outline_width := 0.0025
## Line on a full spool, m: the wound thread gets thinner as line goes out.
@export_range(10.0, 2000.0, 1.0) var capacity := 200.0
## A brass ratchet wheel and pawl on the near disc (the brass ratchet spool).
@export var ratchet := false
## Glass-coated manja: the wound thread glints.
@export var glitter := false
## A brass band round the rim of each disc (the glass-coated spool).
@export var brass_bands := false
## The ratchet is engaged: the pawl drops into the teeth (looks only).
var ratchet_engaged := false:
	set(v):
		ratchet_engaged = v
		if _pawl:
			_pawl.rotation.x = 0.0 if v else -0.5

static var _materials: Dictionary = {}
static var _stripes: ImageTexture

var _drum: Node3D
var _thread: MeshInstance3D
var _pawl: Node3D
var _spin := 0.0
var _radius := FULL_RADIUS


func _ready() -> void:
	_build()


## The drum turns by `metres` of line paid out (negative while reeling in).
func pay_out(metres: float) -> void:
	_spin += metres / _radius
	if _drum:
		_drum.rotation = Vector3(_spin, 0.0, 0.0)


## Dress it as this spool type: its wood, brass bands, ratchet wheel and glass-coated thread,
## rebuilding the drum if anything changed. The thread keeps how much is wound on.
func set_type(s: SpoolType) -> void:
	if s == null or (s.ratchet == ratchet and s.glitter == glitter and s.brass_bands == brass_bands
			and s.wood_color == wood_color):
		return
	ratchet = s.ratchet
	glitter = s.glitter
	brass_bands = s.brass_bands
	wood_color = s.wood_color
	if _drum == null:
		return
	var keep := _radius
	var plain := get_children(false)
	for c in get_children(true):
		if not plain.has(c):
			remove_child(c)
			c.queue_free()
	_pawl = null
	_build()
	_drum.rotation = Vector3(_spin, 0.0, 0.0)
	_radius = keep
	if _thread:
		var k := _radius / FULL_RADIUS
		_thread.basis = _along_x() * Basis.from_scale(Vector3(k, 1.0, k))


## Thins or fattens the wound thread for this much line out, m.
func set_line_out(metres: float) -> void:
	_radius = lerpf(CORE_RADIUS, FULL_RADIUS, clampf(1.0 - metres / capacity, 0.0, 1.0))
	if _thread:
		var k := _radius / FULL_RADIUS
		_thread.basis = _along_x() * Basis.from_scale(Vector3(k, 1.0, k))


## The middle of the drum (global).
func drum_center() -> Vector3:
	return global_transform * Vector3(_drum_x(), 0.0, 0.0)


## Where the thread sits along the drum right now, from the drum's middle, m.
func thread_offset() -> float:
	var t := fposmod(_spin / (TAU * TURNS_PER_PASS), 1.0)
	return (DRUM_LENGTH * 0.5 - 0.02) * (2.0 * absf(2.0 * t - 1.0) - 1.0)


## Where the thread leaves the drum on its way to `toward` (global): the tangent point
## on the wound thread whose surface moves toward it as line pays out.
func thread_exit(toward: Vector3) -> Vector3:
	var x := _drum_x() + thread_offset()
	var local := global_transform.affine_inverse() * toward
	var p := Vector2(local.y, local.z)
	var d := p.length()
	if d <= _radius * 1.01:
		return global_transform * Vector3(x, 0.0, _radius)
	var base := p.angle()
	var off := acos(_radius / d)
	for s in [1.0, -1.0]:
		var a: float = base + s * off
		var t := Vector2(cos(a), sin(a)) * _radius
		# A forward turn about +X moves the surface at t along (-t.z, t.y).
		if Vector2(-t.y, t.x).dot(p - t) > 0.0:
			return global_transform * Vector3(x, t.x, t.y)
	return global_transform * Vector3(x, 0.0, _radius)


func _drum_x() -> float:
	return GRIP_TO_DISC + DISC_THICKNESS + DRUM_LENGTH * 0.5


## Cylinder meshes stand along Y: this turns them to lie along X.
static func _along_x() -> Basis:
	return Basis(Vector3.BACK, -PI * 0.5)


func _build() -> void:
	_drum = Node3D.new()
	add_child(_drum, false, Node.INTERNAL_MODE_FRONT)
	var wood := _toon(wood_color)
	var near := GRIP_TO_DISC + DISC_THICKNESS * 0.5
	var far := GRIP_TO_DISC + DISC_THICKNESS * 1.5 + DRUM_LENGTH
	for x in [near, far]:
		_drum.add_child(_cylinder(DISC_RADIUS, DISC_THICKNESS, 8, x, wood))
		if brass_bands:
			_drum.add_child(_cylinder(DISC_RADIUS * 1.05, DISC_THICKNESS * 0.6, 8, x, _toon(BRASS)))
	_thread = _cylinder(FULL_RADIUS, DRUM_LENGTH, 20, _drum_x(), _toon(thread_color,
		_glitter_texture() if glitter else _thread_texture()))
	_drum.add_child(_thread)
	set_line_out(0.0)
	if ratchet:
		_build_ratchet(near)
	# The handle runs through the drum (it doesn't turn), with a red knob at each end.
	var end := far + DISC_THICKNESS * 0.5 + FAR_STUB
	var handle := _cylinder(HANDLE_RADIUS, end + NEAR_STUB, 10, (end - NEAR_STUB) * 0.5, wood)
	add_child(handle, false, Node.INTERNAL_MODE_FRONT)
	for x in [-NEAR_STUB, end]:
		var knob := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = HANDLE_RADIUS * 1.3
		capsule.height = 0.04
		capsule.radial_segments = 10
		capsule.rings = 3
		knob.mesh = capsule
		knob.material_override = _toon(tip_color)
		knob.transform = Transform3D(_along_x(), Vector3(x, 0.0, 0.0))
		add_child(knob, false, Node.INTERNAL_MODE_FRONT)
	_no_shadows(self)


## The spool is small and held in the fist, whose shadow covers it: its parts cast none (each
## shadow caster costs a draw call per shadow cascade).
func _no_shadows(n: Node) -> void:
	for c in n.get_children(true):
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(c)


## A brass toothed wheel on the near disc (it turns with the drum) and a pawl on the handle
## that drops into the teeth when the ratchet is engaged.
func _build_ratchet(near_x: float) -> void:
	var brass := _toon(BRASS)
	var x := near_x - DISC_THICKNESS * 0.5 - 0.005
	_drum.add_child(_cylinder(DISC_RADIUS * 0.62, 0.01, 12, x, brass))
	for i in 12:
		var a := TAU * i / 12.0
		var tooth := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.01, 0.012, 0.01)
		tooth.mesh = box
		tooth.material_override = brass
		tooth.transform = Transform3D(Basis(Vector3.RIGHT, a), Vector3(x, cos(a) * DISC_RADIUS * 0.66, sin(a) * DISC_RADIUS * 0.66))
		_drum.add_child(tooth)
	_pawl = Node3D.new()
	_pawl.position = Vector3(x, DISC_RADIUS * 0.95, -0.02)
	add_child(_pawl, false, Node.INTERNAL_MODE_FRONT)
	var arm := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.008, 0.008, 0.04)
	arm.mesh = bar
	arm.material_override = brass
	arm.position = Vector3(0.0, -0.006, 0.018)
	_pawl.add_child(arm)
	ratchet_engaged = ratchet_engaged


func _cylinder(radius: float, length: float, sides: int, x: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = sides
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = mat
	mi.transform = Transform3D(_along_x(), Vector3(x, 0.0, 0.0))
	return mi


## Toon material with a thin outline pass, shared between spools of the same colour.
func _toon(color: Color, texture: Texture2D = null) -> ShaderMaterial:
	var key := "%s|%s|%.4f|%d" % [color.to_html(), outline_color.to_html(), outline_width,
		texture.get_instance_id() if texture else 0]
	if _materials.has(key):
		return _materials[key]
	var toon := ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("albedo_color", color)
	if texture:
		toon.set_shader_parameter("albedo_texture", texture)
		toon.set_shader_parameter("use_texture", true)
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("outline_color", outline_color)
	outline.set_shader_parameter("width", outline_width)
	outline.set_shader_parameter("width_per_metre", outline_width * 0.08)
	toon.next_pass = outline
	_materials[key] = toon
	return toon


## The criss-cross thread with bright specks of glass powder (glass-coated manja).
static var _glitter: ImageTexture


static func _glitter_texture() -> ImageTexture:
	if _glitter:
		return _glitter
	var base := _thread_texture().get_image()
	var img := base.duplicate() as Image
	if img.has_mipmaps():
		img.clear_mipmaps()
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, img.get_pixel(x, y) * 0.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 110:
		img.set_pixel(rng.randi_range(0, 63), rng.randi_range(0, 31), Color(1, 1, 1))
	img.generate_mipmaps()
	_glitter = ImageTexture.create_from_image(img)
	return _glitter


## Grey criss-cross of wound thread (tinted by thread_color), so the drum is seen to turn.
static func _thread_texture() -> ImageTexture:
	if _stripes:
		return _stripes
	var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 64:
			var u := x / 64.0
			var v := y / 32.0
			var a := absf(fposmod(u * 6.0 + v * 1.5, 1.0) - 0.5)
			var b := absf(fposmod(u * 6.0 - v * 1.5, 1.0) - 0.5)
			var shade := 0.72 if minf(a, b) < 0.07 else 1.0
			img.set_pixel(x, y, Color(shade, shade, shade))
	img.generate_mipmaps()
	_stripes = ImageTexture.create_from_image(img)
	return _stripes
