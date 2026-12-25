extends Node
## UI helpers shared by every screen (autoload "UiFx"):
## - each Button gets a ButtonFx (hover lift, sheen sweep, press squash) and its text in
##   capitals as it enters the tree, so buttons are never styled one by one (the look itself
##   is in src/ui/theme.tres). A button with a "no_fx" meta is left alone;
## - a button's plain icon (assets/ui/icons/<name>.png) is swapped for its kite-framed copy
##   (assets/ui/icons/framed/<name>.png), except on quiet and card buttons and buttons with a
##   "plain_icon" meta. Scenes and scripts only ever name the plain icon;
## - soft hover and click sounds;
## - the wipe between screens: Game calls wipe() around every scene change.

const WIPE_SHADER := preload("res://src/ui/wipe.gdshader")
const ICON_DIR := "res://assets/ui/icons/"
const FRAMED_DIR := "res://assets/ui/icons/framed/"

## Seconds for the wipe to cover the screen, and to clear it again.
@export var cover_seconds := 0.26
@export var reveal_seconds := 0.3
## UI sound volume, dB.
@export var sound_db := -15.0

var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _sound: AudioStreamPlayer
var _last_tick := 0
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	# The first scene is already in the tree by the time autoloads are ready.
	for n in get_tree().root.find_children("*", "Button", true, false):
		_on_node_added(n)
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = WIPE_SHADER
	_rect.material = _mat
	_rect.visible = false
	_layer.add_child(_rect)
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = sound_db
	_sound.bus = &"Effects"
	add_child(_sound)


func _on_node_added(n: Node) -> void:
	if n is Button and not (n is CheckButton or n is CheckBox or n is OptionButton
			or n is MenuButton or n is ColorPickerButton):
		if not n.has_meta("no_fx"):
			_decorate.call_deferred(n.get_instance_id())


## By id: a screen can be freed in the same frame it came in, and its buttons with it.
func _decorate(id: int) -> void:
	var b := instance_from_id(id) as Button
	if b == null or not b.is_inside_tree() or b.has_meta("_fx"):
		return
	b.set_meta("_fx", true)
	b.text = b.text.to_upper()
	b.icon = framed_icon(b, b.icon)
	var fx := ButtonFx.new()
	fx.name = "Fx"
	b.add_child(fx, false, Node.INTERNAL_MODE_BACK)


## The icon `b` should show for the plain icon `tex`: its kite-framed copy, unless `b` is a
## quiet or card button (or has a "plain_icon" meta). Use it when a script changes an icon.
func framed_icon(b: Button, tex: Texture2D) -> Texture2D:
	if tex == null or b.has_meta("plain_icon"):
		return tex
	var type := String(b.theme_type_variation)
	if type == "QuietButton" or type.begins_with("Card"):
		return tex
	var path := tex.resource_path
	if not path.begins_with(ICON_DIR) or path.begins_with(FRAMED_DIR):
		return tex
	var framed := FRAMED_DIR + path.get_file()
	return load(framed) if ResourceLoader.exists(framed) else tex


## The ButtonFx of a button (null before it is decorated).
func fx_of(b: Button) -> ButtonFx:
	for c in b.get_children(true):
		if c is ButtonFx:
			return c
	return null


func tick() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tick < 60:
		return
	_last_tick = now
	_play(Sfx.ui_tick())


func click() -> void:
	_play(Sfx.ui_click())


func _play(stream: AudioStream) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sound.stream = stream
	_sound.play()


## True while a wipe is on screen.
func is_wiping() -> bool:
	return _busy


## New content inside a screen (a tab, a picked area): it settles in, fading up from a touch
## smaller, so a change on the same screen reads as one. Screen changes use wipe() instead.
func settle_in(c: Control, seconds := 0.2) -> void:
	if c == null or not c.is_inside_tree():
		return
	var tw: Tween = c.get_meta("_settle") if c.has_meta("_settle") else null
	if tw and tw.is_valid():
		tw.kill()
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2.ONE * 0.985
	tw = c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, seconds * 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.set_meta("_settle", tw)


## Cover the screen, run `change` (the scene change), then clear it. Headless (tests) or
## during another wipe, `change` runs at once.
func wipe(change: Callable) -> void:
	if _busy or DisplayServer.get_name() == "headless":
		change.call()
		return
	_busy = true
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, cover_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw.finished
	change.call()
	# Let the new scene draw a frame or two before the wipe moves off.
	await get_tree().process_frame
	await get_tree().process_frame
	var out := create_tween()
	out.tween_method(_set_progress, 1.0, 2.0, reveal_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await out.finished
	_rect.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func _set_progress(p: float) -> void:
	_mat.set_shader_parameter(&"progress", p)
