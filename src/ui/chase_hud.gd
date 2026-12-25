class_name ChaseHud
extends Control
## The chase on the HUD (added by the HUD under its root): a recovery marker over each chased
## kite in its flyer's team colour, with the distance from the runner; when the kite is off
## screen the marker sits at the edge with an arrow pointing to it. At the kite, the recovery
## prompt: reel in the loose line, pack the kite, ready to launch, with a bar that fills while
## pull is held. Two players each get their own marker and prompt (on their side). It only
## reads the Match and its KiteChases.

const PIN := preload("res://assets/ui/icons/pin.png")
const CHECK := preload("res://assets/ui/icons/check.png")
const STEP_ICONS := [preload("res://assets/ui/icons/reel_in.png"), preload("res://assets/ui/icons/kite.png"),
	preload("res://assets/ui/icons/play.png")]
const STEP_TEXT := ["Reel in the loose line", "Pack the kite", "Ready to launch again"]

## Markers off screen stay this far inside the screen's edges, px: clear of the scoreboard and
## cards at the top, and of the line cards and toasts at the bottom.
@export var margin_top := 132.0
@export var margin_side := 64.0
@export var margin_bottom := 150.0
## Size of the marker's pin icon, px.
@export var pin_size := 30.0
## The prompt's middle sits this far across and down the screen (single player: right of
## the runner, who stands left of the middle in the recovery view), 0..1.
@export_range(0.0, 1.0, 0.01) var prompt_across := 0.68
@export_range(0.0, 1.0, 0.01) var prompt_height := 0.6
@export var plate_color := Color(0.09, 0.08, 0.11, 0.78)
@export var text_color := Color("e4dacf")
@export var done_color := Color("5fd8c8")

var game: Match
## Flyer -> team colour, input prefix ("" / "p1_" / "p2_") and a short name ("" in single player).
var colors := {}
var prefixes := {}
var names := {}

var _prompts := {}
var _marks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func setup(m: Match, team_colors: Dictionary, input_prefixes: Dictionary, short_names: Dictionary) -> void:
	game = m
	colors = team_colors
	prefixes = input_prefixes
	names = short_names


func _process(_delta: float) -> void:
	if game == null:
		return
	_marks.clear()
	var cam := get_viewport().get_camera_3d()
	for f in game.flyers():
		var chase := game.chase_of(f)
		var prompt: PanelContainer = _prompts.get(f)
		var recovering := chase != null and chase.stage == KiteChase.Stage.RECOVER
		var fresh := false
		if recovering and prompt == null:
			prompt = _make_prompt(f)
			fresh = true
		if prompt:
			var was := prompt.visible and not fresh
			prompt.visible = recovering
			if recovering:
				_update_prompt(prompt, f, chase)
				if not was:
					UiFx.settle_in(prompt, 0.24)  # the prompt arrives with a little spring
		if chase and cam and chase.stage != KiteChase.Stage.RECOVER and chase.stage != KiteChase.Stage.RETURN:
			_marks.append(_mark(cam, f, chase))
	queue_redraw()


## Where a flyer's marker goes: on the kite, or at the screen edge toward it.
func _mark(cam: Camera3D, f: Flyer, chase: KiteChase) -> Dictionary:
	var rect := get_viewport_rect()
	var world := chase.kite_point() + Vector3.UP * 0.9
	var behind := cam.is_position_behind(world)
	var p := cam.unproject_position(world)
	var inner := Rect2(rect.position + Vector2(margin_side, margin_top),
		rect.size - Vector2(margin_side * 2.0, margin_top + margin_bottom))
	var on := not behind and inner.has_point(p)
	var dir := Vector2.ZERO
	if not on:
		var c := inner.get_center()
		var d := p - c
		if behind:
			d = -d
		if d.length() < 1.0:
			d = Vector2.DOWN
		dir = d.normalized()
		# Clamp to the inner rectangle along the direction from the centre.
		var reach := INF
		if absf(dir.x) > 1e-4:
			reach = minf(reach, (inner.size.x * 0.5) / absf(dir.x))
		if absf(dir.y) > 1e-4:
			reach = minf(reach, (inner.size.y * 0.5) / absf(dir.y))
		p = c + dir * reach
	var text := "%d M" % roundi(chase.distance())
	if chase.stage == KiteChase.Stage.WAIT:
		text = "HERE"
	return {"pos": p, "on": on, "dir": dir, "color": colors.get(f, Color.WHITE), "text": text,
		"name": names.get(f, "")}


