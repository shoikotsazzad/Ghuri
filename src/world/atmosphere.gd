@tool
class_name Atmosphere
extends Node3D
## Builds a location's look from a LookSettings resource:
## - an HDRI photo sky (hdri_sky.gdshader) with drifting wisps, or without a photo
##   a gradient sky (gradient_sky.gdshader) with a few thin clouds;
## - a warm sun and a cool fill light;
## - depth fog in the horizon colour;
## - tone mapping, a contrast/saturation grade and soft glow.
## It also sets the colour and strength of every ContactShadow.
## The sun is placed relative to the wind. The camera looks downwind, so the sun
## always stays beside the view, never behind the kites. Edit the LookSettings in
## the Inspector: in the editor the scene updates live.

@export var settings: LookSettings:
	set(value):
		settings = value
		if is_inside_tree():
			apply()
## Wind used to place the sun and stretch the clouds. Empty = the parent Location's wind.
@export var wind_settings: WindSettings

const SKY_SHADER := preload("res://src/world/gradient_sky.gdshader")
const HDRI_SKY_SHADER := preload("res://src/world/hdri_sky.gdshader")
const EDITOR_REFRESH := 0.5

var environment: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D

var _sky_material: ShaderMaterial
var _cloud_texture: NoiseTexture2D
var _cloud_seed := -1
var _refresh := 0.0


func _ready() -> void:
	_build()
	apply()


func _process(delta: float) -> void:
	# Resources don't report Inspector edits, so the editor re-applies now and then.
	if not Engine.is_editor_hint():
		set_process(false)
		return
	_refresh += delta
	if _refresh >= EDITOR_REFRESH:
		_refresh = 0.0
		apply()


func _build() -> void:
	environment = Environment.new()
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = environment
	add_child(world_env, false, Node.INTERNAL_MODE_FRONT)

	_sky_material = ShaderMaterial.new()
	_sky_material.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = _sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	# The drifting clouds use TIME; update the (small) ambient cubemap over several frames.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.adjustment_enabled = true

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun, false, Node.INTERNAL_MODE_FRONT)

	fill = DirectionalLight3D.new()
	fill.name = "Fill"
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill, false, Node.INTERNAL_MODE_FRONT)


## Push every LookSettings value into the environment, lights and materials.
func apply() -> void:
	if environment == null:
		return
	var s := settings if settings else LookSettings.new()
	var down := downwind()

	_apply_sky(s, down)

	sun.basis = Basis.looking_at(-light_direction(down, s.sun_azimuth_deg, s.sun_elevation_deg), Vector3.UP)
	sun.light_color = s.sun_color
	sun.light_energy = s.sun_energy
	sun.shadow_blur = s.shadow_blur
	sun.directional_shadow_max_distance = s.shadow_distance
	sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if s.shadow_splits >= 4
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)

	fill.basis = Basis.looking_at(-light_direction(down, s.fill_azimuth_deg, s.fill_elevation_deg), Vector3.UP)
	fill.light_color = s.fill_color
	fill.light_energy = s.fill_energy

	var e := environment
	e.ambient_light_color = s.ambient_color
	e.ambient_light_energy = s.ambient_energy
	e.ambient_light_sky_contribution = s.ambient_sky_contribution

	e.fog_light_color = s.horizon_color
	e.fog_light_energy = s.fog_energy
	e.fog_density = s.fog_max
	e.fog_depth_begin = s.fog_begin
	e.fog_depth_end = maxf(s.fog_end, s.fog_begin + 1.0)
	e.fog_depth_curve = s.fog_curve
	e.fog_sun_scatter = s.fog_sun_scatter
	e.fog_sky_affect = s.fog_sky_affect

	e.tonemap_mode = s.tonemap as Environment.ToneMapper
	e.tonemap_exposure = s.exposure
	e.tonemap_white = s.white
	e.adjustment_brightness = s.brightness
	e.adjustment_contrast = s.contrast
	e.adjustment_saturation = s.saturation

	e.glow_enabled = s.glow_enabled
	e.glow_intensity = s.glow_intensity
	e.glow_bloom = s.glow_bloom
	e.glow_hdr_threshold = s.glow_threshold
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	ContactShadow.configure(s.contact_color, s.contact_strength)


