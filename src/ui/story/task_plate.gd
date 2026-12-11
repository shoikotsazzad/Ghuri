class_name TaskPlate
extends PanelContainer
## The story's task on a gold plate: what to do now ("HOLD SPACE TO WALK UP TO THE ROOF") and
## how far along it is ("12 / 30 M"). It fades in with a new task and out when there is none.
## From the theme (TaskPlate, TaskLabel, TaskProgressLabel).

## How long it takes to fade in or out, s.
@export var fade_seconds := 0.25

var _label: Label
var _progress: Label
var _shown := ""
var _tween: Tween


func _ready() -> void:
	theme_type_variation = &"TaskPlate"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/icons/target.png")
	icon.custom_minimum_size = Vector2(26, 26)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = get_theme_color(&"font_color", &"TaskProgressLabel")
	row.add_child(icon)
	_label = Label.new()
	_label.theme_type_variation = &"TaskLabel"
	row.add_child(_label)
	_progress = Label.new()
	_progress.theme_type_variation = &"TaskProgressLabel"
	row.add_child(_progress)
	modulate.a = 0.0


## Show `text` (empty: fade out) with `progress` beside it.
func set_task(text: String, progress: String) -> void:
	_progress.text = progress
	_progress.visible = progress != ""
	if text == _shown:
		return
	_shown = text
	if text != "":
		_label.text = text  # the old words stay while it fades out
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0 if text != "" else 0.0, fade_seconds)
	if text != "":
		pivot_offset = size * 0.5
		scale = Vector2(1.06, 1.06)
		_tween.parallel().tween_property(self, "scale", Vector2.ONE, fade_seconds * 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The task shown now ("" when none).
func shown() -> String:
	return _shown