func _draw() -> void:
	var font := get_theme_font(&"font", &"HudNumber")
	var fsize := get_theme_font_size(&"font_size", &"HudNumber")
	var small := get_theme_font(&"font", &"HudSmall")
	var small_size := get_theme_font_size(&"font_size", &"HudSmall")
	for m in _marks:
		var p: Vector2 = m["pos"]
		var col: Color = m["color"]
		var r := pin_size * 0.5 + 8.0
		if m["on"]:
			# A pointer down to the kite under a round badge with the pin in team colour.
			var tip := p + Vector2(0, 6)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -14), tip + Vector2(9, -14)]), col)
			p += Vector2(0, -14 - r)
		else:
			# An arrow on the badge's edge, pointing to where the kite is.
			var dir: Vector2 = m["dir"]
			var side := Vector2(-dir.y, dir.x)
			var base := p + dir * (r + 2.0)
			draw_colored_polygon(PackedVector2Array([base + dir * 14.0, base + side * 9.0, base - side * 9.0]), col)
		draw_circle(p, r, plate_color)
		draw_arc(p, r, 0.0, TAU, 40, col, 3.0, true)
		draw_texture_rect(PIN, Rect2(p - Vector2.ONE * pin_size * 0.5, Vector2.ONE * pin_size), false, col)
		var text: String = m["text"]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var at := p + Vector2(-w * 0.5, r + fsize * 0.95)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 6, plate_color)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_color)
		var who: String = m["name"]
		if who != "":
			var ww := small.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size).x
			var wat := p + Vector2(-ww * 0.5, -r - 6.0)
			draw_string_outline(small, wat, who, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, 5, plate_color)
			draw_string(small, wat, who, HORIZONTAL_ALIGNMENT_LEFT, -1, small_size, col)


# --- The recovery prompt --------------------------------------------------------

func _make_prompt(f: Flyer) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.name = "RecoveryPrompt"
	plate.theme_type_variation = &"CalloutPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.name = "Rows"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override(&"separation", 6)
	plate.add_child(col)
	var title := Label.new()
	title.name = "Title"
	title.theme_type_variation = &"PlateLabel"
	title.text = "RECOVER YOUR KITE" if names.get(f, "") == "" else "%s: RECOVER YOUR KITE" % names[f]
	col.add_child(title)
	for i in 3:
		var row := HBoxContainer.new()
		row.name = "Step%d" % i
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override(&"separation", 10)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = STEP_ICONS[i]
		icon.custom_minimum_size = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		var l := Label.new()
		l.name = "Text"
		l.theme_type_variation = &"HudLabel"
		l.text = STEP_TEXT[i]
		row.add_child(l)
		col.add_child(row)
	var bar := SegmentBar.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(260, 12)
	bar.segments = 12
	bar.gap = 3.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.mid_at = 1.0
	bar.high_at = 1.0
	bar.warn_at = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	var hint := Label.new()
	hint.name = "Hint"
	hint.theme_type_variation = &"HudSmall"
	hint.text = "Hold %s" % Hud._keys(prefixes.get(f, "") + "pull", 1)
	col.add_child(hint)
	add_child(plate)
	_prompts[f] = plate
	return plate


func _update_prompt(plate: PanelContainer, f: Flyer, chase: KiteChase) -> void:
	var step := chase.recovery_step()
	var rows := plate.get_node("Rows")
	for i in 3:
		var row := rows.get_node("Step%d" % i) as HBoxContainer
		var icon := row.get_node("Icon") as TextureRect
		var l := row.get_node("Text") as Label
		var done := i < step or chase.progress >= 1.0
		icon.texture = CHECK if done else STEP_ICONS[i]
		icon.self_modulate = done_color if done else (text_color if i == step else Color(text_color, 0.45))
		l.modulate = Color(1, 1, 1, 1.0 if i == step else 0.55)
	(rows.get_node("Bar") as SegmentBar).value = chase.progress
	var title := rows.get_node("Title") as Label
	var who: String = names.get(f, "")
	var words := "CAUGHT IT!" if chase.caught else "RECOVER YOUR KITE"
	title.text = words if who == "" else "%s: %s" % [who, words]
	var want := plate.get_combined_minimum_size()
	plate.size = want
	var area := get_viewport_rect().size
	var x := area.x * prompt_across - want.x * 0.5
	if game.is_two_player():
		var third := area.x / 3.0
		x = (third - want.x) * 0.5 + (0.0 if f == game.player else third * 2.0)
	plate.position = Vector2(x, area.y * prompt_height - want.y * 0.5)
