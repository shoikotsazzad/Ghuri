@tool
class_name TitleText
extends Control
## Display text drawn in layers, for the GHURI logo: a warm glow, a drop shadow, a dark outer
## outline, an accent inner outline and a cream-to-gold fill with a glint that sweeps across
## now and then. A small kite on a curling string can fly off the last letter. Font, size and
## colours come from the theme (type TitleText).

const FILL_SHADER := preload("res://src/ui/title_fill.gdshader")

@export var text := "GHURI":
	set(v):
		text = v
		_relayout()
## 0 uses the theme size.
@export var font_size_override := 0:
	set(v):
		font_size_override = v
		_relayout()
@export_range(0.0, 2.0, 0.05) var glow_strength := 1.0
## A small kite on a string flying off the last letter.
@export var kite_mark := true:
	set(v):
		kite_mark = v
		_relayout()
## The glow breathes and a glint crosses the letters every few seconds.
@export var animate := true
@export var glint_every := 5.5

var _fill: Control
var _mat: ShaderMaterial
var _time := 0.0
var _glint_t := -1.0
var _origin := Vector2.ZERO


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = FILL_SHADER
	_fill = Control.new()
	_fill.mouse_filter = MOUSE_FILTER_IGNORE
	_fill.set_anchors_preset(PRESET_FULL_RECT)
	_fill.material = _mat
	_fill.draw.connect(_draw_fill)
	add_child(_fill, false, INTERNAL_MODE_FRONT)
	theme_changed.connect(_relayout)
	_relayout()


func _process(delta: float) -> void:
	if not animate or not is_visible_in_tree():
		return
	_time += delta
	if _glint_t < 0.0 and fmod(_time, glint_every) < delta:
		_glint_t = 0.0
	if _glint_t >= 0.0:
		_glint_t += delta / 0.9
		if _glint_t > 1.0:
			_glint_t = -1.0
	queue_redraw()
	if _fill:
		_fill.queue_redraw()


func _font() -> Font:
	return get_theme_font(&"font", &"TitleText")


func _size() -> int:
	return font_size_override if font_size_override > 0 else get_theme_font_size(&"font_size", &"TitleText")


func _pad() -> Vector2:
	var fs := float(_size())
	return Vector2(fs * 0.2, fs * 0.1)


func _relayout() -> void:
	if not is_inside_tree():
		return
	var f := _font()
	var fs := _size()
	var s := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pad := _pad()
	var extra := Vector2(fs * 0.5, 0.0) if kite_mark else Vector2.ZERO
	custom_minimum_size = s + pad * 2.0 + extra
	_origin = Vector2(pad.x, pad.y + f.get_ascent(fs))
	queue_redraw()
	if _fill:
		_fill.queue_redraw()


func _draw() -> void:
	var f := _font()
	var fs := _size()
	var p := _origin
	var outer := maxi(roundi(fs * 0.13), 4)
	var inner := maxi(roundi(fs * 0.065), 2)
	# Glow: wide soft outlines in sun gold.
	var glow := get_theme_color(&"glow", &"TitleText")
	var breathe := 0.85 + 0.15 * sin(_time * 1.4) if animate else 1.0
	for g in [[0.42, 0.05], [0.32, 0.07], [0.24, 0.1]]:
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(fs * g[0]),
			Color(glow, glow.a * g[1] * 2.0 * glow_strength * breathe))
	# Drop shadow.
	var sh := get_theme_color(&"shadow", &"TitleText")
	var off := Vector2(0, roundf(fs * 0.06))
	draw_string_outline(f, p + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outer, sh)
	draw_string(f, p + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, sh)
	# Outer dark outline, then the accent outline inside it.
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outer, get_theme_color(&"outline_outer", &"TitleText"))
	draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, inner, get_theme_color(&"outline_inner", &"TitleText"))
	if kite_mark:
		_draw_kite(f, fs)


func _draw_fill() -> void:
	var f := _font()
	var fs := _size()
	var top := _origin.y - f.get_ascent(fs) * 0.78
	_mat.set_shader_parameter(&"top_color", get_theme_color(&"fill_top", &"TitleText"))
	_mat.set_shader_parameter(&"bottom_color", get_theme_color(&"fill_bottom", &"TitleText"))
	_mat.set_shader_parameter(&"y_top", top)
	_mat.set_shader_parameter(&"y_bottom", _origin.y)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var gx := -10000.0
	if _glint_t >= 0.0:
		gx = lerpf(_origin.x - fs, _origin.x + w + fs * 0.4, _glint_t)
	_mat.set_shader_parameter(&"glint", gx)
	_mat.set_shader_parameter(&"glint_width", fs * 0.16)
	_fill.draw_string(f, _origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## A little fighter kite above the end of the word, its string curling down to the last letter.
func _draw_kite(f: Font, fs: int) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var end := _origin + Vector2(w - fs * 0.06, -f.get_ascent(fs) * 0.55)
	var sway := sin(_time * 1.1) * fs * 0.02 if animate else 0.0
	var c := _origin + Vector2(w + fs * 0.3 + sway, -f.get_ascent(fs) * 0.98)
	var k := fs * 0.2
	var tilt := deg_to_rad(-12.0 + (sin(_time * 1.3) * 5.0 if animate else 0.0))
	var pts := [Vector2(0, -k * 0.62), Vector2(k * 0.5, -k * 0.04), Vector2(0, k * 0.48), Vector2(-k * 0.5, -k * 0.04)]
	var poly := PackedVector2Array()
	for q: Vector2 in pts:
		poly.append(c + q.rotated(tilt))
	# String: a soft S from the kite's tail to the last letter.
	var line := PackedVector2Array()
	var a: Vector2 = poly[2]
	for i in 17:
		var t := i / 16.0
		var p := a.lerp(end, t)
		p.x += sin(t * PI * 2.0 + _time * 0.8) * fs * 0.035 * (1.0 - t)
		line.append(p)
	var dark := get_theme_color(&"outline_outer", &"TitleText")
	draw_polyline(line, Color(dark, 0.9), maxf(fs * 0.022, 2.0), true)
	draw_polyline(line, Color(get_theme_color(&"fill_top", &"TitleText"), 0.9), maxf(fs * 0.009, 1.0), true)
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, dark, maxf(fs * 0.035, 3.0), true)
	# Red paper with a yellow cap: the starter kite's colours.
	var cap := PackedVector2Array([poly[0], poly[1], c + Vector2(0, -k * 0.2).rotated(tilt), poly[3]])
	draw_colored_polygon(poly, Color("d7263d"))
	draw_colored_polygon(cap, Color("f6c431"))
	draw_line(poly[0], poly[2], Color(dark, 0.6), maxf(fs * 0.012, 1.0), true)
	# Tail flap.
	var flap := PackedVector2Array([poly[2], poly[2] + Vector2(k * 0.16, k * 0.22).rotated(tilt),
		poly[2] + Vector2(-k * 0.16, k * 0.22).rotated(tilt)])
	draw_colored_polygon(flap, Color("f6c431"))