func _apply_sky(s: LookSettings, down: Vector3) -> void:
	var m := _sky_material
	var shader := HDRI_SKY_SHADER if s.sky_panorama else SKY_SHADER
	if m.shader != shader:
		m.shader = shader
	if s.sky_panorama:
		m.set_shader_parameter("panorama", s.sky_panorama)
		m.set_shader_parameter("panorama_sun_u", s.panorama_sun_u)
		m.set_shader_parameter("panorama_energy", s.panorama_energy)
		m.set_shader_parameter("panorama_clamp", s.panorama_clamp)
		m.set_shader_parameter("palette_blend", s.palette_blend)
		m.set_shader_parameter("horizon_haze", s.horizon_haze)
		m.set_shader_parameter("horizon_haze_height", s.horizon_haze_height)
		m.set_shader_parameter("cloud_speed", s.cloud_speed)
	m.set_shader_parameter("zenith_color", s.zenith_color)
	m.set_shader_parameter("horizon_color", s.horizon_color)
	m.set_shader_parameter("sun_glow_color", s.sun_glow_color)
	m.set_shader_parameter("below_color", s.below_horizon_color)
	m.set_shader_parameter("cloud_color", s.cloud_color)
	m.set_shader_parameter("haze_curve", s.haze_curve)
	m.set_shader_parameter("sun_side_warmth", s.sun_side_warmth)
	m.set_shader_parameter("sun_disc_size", s.sun_disc_size_deg)
	m.set_shader_parameter("sun_disc_energy", s.sun_disc_energy)
	m.set_shader_parameter("sun_glow_size", s.sun_glow_size_deg)
	m.set_shader_parameter("sun_glow_strength", s.sun_glow_strength)
	m.set_shader_parameter("sky_energy", s.sky_energy)
	m.set_shader_parameter("cloud_amount", s.cloud_amount)
	m.set_shader_parameter("cloud_opacity", s.cloud_opacity)
	m.set_shader_parameter("cloud_scale", s.cloud_scale)
	m.set_shader_parameter("cloud_stretch", s.cloud_stretch)
	m.set_shader_parameter("cloud_axis", Vector2(down.x, down.z))
	if _cloud_texture == null or _cloud_seed != s.cloud_seed:
		_cloud_seed = s.cloud_seed
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = 5
		noise.frequency = 0.006
		noise.seed = s.cloud_seed
		_cloud_texture = NoiseTexture2D.new()
		_cloud_texture.width = 512
		_cloud_texture.height = 512
		_cloud_texture.seamless = true
		_cloud_texture.generate_mipmaps = true
		_cloud_texture.noise = noise
	m.set_shader_parameter("cloud_noise", _cloud_texture)


## Horizontal direction the wind blows toward (the camera looks this way).
func downwind() -> Vector3:
	var w := wind_settings
	if w == null and get_parent() is Location:
		w = (get_parent() as Location).wind_settings
	var heading := deg_to_rad(w.blow_toward_deg) if w else 0.0
	return Vector3(sin(heading), 0.0, -cos(heading))


## Unit vector pointing toward a light at this bearing (from downwind, positive =
## left) and elevation.
static func light_direction(down: Vector3, azimuth_deg: float, elevation_deg: float) -> Vector3:
	var left := Vector3.UP.cross(down)
	var a := deg_to_rad(azimuth_deg)
	var e := deg_to_rad(elevation_deg)
	var flat := down * cos(a) + left * sin(a)
	return (flat * cos(e) + Vector3.UP * sin(e)).normalized()
