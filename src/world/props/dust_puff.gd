class_name DustPuff
extends Node3D
## A one-shot puff of dust with a thud, where a kite hits the ground hard.
## Frees itself when done.

## Dust colour (the art direction's field dust by default).
var color := Color("c9ae8a")
## Number of dust blobs.
var amount := 26
## Seconds a blob lives.
var lifetime := 1.3
## How fast blobs are thrown out, m/s.
var speed := 2.6
## Thud volume, dB.
var volume_db := -4.0

var _particles := CPUParticles3D.new()
var _sound: AudioStreamPlayer3D


func _init() -> void:
	top_level = true


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	# A soft round blob (radial gradient, no image file), not a hard square.
	var blob := Gradient.new()
	blob.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	blob.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	blob.add_point(0.45, Color(1.0, 1.0, 1.0, 0.55))
	var soft := GradientTexture2D.new()
	soft.gradient = blob
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64
	mat.albedo_texture = soft
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	quad.material = mat
	_particles.mesh = quad
	_particles.amount = amount
	_particles.lifetime = lifetime
	_particles.one_shot = true
	_particles.explosiveness = 0.95
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 0.3
	_particles.direction = Vector3.UP
	_particles.spread = 75.0
	_particles.initial_velocity_min = speed * 0.4
	_particles.initial_velocity_max = speed
	_particles.gravity = Vector3(0.0, -1.5, 0.0)
	_particles.damping_min = 1.5
	_particles.damping_max = 3.0
	_particles.scale_amount_min = 0.6
	_particles.scale_amount_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	_particles.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.75))
	fade.set_color(1, Color(color, 0.0))
	_particles.color_ramp = fade
	add_child(_particles)
	_particles.emitting = true
	# Headless runs have no audio device; skip the sound there (it would leak playbacks).
	if DisplayServer.get_name() != "headless":
		_sound = AudioStreamPlayer3D.new()
		_sound.stream = Sfx.thud()
		_sound.volume_db = volume_db
		_sound.unit_size = 12.0
		_sound.bus = &"Effects"
		add_child(_sound)
		_sound.play()
	get_tree().create_timer(lifetime + 0.6, false).timeout.connect(queue_free)


func _exit_tree() -> void:
	if _sound:
		_sound.stop()
