@tool
class_name KitePreview
extends SubViewportContainer
## A 3D kite in its own small world, for the menus and the kite shop. It can turn slowly
## (shop preview), sway gently in the breeze on a string (main menu), or stand still and be
## rendered once (cards). The paper is shaded as if the sail billowed. Built from the same
## mesh as the kite in the game.

const SHADE := preload("res://src/ui/kite_paper_shade.gdshader")

## The kite to show. Empty shows the starter kite.
@export var kite: KiteType:
	set(value):
		kite = value
		_rebuild()
## Use the kite's next colourway (player 2 in the same kite and colours as player 1).
@export var second_colours := false:
	set(value):
		second_colours = value
		_rebuild()
## Turning speed, degrees per second. 0 = no turning.
@export_range(0.0, 180.0, 1.0) var spin_speed_deg := 0.0:
	set(value):
		spin_speed_deg = value
		_refresh_mode()
## Swaying in the breeze instead of turning: how far it swings, degrees. 0 = no sway.
@export_range(0.0, 40.0, 1.0) var sway_deg := 0.0:
	set(value):
		sway_deg = value
		_refresh_mode()
## Facing angle when still, degrees (0 = straight on).
@export_range(-90.0, 90.0, 1.0) var yaw_deg := -22.0
## Tilt back, degrees.
@export_range(-45.0, 45.0, 1.0) var tilt_deg := 8.0
## Gentle up-and-down float while moving.
@export var bob := true
## Locked kites: their own colours, darkened, instead of full colour.
@export var silhouette := false:
	set(value):
		silhouette = value
		_rebuild()
## Empty space around the kite, as a fraction of its size.
@export_range(1.0, 3.0, 0.05) var framing := 1.35
## Border string width relative to the kite in the game.
@export_range(0.0, 1.0, 0.05) var outline_scale := 0.45
## Shade the paper as if the sail billowed.
@export var shaded := true:
	set(value):
		shaded = value
		_rebuild()
## The parts drawn (KiteModel.Part bits): the gear check shows the kite as it is put together.
@export_flags("Spine", "Bow", "Bridle", "Flying line", "Tail") var parts := KiteModel.ALL_PARTS:
	set(value):
		if value != parts:
			parts = value
			_rebuild()
## The tail tied on when the Tail part is (null: the kite's own choice, KiteType.shown_tail).
var tail: KiteTail:
	set(value):
		tail = value
		_rebuild()
## The flying line drawn from the bridle's knot once that part is on (and its colour).
var line_stub := 0.0
var line_color := Color("ede6d6")
## Draw the line from the bridle to this point, as a fraction of this control's size
## (it may lie outside, e.g. (-0.8, 1.3) runs off to the lower left). Zero = no line.
@export var string_to := Vector2.ZERO
@export var string_color := Color(0.97, 0.93, 0.85, 0.75)

var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _mesh: MeshInstance3D
var _time := 0.0
var _pop := 1.0
var _pop_tween: Tween
var _height := 1.55


func _ready() -> void:
	stretch = true
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport, false, Node.INTERNAL_MODE_FRONT)
	_camera = Camera3D.new()
	_camera.fov = 26.0
	_viewport.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffd9a6")
	sun.light_energy = 1.35
	sun.rotation_degrees = Vector3(-28.0, -38.0, 0.0)
	_viewport.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("9db8ff")
	fill.light_energy = 0.4
	fill.rotation_degrees = Vector3(-8.0, 150.0, 0.0)
	_viewport.add_child(fill)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbbac6")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_mesh)
	resized.connect(_refresh_mode)
	_rebuild()


## A swoop for a newly chosen kite: it spins in from smaller and settles.
func pop() -> void:
	if _pop_tween:
		_pop_tween.kill()
	_pop = 0.0
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "_pop", 1.0, 0.75).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_refresh_mode()


func _moving() -> bool:
	return spin_speed_deg > 0.0 or sway_deg > 0.0 or _pop < 1.0


