@tool
class_name MatchChart
extends Control
## A small bar chart of a player's last matches for the profile: one bar per match, its height
## the kites they cut, its colour the result (win teal, draw cream, loss violet), with the
## result letter under it. Reads a PlayerRecord's history; empty, it says how to fill it.

const WIN := Color("36c2b0")
const DRAW := Color("d9cbb2")
const LOSS := Color("9063ce")

## Matches to show (the newest on the right).
@export_range(3, 20) var slots := 10
var history: Array[Dictionary] = []:
	set(v):
		history = v
		queue_redraw()


func _draw() -> void:
	var font := get_theme_font(&"font", &"CaptionLabel")
	var fs := get_theme_font_size(&"font_size", &"CaptionLabel")
	var dim := Color(get_theme_color(&"font_color", &"Label"), 0.55)
	var label_h := fs + 6.0
	var plot := Rect2(Vector2(26.0, 6.0), Vector2(size.x - 30.0, size.y - label_h - 10.0))
	var top := 3
	for h in history:
		top = maxi(top, int(h.get("cuts", 0)))
	# Grid: baseline and the top value.
	draw_line(Vector2(plot.position.x, plot.end.y), Vector2(plot.end.x, plot.end.y), Color(dim, 0.4), 1.0)
	for v: int in [0, top]:
		var y := plot.end.y - plot.size.y * v / float(top)
		draw_string(font, Vector2(0.0, y + fs * 0.35), str(v), HORIZONTAL_ALIGNMENT_RIGHT, 20.0, fs, dim)
		if v > 0:
			draw_dashed_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color(dim, 0.25), 1.0, 4.0)
	if history.is_empty():
		draw_string(font, Vector2(plot.position.x, plot.get_center().y), "Play a match to see your form here.",
			HORIZONTAL_ALIGNMENT_CENTER, plot.size.x, fs + 2, dim)
		return
	var step := plot.size.x / slots
	var bar := minf(step * 0.56, 26.0)
	var shown := history.slice(maxi(history.size() - slots, 0))
	var x0 := plot.end.x - shown.size() * step
	for i in shown.size():
		var h: Dictionary = shown[i]
		var outcome := int(h.get("outcome", 1))
		var c: Color = [WIN, DRAW, LOSS, Color(dim, 0.8)][clampi(outcome, 0, 3)]
		var cx := x0 + (i + 0.5) * step
		var cuts := int(h.get("cuts", 0))
		var bh := maxf(plot.size.y * cuts / float(top), 3.0)
		var r := Rect2(cx - bar * 0.5, plot.end.y - bh, bar, bh)
		draw_rect(r, Color(c, 0.9))
		draw_rect(Rect2(r.position, Vector2(r.size.x, minf(4.0, r.size.y))), Color(1, 1, 1, 0.25))
		var letter: String = ["W", "D", "L", "-"][clampi(outcome, 0, 3)]
		draw_string(font, Vector2(cx - 10.0, size.y - 4.0), letter, HORIZONTAL_ALIGNMENT_CENTER, 20.0, fs, c)
