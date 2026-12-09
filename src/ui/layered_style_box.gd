@tool
class_name LayeredStyleBox
extends StyleBox
## Several style boxes drawn on top of each other as one theme style, so a panel or button
## can have an outer shadow, a fill, a soft inner shadow and a thin border at once
## (one StyleBoxFlat can't do an inner shadow and a border together).

## Drawn first to last, all in the same rectangle. Their content margins are ignored: set
## this box's own content margins instead.
@export var layers: Array[StyleBox] = []:
	set(value):
		for l in layers:
			if l and l.changed.is_connected(emit_changed):
				l.changed.disconnect(emit_changed)
		layers = value
		for l in layers:
			if l and not l.changed.is_connected(emit_changed):
				l.changed.connect(emit_changed)
		emit_changed()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	for l in layers:
		if l:
			l.draw(to_canvas_item, rect)
