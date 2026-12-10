@tool
class_name LevelRing
extends Control
## The player's level as a ring: XP towards the next level fills the ring round a disc with
## the level number in it, inside a soft halo, with tick marks round the track. Colours and
## fonts come from the theme (type LevelRing). Set `progress` (0-1) and `level`; call
## fill_to() to animate.

@export var level := 1:
	set(v):
		level = v
		queue_redraw()
@export_range(0.0, 1.0) var progress := 0.0:
	set(v):
		progress = clampf(v, 0.0, 1.0)
		queue_redraw()
## Ring thickness, fraction of the radius.
@export_range(0.05, 0.4) var thickness := 0.16
## Small caption under the number ("LEVEL").
@export var caption := "LEVEL"

var _tween: Tween


## Animate the ring from its current value to `p`.
func fill_to(p: float, seconds := 0.9) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "progress", p, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var th := r * thickness
	var ring_r := r - th * 0.5 - 1.0
	# Halo: a few soft rings fading out past the disc, brighter as the ring fills.
	var halo := get_theme_color(&"glow_color", &"LevelRing")
	var bands := 5
	for i in bands:
		var k := 1.0 - float(i) / bands
		draw_arc(c, r + 0.5 + i * 1.8, 0.0, TAU, 72, Color(halo, halo.a * k * k * (0.55 + 0.45 * progress)), 2.2, true)
	draw_circle(c, r - 1.0, get_theme_color(&"disc_color", &"LevelRing"), true, -1.0, true)
	draw_arc(c, ring_r, 0.0, TAU, 72, get_theme_color(&"track_color", &"LevelRing"), th, true)
	# Tick marks just inside the track, one every 5%.
	if r > 26.0:
		var tick := get_theme_color(&"tick_color", &"LevelRing")
		var inner := ring_r - th * 0.5
		for i in 20:
			var a := TAU * i / 20.0 - PI * 0.5
			var d := Vector2(cos(a), sin(a))
			var len := 4.0 if i % 5 == 0 else 2.2
			draw_line(c + d * (inner - 1.5 - len), c + d * (inner - 1.5), tick, 1.4 if i % 5 == 0 else 1.0, true)
	if progress > 0.001:
		var a0 := -PI * 0.5
		var a1 := a0 + TAU * progress
		var col0 := get_theme_color(&"ring_color", &"LevelRing")
		var col1 := get_theme_color(&"ring_end_color", &"LevelRing")
		# Glow under the ring, then the ring in short arcs blending to the end colour.
		draw_arc(c, ring_r, a0, a1, 72, Color(col1, 0.25), th * 1.9, true)
		var steps := maxi(int(progress * 48.0), 2)
		for i in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			draw_arc(c, ring_r, lerpf(a0, a1, t0), lerpf(a0, a1, t1) + 0.01, 6, col0.lerp(col1, t1), th, true)
		var tip := c + Vector2(cos(a1), sin(a1)) * ring_r
		draw_circle(tip, th * 0.62, col1, true, -1.0, true)
		draw_circle(tip, th * 0.3, Color(1, 1, 1, 0.85), true, -1.0, true)
	var font := get_theme_font(&"font", &"LevelRing")
	var fs := roundi(r * 0.82)
	var txt := str(level)
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var base := c.y + fs * 0.32 - (r * 0.1 if caption != "" else 0.0)
	draw_string(font, Vector2(c.x - tw.x * 0.5, base), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		get_theme_color(&"number_color", &"LevelRing"))
	if caption != "" and r > 30.0:
		var cf := get_theme_font(&"caption_font", &"LevelRing")
		var cs := maxi(roundi(r * 0.2), 9)
		var cw := cf.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs)
		draw_string(cf, Vector2(c.x - cw.x * 0.5, base + cs * 1.25), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, cs,
			Color(get_theme_color(&"number_color", &"LevelRing"), 0.6))
