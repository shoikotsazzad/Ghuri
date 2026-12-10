class_name ButtonFx
extends Control
## The shared feel of every button. The UiFx autoload adds one to each Button as it enters
## the tree, so no button is styled by hand. The look stays in the theme. This node only
## moves it:
## - on hover or focus the button lifts a little and a sheen sweeps across its face;
## - pressed, it squashes;
## - with a "shine_every" meta (seconds) on the button, the sheen also crosses by itself
##   now and then (unlocked kite cards).
## Sheen colours come from the theme (type ButtonFx).

const LIFT := 1.035
const CARD_LIFT := 1.018
const SQUASH := 0.965
const CARD_SQUASH := 0.985

var _button: BaseButton
var _card := false
var _radius := 10.0
var _shine_every := 0.0
var _idle := 0.0
var _sweep := -1.0
var _sweep_speed := 2.2
var _hovered := false
var _focused := false
var _down := false
var _tween: Tween
var _shape := PackedVector2Array()


func _ready() -> void:
	_button = get_parent() as BaseButton
	if _button == null:
		queue_free()
		return
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	_card = String(_button.theme_type_variation).begins_with("Card") or _button.get_meta("card", false)
	_radius = 14.0 if _card else 10.0
	_shine_every = float(_button.get_meta("shine_every", 0.0))
	_idle = randf() * maxf(_shine_every, 1.0)
	_button.mouse_entered.connect(_set_hover.bind(true))
	_button.mouse_exited.connect(_set_hover.bind(false))
	_button.focus_entered.connect(_set_focus.bind(true))
	_button.focus_exited.connect(_set_focus.bind(false))
	_button.button_down.connect(_set_down.bind(true))
	_button.button_up.connect(_set_down.bind(false))
	_button.pressed.connect(UiFx.click)
	_button.resized.connect(_on_resized)
	_on_resized()
	set_process(_shine_every > 0.0)


## Change how often the sheen crosses by itself (0 = only on hover).
func set_shine_every(seconds: float) -> void:
	_shine_every = seconds
	_idle = randf() * maxf(seconds, 1.0)
	set_process(seconds > 0.0 or _sweep >= 0.0)


func _on_resized() -> void:
	_button.pivot_offset = _button.size * 0.5
	_shape = _rounded_rect(Rect2(Vector2.ZERO, _button.size), _radius)
	queue_redraw()


func _set_hover(on: bool) -> void:
	if on and not _hovered and _button.disabled == false:
		UiFx.tick()
	_hovered = on
	_refresh(on)


func _set_focus(on: bool) -> void:
	if on and not _focused and not _hovered and _button.disabled == false:
		UiFx.tick()
	_focused = on
	_refresh(on)


func _set_down(on: bool) -> void:
	_down = on
	_scale_to((CARD_SQUASH if _card else SQUASH) if on else _rest_scale(), 0.07 if on else 0.16)


func _refresh(started: bool) -> void:
	if _button.disabled:
		_scale_to(1.0, 0.15)
		return
	_scale_to(_rest_scale(), 0.16)
	if started:
		_start_sweep(2.4 if not _card else 1.5)


func _rest_scale() -> float:
	if _button.disabled or not (_hovered or _focused):
		return 1.0
	return CARD_LIFT if _card else LIFT


func _scale_to(s: float, seconds: float) -> void:
	if not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_button, "scale", Vector2(s, s), seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _start_sweep(speed: float) -> void:
	_sweep = 0.0
	_sweep_speed = speed
	set_process(true)


func _process(delta: float) -> void:
	if _sweep >= 0.0:
		_sweep += delta * _sweep_speed
		if _sweep > 1.0:
			_sweep = -1.0
		queue_redraw()
	elif _shine_every > 0.0 and is_visible_in_tree():
		_idle -= delta
		if _idle <= 0.0:
			_idle = _shine_every
			_start_sweep(0.75)
	else:
		set_process(false)


func _draw() -> void:
	if _sweep < 0.0 or _shape.is_empty():
		return
	var w := size.x
	var h := size.y
	var slant := 0.45
	var half := clampf(w * (0.09 if _card else 0.14), 16.0, 70.0)
	var t := ease(_sweep, -1.8)  # in-out
	var cx := lerpf(-half - h * slant, w + half, t)
	var col := get_theme_color(&"card_sheen_color" if _card else &"sheen_color", &"ButtonFx")
	for side in [-1.0, 1.0]:
		var a := cx + (0.0 if side < 0.0 else half)
		var b := cx - (half if side < 0.0 else 0.0)
		var band := PackedVector2Array([
			Vector2(minf(a, b) + h * slant, 0.0), Vector2(maxf(a, b) + h * slant, 0.0),
			Vector2(maxf(a, b), h), Vector2(minf(a, b), h)])
		for poly in Geometry2D.intersect_polygons(band, _shape):
			if poly.size() < 3:
				continue
			var colors := PackedColorArray()
			for p in poly:
				var d := absf(p.x - (cx + slant * (h - p.y)))
				colors.append(Color(col, col.a * clampf(1.0 - d / half, 0.0, 1.0)))
			draw_polygon(poly, colors)


static func _rounded_rect(r: Rect2, radius: float, steps := 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var corners := [
		[r.position + Vector2(r.size.x - radius, radius), -PI * 0.5],
		[r.position + Vector2(r.size.x - radius, r.size.y - radius), 0.0],
		[r.position + Vector2(radius, r.size.y - radius), PI * 0.5],
		[r.position + Vector2(radius, radius), PI]]
	for c in corners:
		for i in steps + 1:
			var a: float = c[1] + PI * 0.5 * float(i) / steps
			pts.append(c[0] + Vector2(cos(a), sin(a)) * radius)
	return pts