func _process(delta: float) -> void:
	if _pivot == null or not _moving():
		return
	_time += delta
	var yaw := yaw_deg
	var roll := 0.0
	if spin_speed_deg > 0.0:
		yaw += _time * spin_speed_deg
	if sway_deg > 0.0:
		yaw += sin(_time * 0.55) * sway_deg + sin(_time * 1.7) * sway_deg * 0.15
		roll = sin(_time * 0.8 + 0.6) * deg_to_rad(sway_deg * 0.35)
	yaw += (1.0 - _pop) * -360.0
	var s := lerpf(0.55, 1.0, _pop)
	_pivot.scale = Vector3(s, s, s)
	_pivot.rotation = Vector3(deg_to_rad(tilt_deg), deg_to_rad(yaw), roll)
	if bob:
		_pivot.position.y = sin(_time * 1.3) * 0.05
		_pivot.position.x = sin(_time * 0.43) * 0.04 if sway_deg > 0.0 else 0.0
		if spin_speed_deg > 0.0 or sway_deg > 0.0:
			_pivot.rotation.z += sin(_time * 0.9) * 0.06
	if string_to != Vector2.ZERO:
		queue_redraw()


func _draw() -> void:
	if string_to == Vector2.ZERO or _camera == null or _mesh == null:
		return
	# The line leaves the bridle knot, in front of the sail just above its middle.
	var knot := _mesh.global_transform * Vector3(0.0, 0.05 * _height, 0.24 * _height)
	if _camera.is_position_behind(knot):
		return
	var a := _camera.unproject_position(knot) * (size / Vector2(_viewport.size).max(Vector2.ONE))
	var b := string_to * size
	var mid := a.lerp(b, 0.5) + Vector2(0.0, a.distance_to(b) * 0.12)
	var pts := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	draw_polyline(pts, Color(0.1, 0.07, 0.1, string_color.a * 0.35), 3.0, true)
	draw_polyline(pts, string_color, 1.4, true)


func _rebuild() -> void:
	if _mesh == null:
		return
	var k := kite if kite else (load("res://tuning/kites.tres") as KiteCatalog).starter()
	if k == null or k.kite_settings == null:
		return
	var s := k.kite_settings
	var look := KiteModel.look_of(k, second_colours)
	if silhouette:
		# Locked: the kite's own colours, deep in shadow, so you can see what is coming.
		look.shadow = 0.72
	# The game's border string is sized for a kite far away; close up it can be thinner.
	look.outline_width = s.outline_width * outline_scale
	if tail:
		look.tail_shape = tail
	look.parts = parts
	look.line_stub = line_stub
	look.line_color = line_color
	_mesh.mesh = KiteModel.build(look)
	_height = s.height
	if shaded:
		# The shading overlay doesn't flutter, so neither does the tail here.
		(_mesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter(&"flutter", 0.0)
		var m := ShaderMaterial.new()
		m.shader = SHADE
		m.set_shader_parameter(&"half_width", s.width * 0.5)
		m.set_shader_parameter(&"half_height", s.height * 0.5)
		_mesh.material_overlay = m
	else:
		_mesh.material_overlay = null
	# Frame the kite with its tail: a long tail hangs well below, so it runs off the bottom
	# rather than shrinking the kite.
	var drop := look.tail_shape.drop(KiteModel.TAILS, s.height) if look.tail_shape else 0.0
	var long_tail := drop > 0.35 * s.height
	var extent := maxf(s.width, s.height * (1.6 if long_tail else 1.2)) * framing
	_camera.position = Vector3(0.0, -s.height * (0.28 if long_tail else 0.06),
		extent * 0.5 / tan(deg_to_rad(_camera.fov * 0.5)))
	_pivot.rotation = Vector3(deg_to_rad(tilt_deg), deg_to_rad(yaw_deg), 0.0)
	_refresh_mode()


func _refresh_mode() -> void:
	if _viewport == null:
		return
	if _moving():
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
