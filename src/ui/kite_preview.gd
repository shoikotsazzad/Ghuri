@tool
class_name KitePreview
extends SubViewportContainer
## A 3D kite in its own small world, for the menus and the kite shop: it turns slowly on
## the main menu and in the large preview, and stands still (rendered once) on the cards.
## Built from the same mesh as the kite in the game.

const KiteMesh := preload("res://src/kite/kite_mesh.gd")
const STICK_COLOR := Color(0.33, 0.22, 0.12)
const OUTLINE_COLOR := Color("3b3036")

## The kite to show. Empty shows the starter kite.
@export var kite: KiteType:
	set(value):
		kite = value
		_rebuild()
## Turning speed, degrees per second. 0 = still, rendered once (cheap, for cards).
@export_range(0.0, 180.0, 1.0) var spin_speed_deg := 0.0:
	set(value):
		spin_speed_deg = value
		_refresh_mode()
## Facing angle when still, degrees (0 = straight on).
@export_range(-90.0, 90.0, 1.0) var yaw_deg := -22.0
## Tilt back, degrees.
@export_range(-45.0, 45.0, 1.0) var tilt_deg := 8.0
## Gentle up-and-down float while turning.
@export var bob := true
## Locked kites: a dark shape instead of colours.
@export var silhouette := false:
	set(value):
		silhouette = value
		_rebuild()
## Empty space around the kite, as a fraction of its size.
@export_range(1.0, 3.0, 0.05) var framing := 1.35
## Border string width relative to the kite in the game.
@export_range(0.0, 1.0, 0.05) var outline_scale := 0.45

var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _mesh: MeshInstance3D
var _time := 0.0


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
	sun.light_energy = 1.25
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
	env.ambient_light_energy = 0.55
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


func _process(delta: float) -> void:
	if _pivot == null:
		return
	if spin_speed_deg > 0.0:
		_time += delta
		_pivot.rotation = Vector3(deg_to_rad(tilt_deg), deg_to_rad(yaw_deg + _time * spin_speed_deg), 0.0)
		if bob:
			_pivot.position.y = sin(_time * 1.3) * 0.05
			_pivot.rotation.z = sin(_time * 0.9) * 0.06


func _rebuild() -> void:
	if _mesh == null:
		return
	var k := kite if kite else (load("res://tuning/kites.tres") as KiteCatalog).starter()
	if k == null or k.kite_settings == null:
		return
	var s := k.kite_settings
	var body := k.body_color
	var top := k.top_color
	var tail := k.tail_color
	if silhouette:
		body = Color("0d131e")
		top = Color("151d2b")
		tail = body
	# The game's border string is sized for a kite far away; close up it can be thinner.
	_mesh.mesh = KiteMesh.build(s.width, s.height, body, top, tail, STICK_COLOR, OUTLINE_COLOR,
		s.outline_width * outline_scale)
	# Frame the kite (with its tail flap) in the camera.
	var extent := maxf(s.width, s.height * 1.2) * framing
	_camera.position = Vector3(0.0, -s.height * 0.06, extent * 0.5 / tan(deg_to_rad(_camera.fov * 0.5)))
	_pivot.rotation = Vector3(deg_to_rad(tilt_deg), deg_to_rad(yaw_deg), 0.0)
	_refresh_mode()


func _refresh_mode() -> void:
	if _viewport == null:
		return
	if spin_speed_deg > 0.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
