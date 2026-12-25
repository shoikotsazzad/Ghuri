class_name SpeechBubbles
extends CanvasLayer
## Speech bubbles over people's heads (the neighbours): a cream bubble with a tail pointing down
## at the speaker, kept over their head on screen as the camera moves, popping in and fading
## out. Hidden while the speaker is behind the camera, off screen or out of sight, and with
## --hide-hud.
## Drawing only.

## Bubbles that are up: {"who": Npc, "box": Control, "left": float}.
var shown: Array[Dictionary] = []
## The sight ray stops this far short of the head (m), so the speaker's own roof edge doesn't
## hide them.
const SIGHT_SLACK := 0.4

## Bubbles keep this far inside the screen's edges, px.
const EDGE := 8.0

## Bubbles sit this far above the head on screen, px.
var lift := 14.0
## Blocks with no collision, which the sight ray can't see: {"to_local": Transform3D, "box":
## AABB in the block's own space}. See add_blockers.
var blockers: Array[Dictionary] = []
var _root: Control


func _ready() -> void:
	layer = 4  # under the HUD
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load("res://src/ui/theme.tres")
	add_child(_root)
	visible = not Game.flags.has("hide-hud")


## `who` says `text` for `seconds`.
func say(who: Npc, text: String, seconds: float) -> void:
	for b in shown:
		if b["who"] == who:
			(b["box"] as Control).queue_free()
	shown = shown.filter(func(b: Dictionary) -> bool: return b["who"] != who)
	var box := _Bubble.new()
	box.text = text
	_root.add_child(box)
	box.pop_in()
	shown.append({"who": who, "box": box, "left": seconds})
	_place(shown[shown.size() - 1])


## True when `who`'s head is in front of the camera, on screen and in sight (see in_sight).
func on_screen(who: Npc) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(who):
		return false
	var head := who.head_position()
	if cam.is_position_behind(head):
		return false
	var p := cam.unproject_position(head)
	if not Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-40.0).has_point(p):
		return false
	return in_sight(cam.global_position, head)


## True when nothing stands between `from` and `head`: no wall or roof (a ray against the world,
## collision layer 1) and none of the blocks that have no collision (blockers).
func in_sight(from: Vector3, head: Vector3) -> bool:
	var to := head - (head - from).normalized() * SIGHT_SLACK
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	var world := get_viewport().find_world_3d()
	if world == null or not world.direct_space_state.intersect_ray(ray).is_empty():
		return false
	for b in blockers:
		var to_local: Transform3D = b["to_local"]
		if (b["box"] as AABB).intersects_segment(to_local * from, to_local * to):
			return false
	return true


## Takes the location's blocks with no collision as blockers (the sight ray can't see them).
func add_blockers(location: Node) -> void:
	for n in location.find_children("*", "StaticBody3D", true, false):
		var b := n as BlockProp
		if b == null or b.has_collision:
			continue
		var box := AABB(Vector3(-b.size.x * 0.5, 0.0, -b.size.z * 0.5), b.size)
		blockers.append({"to_local": b.global_transform.affine_inverse(), "box": box})


## The words of the bubbles up now (tests).
func texts() -> PackedStringArray:
	var out := PackedStringArray()
	for b in shown:
		out.append((b["box"] as _Bubble).text)
	return out


func _process(delta: float) -> void:
	shown = shown.filter(func(b: Dictionary) -> bool: return is_instance_valid(b["box"]) and not (b["box"] as _Bubble).gone)
	for b in shown:
		b["left"] = float(b["left"]) - delta
		var box := b["box"] as _Bubble
		if float(b["left"]) <= 0.0 and not box.leaving:
			box.fade_out()
		_place(b)


func _place(b: Dictionary) -> void:
	var box := b["box"] as _Bubble
	var who: Npc = b["who"]
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(who) or not on_screen(who):
		box.visible = false
		return
	box.visible = true
	var p := cam.unproject_position(who.head_position() + Vector3.UP * 0.25)
	box.size = box.get_combined_minimum_size()
	var screen := get_viewport().get_visible_rect().size
	var at := p - Vector2(box.size.x * 0.5, box.size.y + lift)
	# Kept inside the screen; the tail slides along the bubble to keep pointing at the speaker.
	at.x = clampf(at.x, EDGE, maxf(EDGE, screen.x - box.size.x - EDGE))
	at.y = maxf(at.y, EDGE)
	box.position = at.round()
	box.tail_x = p.x - box.position.x


## One bubble: the panel and its words, and the tail drawn under it.
class _Bubble:
	extends Control

	const TAIL := Vector2(18, 14)

	var text := ""
	## Where the tail points, px from the bubble's left (the middle if negative).
	var tail_x := -1.0
	var leaving := false
	var gone := false
	var _panel: PanelContainer
	var _tail: Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel = PanelContainer.new()
		_panel.theme_type_variation = &"SpeechBubble"
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.theme_type_variation = &"SpeechLabel"
		label.text = text
		_panel.add_child(label)
		add_child(_panel)
		# The tail on top of the panel, so it covers the panel's edge where they join.
		_tail = Control.new()
		_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tail.draw.connect(_draw_tail)
		add_child(_tail)

	func _get_minimum_size() -> Vector2:
		var s := _panel.get_combined_minimum_size() if _panel else Vector2.ZERO
		return s + Vector2(0, TAIL.y - 2)

	func _process(_delta: float) -> void:
		if _panel:
			_panel.size = _panel.get_combined_minimum_size()
			_tail.size = size
			pivot_offset = Vector2(size.x * 0.5, size.y)
			_tail.queue_redraw()

	func _draw_tail() -> void:
		var fill := get_theme_color(&"fill_color", &"SpeechBubble")
		var edge := get_theme_color(&"edge_color", &"SpeechBubble")
		var base_y := _panel.size.y - 2.0
		var half := TAIL.x * 0.5 + 10.0
		var cx := _panel.size.x * 0.5 if tail_x < 0.0 else clampf(tail_x, half, _panel.size.x - half)
		var tip := Vector2(cx - 4.0, base_y + TAIL.y)
		var a := Vector2(cx - TAIL.x * 0.5, base_y)
		var b := Vector2(cx + TAIL.x * 0.5, base_y)
		_tail.draw_colored_polygon(PackedVector2Array([a + Vector2(0, -2), b + Vector2(0, -2), tip]), fill)
		_tail.draw_line(b, tip, edge, 2.0, true)
		_tail.draw_line(tip, a, edge, 2.0, true)

	func pop_in() -> void:
		modulate.a = 0.0
		scale = Vector2(0.6, 0.6)
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "modulate:a", 1.0, 0.14)
		tw.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func fade_out() -> void:
		leaving = true
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func() -> void:
			gone = true
			queue_free())
