@tool
class_name SpoolPreview
extends SubViewportContainer
## A spool (latai) in its own small world for the kite shop and the gear check: still and
## rendered once on cards, turning in the large preview. Built from the same Latai the flyer
## holds, wound with the spool's thread.

@export var spool: SpoolType:
	set(value):
		spool = value
		_rebuild()
## Turning speed, degrees per second. 0 = still, rendered once (cheap, for cards).
@export_range(0.0, 180.0, 1.0) var spin_speed_deg := 0.0:
	set(value):
		spin_speed_deg = value
		_refresh_mode()
## Locked spools: dark.
@export var silhouette := false:
	set(value):
		silhouette = value
		_rebuild()
## Thread colour wound over the core (the team colour in a match; cream in the shop).
@export var thread_color := Color("efe2c4"):
	set(value):
		thread_color = value
		_rebuild()

var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _latai: Node3D
var _time := 0.0


func _ready() -> void:
	stretch = true
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	add_child(_viewport, false, Node.INTERNAL_MODE_FRONT)
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.position = Vector3(0.0, 0.05, 0.78)
	_viewport.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffd9a6")
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	_viewport.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbbac6")
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	resized.connect(_refresh_mode)
	_rebuild()


func _process(delta: float) -> void:
	if _pivot == null or spin_speed_deg <= 0.0:
		return
	_time += delta
	_pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(-30.0 + _time * spin_speed_deg), deg_to_rad(-8.0))
	if _latai and _latai.has_method("pay_out"):
		_latai.pay_out(delta * 0.6)


func _rebuild() -> void:
	if _pivot == null:
		return
	if _latai:
		_latai.queue_free()
	var l := Latai.new()
	var s := spool if spool else (load("res://tuning/spools.tres") as SpoolCatalog).starter()
	l.thread_color = thread_color if not silhouette else Color("1a2130")
	if s:
		l.ratchet = s.ratchet
		l.glitter = s.glitter
		l.brass_bands = s.brass_bands
		l.wood_color = s.wood_color
	if silhouette:
		l.wood_color = Color("141b28")
		l.tip_color = Color("1a2130")
	_latai = l
	# The latai's handle runs along +X from its grip: centre the drum on the pivot.
	l.position = Vector3(-0.17, 0.0, 0.0)
	_pivot.add_child(l)
	_pivot.rotation = Vector3(deg_to_rad(18.0), deg_to_rad(-30.0), deg_to_rad(-8.0))
	_refresh_mode()


func _refresh_mode() -> void:
	if _viewport == null:
		return
	if spin_speed_deg > 0.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
