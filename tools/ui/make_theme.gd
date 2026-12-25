extends SceneTree
## Builds src/ui/theme.tres: the one theme every menu and the HUD share.
##
## Palette: warm orange-red accent, cream text, deep slate-blue panels at about 85%, one teal
## highlight, sun gold for the rarest things.
##
## Style "Arcade Slash" (docs/ui-and-characters.md):
## - buttons, status chips, the score pill, toasts, warning plates and bars lean forward.
##   They use StyleBoxFlat skew, which shifts the top edge right by SLANT x height / 2 and the
##   bottom edge left, so every slanted shape has the same angle whatever its height;
## - a button is dark glass (or orange for the main action) with a soft top-light, a darker
##   foot, a thin edge and an accent bar standing off its left end. On hover the edge lights
##   up and glows; pressed, it darkens (ButtonFx adds the lift, squash and light sweep);
## - panels and cards have cut corners, big at top left and bottom right and small at the
##   other two, so they lean the same way. Their edge is a thin accent line with a faint
##   second line inside it;
## - button icons are drawn in kite-shaped frames (tools/ui/make_icons.py); UiFx swaps them
##   in, so icons here are never tinted.
##
## Type: Shrikhand for the logo, screen titles, headings and banners; Bebas Neue for the
## clock, scores, numbers, card titles and callouts; Roboto for body text, and Roboto Bold
## with wide letter spacing for buttons (UiFx writes button text in capitals). Every font
## size comes from the one scale in SIZE.
##
## Widgets drawn in code (LevelRing, SegmentBar, TierFrame, StatusChip, ButtonFx, TitleText,
## BadgeIcon) read their colours from this theme too, under their own type names.
##
## Run:  Godot --headless --path . --script tools/ui/make_theme.gd
## after python3 tools/ui/make_ui_textures.py (the toggle and knob textures).

const OUT := "res://src/ui/theme.tres"

const ACCENT := Color("ef6a3a")
const ACCENT_HOVER := Color("ff7f4f")
const ACCENT_PRESSED := Color("c8512b")
const ACCENT_EDGE := Color("ffa173")
const ACCENT_LIP := Color("9c3c1f")
const CREAM := Color("f7ecd8")
const SLATE := Color("1b2638")
const SLATE_LIGHT := Color("26344b")
const SLATE_HOVER := Color("30425f")
const SLATE_DARK := Color("111a28")
const TEAL := Color("36c2b0")
const TEAL_LIGHT := Color("5fd8c8")
const SUN_GOLD := Color("f2a65a")
const GOLD_LIGHT := Color("ffd68a")
const SHADOW := Color("060a12")
## Team colours (kites, score, health): player red, rival violet (docs/art-direction.md).
const PLAYER := Color("d7263d")
const RIVAL := Color("9063ce")
## The kite workshop's effect line: better (green) and worse (red).
const BETTER := Color("72cf6e")
const WORSE := Color("ec5b4f")

const PANEL_ALPHA := 0.85
## The forward lean of buttons, chips, plates and bars (StyleBoxFlat skew.x, about 18 degrees).
const SLANT := 0.32
## How far a button's accent bar stands off its left end, and its width, px.
const BAR_GAP := 7
const BAR_WIDTH := 6

## The one type scale (px in the 1600 x 900 base viewport). Every label, button and HUD text uses one of these.
const SIZE := {
	"caption": 15,   # small capitals above values, badges, chips (the smallest text: 12 px on a 720p screen)
	"small": 16,     # secondary text, notes
	"body": 19,      # body text, buttons
	"lead": 23,      # subtitles, values
	"card": 28,      # card titles (Bebas)
	"heading": 40,   # panel headings (Shrikhand)
	"score": 44,     # scores (Bebas)
	"title": 56,     # screen titles (Shrikhand), clock (Bebas)
	"display": 80,   # big numbers on the result screen (Bebas)
	"banner": 104,   # match banners (Shrikhand)
	"logo": 150,     # the GHURI logo (Shrikhand)
}

var bebas: FontFile
var roboto: FontFile
var shrikhand: FontFile
var roboto_medium: FontVariation
var roboto_bold: FontVariation
var button_font: FontVariation
var caption_font: FontVariation


func _initialize() -> void:
	bebas = load("res://assets/fonts/BebasNeue-Regular.ttf")
	roboto = load("res://assets/fonts/Roboto-Variable.ttf")
	shrikhand = load("res://assets/fonts/Shrikhand-Regular.ttf")
	roboto_medium = _weight(500)
	roboto_bold = _weight(700)
	button_font = _weight(700, 2)
	caption_font = _weight(600, 1)
	var t := Theme.new()
	t.default_font = roboto
	t.default_font_size = SIZE.body
	_labels(t)
	_buttons(t)
	_panels(t)
	_bars(t)
	_controls(t)
	_hud(t)
	_story(t)
	_social(t)
	_festival(t)
	_widgets(t)
	var err := ResourceSaver.save(t, OUT)
	print("[make_theme] saved ", OUT, " -> ", error_string(err))
	quit()


func _weight(w: int, spacing := 0) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = roboto
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	v.spacing_glyph = spacing
	return v


## Cut corners: a big cut at top left and bottom right, a small one at the other two.
func _cut(sb: StyleBoxFlat, big: int) -> void:
	sb.corner_radius_top_left = big
	sb.corner_radius_bottom_right = big
	sb.corner_radius_top_right = maxi(big / 4, 2)
	sb.corner_radius_bottom_left = maxi(big / 4, 2)
	sb.corner_detail = 1


## A panel: fill with an outer shadow, a top-light, a soft inner shadow, a thin border, and a
## faint second line inside it. `big` is the corner cut (or the radius, when `cut` is false).
func _box(fill: Color, big: int, border: Color, border_width := 1, inner_alpha := 0.3,
		inner_width := 8, shadow_alpha := 0.28, shadow_size := 10,
		margins := Vector4(16, 12, 16, 12), light_alpha := 0.0, cut := true) -> LayeredStyleBox:
	var base := StyleBoxFlat.new()
	base.bg_color = fill
	_corners(base, big, cut)
	base.anti_aliasing_size = 1.0
	if shadow_alpha > 0.0:
		base.shadow_color = Color(SHADOW, shadow_alpha)
		base.shadow_size = shadow_size
		base.shadow_offset = Vector2(0, roundf(shadow_size * 0.35))
	var layers: Array[StyleBox] = [base]
	if light_alpha > 0.0:
		var light := _band(Color(1, 1, 1, light_alpha), SIDE_TOP, 30)
		_corners(light, big, cut)
		layers.append(light)
	if inner_alpha > 0.0:
		var inner := _band(Color(SHADOW, inner_alpha), -1, inner_width)
		_corners(inner, big, cut)
		layers.append(inner)
	layers.append(_line(border, border_width, big, cut))
	if cut and border_width > 0 and big >= 12:
		var second := _line(Color(CREAM, 0.06), 1, big, cut)
		second.set_expand_margin_all(-4)
		layers.append(second)
	return _layered(layers, margins)


func _corners(sb: StyleBoxFlat, big: int, cut: bool) -> void:
	if cut:
		_cut(sb, big)
	else:
		sb.set_corner_radius_all(big)


## A soft band along one side (or all sides, side -1): `c` at the edge fading to nothing
## `width` px in.
func _band(c: Color, side: int, width: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.draw_center = false
	if side < 0:
		b.set_border_width_all(width)
	else:
		b.set_border_width(side, width)
	b.border_color = c
	b.border_blend = true
	b.anti_aliasing_size = 1.0
	return b


func _line(c: Color, width: int, big: int, cut := true) -> StyleBoxFlat:
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_border_width_all(width)
	line.border_color = c
	_corners(line, big, cut)
	line.anti_aliasing_size = 1.0
	return line


## Lean a style box forward like the buttons (small rounded corners).
func _slant(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.skew = Vector2(SLANT, 0)
	sb.set_corner_radius_all(3)
	sb.corner_detail = 3
	sb.anti_aliasing_size = 1.0
	return sb


## A slanted button face: the fill (with an outer shadow or a coloured glow), a top-light, a
## darker foot, a hairline along the top, the edge, and the accent bar standing off the left
## end (none when `bar` is transparent).
func _slash(fill: Color, edge: Color, edge_w: int, bar: Color, light: float, foot: Color,
		glow: Color, glow_size: int, glow_y: int, margins: Vector4) -> LayeredStyleBox:
	var base := _slant(StyleBoxFlat.new())
	base.bg_color = fill
	if glow.a > 0.0 and glow_size > 0:
		base.shadow_color = glow
		base.shadow_size = glow_size
		base.shadow_offset = Vector2(0, glow_y)
	var layers: Array[StyleBox] = [base]
	if light > 0.0:
		layers.append(_slant(_band(Color(1, 1, 1, light), SIDE_TOP, 18)))
		var rim := _slant(_band(Color(1, 1, 1, minf(light * 1.8, 0.5)), SIDE_TOP, 1))
		rim.border_blend = false
		layers.append(rim)
	if foot.a > 0.0:
		layers.append(_slant(_band(foot, SIDE_BOTTOM, 12)))
	if edge.a > 0.0 and edge_w > 0:
		var e := StyleBoxFlat.new()
		e.draw_center = false
		e.set_border_width_all(edge_w)
		e.border_color = edge
		layers.append(_slant(e))
	if bar.a > 0.0:
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_width_left = BAR_WIDTH
		b.border_color = bar
		b.expand_margin_left = BAR_GAP + BAR_WIDTH
		layers.append(_slant(b))
	return _layered(layers, margins)


func _layered(layers: Array[StyleBox], margins: Vector4) -> LayeredStyleBox:
	var box := LayeredStyleBox.new()
	box.layers = layers
	box.content_margin_left = margins.x
	box.content_margin_top = margins.y
	box.content_margin_right = margins.z
	box.content_margin_bottom = margins.w
	return box


func _flat(fill: Color, radius: int, margins := Vector4(-1, -1, -1, -1), slanted := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.anti_aliasing_size = 1.0
	if slanted:
		s.skew = Vector2(SLANT, 0)
		s.corner_detail = 3
	s.content_margin_left = margins.x
	s.content_margin_top = margins.y
	s.content_margin_right = margins.z
	s.content_margin_bottom = margins.w
	return s


## Keyboard focus: a teal outline, slanted for buttons, cut for cards.
func _focus_ring(big: int, grow: float, slanted := true) -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = TEAL_LIGHT
	if slanted:
		_slant(focus)
	else:
		_cut(focus, big)
	focus.set_expand_margin_all(grow)
	focus.anti_aliasing_size = 1.0
	return focus


func _label(t: Theme, type: String, font: Font, size: int, color: Color,
		shadow := Color(0, 0, 0, 0), shadow_y := 0, outline := 0) -> void:
	t.set_type_variation(type, "Label")
	t.set_font(&"font", type, font)
	t.set_font_size(&"font_size", type, size)
	t.set_color(&"font_color", type, color)
	if shadow.a > 0.0:
		t.set_color(&"font_shadow_color", type, shadow)
		t.set_constant(&"shadow_offset_x", type, 0)
		t.set_constant(&"shadow_offset_y", type, shadow_y)
		t.set_constant(&"shadow_outline_size", type, outline)


func _labels(t: Theme) -> void:
	t.set_color(&"font_color", &"Label", CREAM)
	var drop := Color(SHADOW, 0.55)
	# Shrikhand: the logo, screen titles, headings, banners.
	_label(t, "LogoLabel", shrikhand, SIZE.logo, CREAM, Color(SHADOW, 0.5), 6, 4)
	_label(t, "TitleLabel", shrikhand, SIZE.title, CREAM, Color(SHADOW, 0.5), 4, 3)
	_label(t, "HeadingLabel", shrikhand, SIZE.heading, CREAM, drop, 3, 2)
	_label(t, "BannerLabel", shrikhand, SIZE.banner, CREAM, Color(SHADOW, 0.6), 6, 16)
	# Bebas Neue: card titles, callouts, big numbers.
	_label(t, "CardTitleLabel", bebas, SIZE.card, CREAM)
	_label(t, "BigCardTitleLabel", bebas, SIZE.score, CREAM, drop, 2)
	_label(t, "CalloutLabel", bebas, SIZE.heading, ACCENT, Color(SHADOW, 0.75), 3, 10)
	_label(t, "DisplayLabel", bebas, SIZE.display, CREAM, drop, 3)
	# Roboto: everything else.
	_label(t, "SubtitleLabel", roboto_medium, SIZE.lead, Color(CREAM, 0.92), Color(SHADOW, 0.5), 2)
	_label(t, "BodyLabel", roboto, SIZE.body, CREAM)
	_label(t, "DimLabel", roboto, SIZE.small, Color(CREAM, 0.72))
	_label(t, "CaptionLabel", caption_font, SIZE.caption, Color(CREAM, 0.62))
	_label(t, "ValueLabel", roboto_bold, SIZE.lead, CREAM)
	_label(t, "AccentLabel", roboto_bold, SIZE.small, ACCENT)
	_label(t, "TealLabel", roboto_bold, SIZE.small, TEAL)
	_label(t, "GoldLabel", roboto_bold, SIZE.small, GOLD_LIGHT)
	# The workshop's effect line: a change for the better or the worse.
	_label(t, "BetterLabel", roboto_bold, SIZE.small, BETTER)
	_label(t, "WorseLabel", roboto_bold, SIZE.small, WORSE)
	# Panel headings that sit on a darker strip (shop sections, gear check).
	_label(t, "SectionLabel", caption_font, SIZE.caption, Color(CREAM, 0.8))


func _set_button(t: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox,
		disabled: StyleBox, font_color: Color, icon_tint := Color.WHITE, icon_width := 38) -> void:
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, disabled)
	t.set_stylebox(&"focus", type, _focus_ring(3, 4.0))
	t.set_font(&"font", type, button_font)
	t.set_font_size(&"font_size", type, SIZE.body)
	t.set_color(&"font_color", type, font_color)
	t.set_color(&"font_hover_color", type, Color.WHITE)
	t.set_color(&"font_focus_color", type, font_color)
	t.set_color(&"font_pressed_color", type, Color.WHITE)
	t.set_color(&"font_hover_pressed_color", type, Color.WHITE)
	t.set_color(&"font_disabled_color", type, Color(CREAM, 0.38))
	t.set_color(&"font_outline_color", type, Color(SHADOW, 0.35))
	t.set_constant(&"outline_size", type, 0)
	# Framed icons keep their own colours; plain ones (quiet buttons) take the text colour.
	var hover_tint := icon_tint if icon_tint == Color.WHITE else Color.WHITE
	t.set_color(&"icon_normal_color", type, icon_tint)
	t.set_color(&"icon_hover_color", type, hover_tint)
	t.set_color(&"icon_focus_color", type, icon_tint)
	t.set_color(&"icon_pressed_color", type, hover_tint)
	t.set_color(&"icon_hover_pressed_color", type, hover_tint)
	t.set_color(&"icon_disabled_color", type, Color(icon_tint, 0.4))
	t.set_constant(&"h_separation", type, 14)
	t.set_constant(&"icon_max_width", type, icon_width)


func _buttons(t: Theme) -> void:
	var m := Vector4(22, 8, 30, 8)
	var none := Color(0, 0, 0, 0)
	var drop := Color(SHADOW, 0.45)
	# Default button: dark glass with an accent bar off its left end; on hover the edge lights
	# up and glows orange.
	_set_button(t, "Button",
		_slash(Color(SLATE_LIGHT, 0.95), Color(CREAM, 0.16), 1, ACCENT, 0.1, Color(SHADOW, 0.35), drop, 8, 4, m),
		_slash(SLATE_HOVER, ACCENT_EDGE, 2, ACCENT_HOVER, 0.16, Color(SHADOW, 0.3), Color(ACCENT, 0.5), 18, 0, m),
		_slash(SLATE_DARK, ACCENT, 2, ACCENT_PRESSED, 0.04, Color(SHADOW, 0.2), Color(SHADOW, 0.3), 3, 1, m),
		_slash(Color(SLATE, 0.6), Color(CREAM, 0.08), 1, Color(CREAM, 0.12), 0.0, none, none, 0, 0, m),
		CREAM)
	# Primary: the one main action on a screen (Start Game, Use, Play Again, Resume, Start).
	t.set_type_variation(&"PrimaryButton", &"Button")
	_set_button(t, "PrimaryButton",
		_slash(ACCENT, ACCENT_EDGE, 1, CREAM, 0.24, Color(ACCENT_LIP, 0.55), drop, 10, 4, m),
		_slash(ACCENT_HOVER, Color("ffd2b8"), 2, Color.WHITE, 0.3, Color(ACCENT_LIP, 0.45), Color(ACCENT, 0.62), 22, 0, m),
		_slash(ACCENT_PRESSED, ACCENT_EDGE, 1, CREAM, 0.08, Color(ACCENT_LIP, 0.6), Color(SHADOW, 0.3), 3, 1, m),
		_slash(Color(ACCENT, 0.32), Color(CREAM, 0.1), 1, Color(CREAM, 0.15), 0.0, none, none, 0, 0, m),
		Color.WHITE)
	# Teal: confirming a finished checklist (gear check), "in use".
	t.set_type_variation(&"TealButton", &"Button")
	var teal_lip := Color("1f7f73")
	_set_button(t, "TealButton",
		_slash(TEAL, TEAL_LIGHT, 1, CREAM, 0.22, Color(teal_lip, 0.55), drop, 10, 4, m),
		_slash(TEAL_LIGHT, Color("d2fbf5"), 2, Color.WHITE, 0.28, Color(teal_lip, 0.45), Color(TEAL, 0.6), 22, 0, m),
		_slash(Color("2a9c8e"), TEAL_LIGHT, 1, CREAM, 0.08, Color(teal_lip, 0.6), Color(SHADOW, 0.3), 3, 1, m),
		_slash(Color(TEAL, 0.25), Color(CREAM, 0.1), 1, Color(CREAM, 0.15), 0.0, none, none, 0, 0, m),
		SLATE_DARK)
	for c in [&"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(c, &"TealButton", SLATE_DARK)
	# Card buttons: a whole card is the button (location, kite, mode and gear cards). The card
	# content sits on top with mouse input passed through.
	var cm := Vector4(0, 0, 0, 0)
	var card := _box(Color(SLATE_LIGHT, 0.92), 16, Color(CREAM, 0.14), 1, 0.3, 8, 0.3, 10, cm, 0.06)
	var card_hover := _box(Color(SLATE_HOVER, 0.95), 16, ACCENT, 2, 0.25, 8, 0.0, 0, cm, 0.1)
	var hover_glow := card_hover.layers[0] as StyleBoxFlat
	hover_glow.shadow_color = Color(ACCENT, 0.4)
	hover_glow.shadow_size = 18
	hover_glow.shadow_offset = Vector2(0, 2)
	var card_pressed := _box(Color(SLATE_DARK, 0.95), 16, ACCENT, 2, 0.45, 10, 0.15, 4, cm)
	var card_locked := _box(Color(SLATE, 0.82), 16, Color(CREAM, 0.08), 1, 0.4, 10, 0.2, 6, cm)
	var selected := _box(Color(SLATE_HOVER, 0.97), 16, TEAL, 3, 0.25, 8, 0.0, 0, cm, 0.1)
	var sel_glow := selected.layers[0] as StyleBoxFlat
	sel_glow.shadow_color = Color(TEAL, 0.45)
	sel_glow.shadow_size = 18
	sel_glow.shadow_offset = Vector2.ZERO
	for type in ["CardButton", "CardButtonSelected", "CardButtonLocked"]:
		t.set_type_variation(type, &"Button")
		t.set_stylebox(&"focus", type, _focus_ring(18, 4.0, false))
		t.set_font(&"font", type, button_font)
		t.set_font_size(&"font_size", type, SIZE.body)
	t.set_stylebox(&"normal", &"CardButton", card)
	t.set_stylebox(&"disabled", &"CardButton", card_locked)
	t.set_stylebox(&"hover", &"CardButton", card_hover)
	t.set_stylebox(&"pressed", &"CardButton", card_pressed)
	t.set_stylebox(&"hover_pressed", &"CardButton", card_pressed)
	for st in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(st, &"CardButtonSelected", selected)
	for st in [&"normal", &"disabled"]:
		t.set_stylebox(st, &"CardButtonLocked", card_locked)
	var locked_hover := _box(Color(SLATE, 0.88), 16, Color(ACCENT, 0.6), 1, 0.4, 10, 0.2, 6, cm)
	for st in [&"hover", &"pressed", &"hover_pressed"]:
		t.set_stylebox(st, &"CardButtonLocked", locked_hover)
	# Choice buttons: the kite workshop's options. Card buttons with room round the text, a
	# smaller cut and a teal frame on the one chosen.
	var om := Vector4(14, 8, 14, 8)
	var choice_states := {
		&"ChoiceButton": [_box(Color(SLATE_LIGHT, 0.92), 10, Color(CREAM, 0.14), 1, 0.3, 6, 0.3, 8, om, 0.06),
			_box(Color(SLATE_HOVER, 0.95), 10, ACCENT, 2, 0.25, 6, 0.0, 0, om, 0.1),
			_box(Color(SLATE_DARK, 0.95), 10, ACCENT, 2, 0.45, 8, 0.15, 4, om)],
		&"ChoiceButtonSelected": [_box(Color(SLATE_HOVER, 0.97), 10, TEAL, 3, 0.25, 6, 0.0, 0, om, 0.1)],
		&"ChoiceButtonLocked": [_box(Color(SLATE, 0.82), 10, Color(CREAM, 0.08), 1, 0.4, 8, 0.2, 6, om),
			_box(Color(SLATE, 0.88), 10, Color(ACCENT, 0.6), 1, 0.4, 8, 0.2, 6, om)],
	}
	var choice_glow := (choice_states[&"ChoiceButtonSelected"][0] as LayeredStyleBox).layers[0] as StyleBoxFlat
	choice_glow.shadow_color = Color(TEAL, 0.45)
	choice_glow.shadow_size = 14
	choice_glow.shadow_offset = Vector2.ZERO
	for type: StringName in choice_states:
		var boxes: Array = choice_states[type]
		t.set_type_variation(type, &"Button")
		t.set_stylebox(&"focus", type, _focus_ring(10, 4.0, false))
		t.set_font(&"font", type, button_font)
		t.set_font_size(&"font_size", type, SIZE.small)
		var normal: StyleBox = boxes[0]
		var hover: StyleBox = boxes[1] if boxes.size() > 1 else normal
		var pressed: StyleBox = boxes[2] if boxes.size() > 2 else hover
		t.set_stylebox(&"normal", type, normal)
		t.set_stylebox(&"disabled", type, normal)
		t.set_stylebox(&"hover", type, hover)
		t.set_stylebox(&"pressed", type, pressed)
		t.set_stylebox(&"hover_pressed", type, pressed)
	# Quiet: small secondary actions (Back, Change kite, arrows). Bare until hovered, with a
	# plain icon in the text colour.
	t.set_type_variation(&"QuietButton", &"Button")
	var q := Vector4(16, 8, 18, 8)
	var clear := StyleBoxEmpty.new()
	clear.content_margin_left = q.x
	clear.content_margin_top = q.y
	clear.content_margin_right = q.z
	clear.content_margin_bottom = q.w
	_set_button(t, "QuietButton", clear,
		_slash(Color(SLATE_HOVER, 0.78), Color(ACCENT, 0.75), 1, ACCENT, 0.08, none, none, 0, 0, q),
		_slash(Color(SLATE_DARK, 0.88), ACCENT, 1, ACCENT_PRESSED, 0.0, none, none, 0, 0, q),
		clear, Color(CREAM, 0.85), Color(CREAM, 0.85), 22)
	t.set_font_size(&"font_size", &"QuietButton", SIZE.small)


func _panels(t: Theme) -> void:
	var panel := _box(Color(SLATE, PANEL_ALPHA), 22, Color(ACCENT, 0.55), 1, 0.35, 10, 0.35, 14,
		Vector4(26, 22, 26, 22), 0.05)
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	t.set_stylebox(&"panel", &"Panel", panel)
	# Kite cards and tiles.
	var cm := Vector4(14, 12, 14, 14)
	t.set_type_variation(&"CardPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"CardPanel", _box(Color(SLATE_LIGHT, 0.9), 16, Color(CREAM, 0.12), 1, 0.3, 8, 0.25, 8, cm, 0.06))
	t.set_type_variation(&"CardPanelSelected", &"PanelContainer")
	var sel := _box(Color(SLATE_HOVER, 0.95), 16, TEAL, 3, 0.25, 8, 0.0, 0, cm, 0.08)
	var glow := (sel.layers[0] as StyleBoxFlat)
	glow.shadow_color = Color(TEAL, 0.35)
	glow.shadow_size = 14
	glow.shadow_offset = Vector2.ZERO
	t.set_stylebox(&"panel", &"CardPanelSelected", sel)
	# A player's own panel in two-player setup: the team colour along the top edge.
	for pair in [["PlayerOnePanel", PLAYER], ["PlayerTwoPanel", RIVAL]]:
		t.set_type_variation(pair[0], &"PanelContainer")
		var pp := _box(Color(SLATE, PANEL_ALPHA), 22, Color(pair[1], 0.9), 2, 0.35, 10, 0.35, 14,
			Vector4(24, 20, 24, 20), 0.05)
		var top := _line(pair[1], 0, 22)
		top.border_width_top = 6
		pp.layers.append(top)
		t.set_stylebox(&"panel", pair[0], pp)
	# Inset well: a darker area inside a panel (previews, stat blocks).
	t.set_type_variation(&"InsetPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"InsetPanel", _box(Color(SLATE_DARK, 0.62), 12, Color(CREAM, 0.07), 1, 0.45, 10, 0.0, 0,
		Vector4(14, 12, 14, 12)))
	# Stat tile: an icon, a value and a caption, with a teal mark down the left edge.
	t.set_type_variation(&"TilePanel", &"PanelContainer")
	var tile := _box(Color(SLATE_LIGHT, 0.78), 12, Color(CREAM, 0.1), 1, 0.25, 8, 0.2, 6,
		Vector4(14, 12, 16, 12), 0.07)
	var mark := _line(Color(TEAL, 0.85), 0, 12)
	mark.border_width_left = 3
	tile.layers.append(mark)
	t.set_stylebox(&"panel", &"TilePanel", tile)
	# Rivalry board rows: plain, and the player's own with a teal mark down the left edge.
	t.set_type_variation(&"BoardRowPanel", &"PanelContainer")
	var row_plain := StyleBoxEmpty.new()
	row_plain.content_margin_left = 10
	row_plain.content_margin_right = 8
	row_plain.content_margin_top = 2
	row_plain.content_margin_bottom = 2
	t.set_stylebox(&"panel", &"BoardRowPanel", row_plain)
	t.set_type_variation(&"BoardRowMinePanel", &"PanelContainer")
	var row_mine := _box(Color(SLATE_HOVER, 0.85), 6, Color(TEAL, 0.5), 1, 0.0, 1, 0.0, 0,
		Vector4(10, 2, 8, 2), 0.06)
	var row_mark := _line(Color(TEAL, 0.95), 0, 6)
	row_mark.border_width_left = 4
	row_mine.layers.append(row_mark)
	t.set_stylebox(&"panel", &"BoardRowMinePanel", row_mine)
	# Small badges (lock, "in use", tier).
	t.set_type_variation(&"BadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"BadgePanel", _box(Color(SLATE_DARK, 0.94), 8, Color(ACCENT, 0.8), 1, 0.0, 1, 0.4, 6,
		Vector4(9, 4, 11, 4), 0.1))
	t.set_type_variation(&"TealBadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"TealBadgePanel", _box(Color(TEAL, 0.95), 8, TEAL_LIGHT, 1, 0.0, 1, 0.3, 4,
		Vector4(9, 4, 11, 4), 0.25))
	t.set_type_variation(&"GoldBadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"GoldBadgePanel", _box(Color(SUN_GOLD, 0.95), 8, GOLD_LIGHT, 1, 0.0, 1, 0.3, 4,
		Vector4(9, 4, 11, 4), 0.3))
	# Round level badge (kept for small places; the menus use LevelRing).
	t.set_type_variation(&"LevelCircle", &"PanelContainer")
	t.set_stylebox(&"panel", &"LevelCircle", _box(TEAL, 32, TEAL_LIGHT, 2, 0.3, 7, 0.3, 6, Vector4(0, 0, 0, 0), 0.0, false))
	_label(t, "LevelNumberLabel", bebas, SIZE.score, CREAM, Color(SHADOW, 0.5), 2)
	# Full-screen dim behind the pause menu, the result screen and menu panels.
	t.set_type_variation(&"DimPanel", &"Panel")
	t.set_stylebox(&"panel", &"DimPanel", _flat(Color(SHADOW, 0.6), 0))
	# Separator line.
	var sep := StyleBoxLine.new()
	sep.color = Color(CREAM, 0.14)
	sep.thickness = 1
	t.set_stylebox(&"separator", &"HSeparator", sep)
	t.set_constant(&"separation", &"HSeparator", 14)
	# Tooltips.
	t.set_stylebox(&"panel", &"TooltipPanel", _box(Color(SLATE_DARK, 0.95), 8, Color(ACCENT, 0.5), 1, 0.2, 4, 0.3, 6,
		Vector4(10, 6, 10, 6)))
	t.set_color(&"font_color", &"TooltipLabel", CREAM)
	t.set_font_size(&"font_size", &"TooltipLabel", SIZE.small)


## A slanted bar: a faint track and a fill, both leaning like the buttons.
func _bar(t: Theme, type: String, fill: Color, radius := 2) -> void:
	t.set_type_variation(type, &"ProgressBar")
	t.set_stylebox(&"background", type, _flat(Color(CREAM, 0.13), radius, Vector4(-1, -1, -1, -1), true))
	t.set_stylebox(&"fill", type, _flat(fill, radius, Vector4(-1, -1, -1, -1), true))


func _bars(t: Theme) -> void:
	t.set_stylebox(&"background", &"ProgressBar", _flat(Color(CREAM, 0.13), 2, Vector4(-1, -1, -1, -1), true))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(ACCENT, 2, Vector4(-1, -1, -1, -1), true))
	t.set_font(&"font", &"ProgressBar", roboto_medium)
	t.set_font_size(&"font_size", &"ProgressBar", SIZE.caption)
	t.set_color(&"font_color", &"ProgressBar", CREAM)
	_bar(t, "XpBar", TEAL)
	_bar(t, "StatBar", ACCENT)
	_bar(t, "TensionBar", ACCENT)
	_bar(t, "PlayerHealthBar", PLAYER)
	_bar(t, "RivalHealthBar", RIVAL)


func _controls(t: Theme) -> void:
	# Slider (volume).
	var track := _flat(Color(CREAM, 0.15), 2, Vector4(0, 3, 0, 3), true)
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", _flat(TEAL, 2, Vector4(0, 3, 0, 3), true))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _flat(TEAL_LIGHT, 2, Vector4(0, 3, 0, 3), true))
	t.set_icon(&"grabber", &"HSlider", load("res://assets/ui/knob.png"))
	t.set_icon(&"grabber_highlight", &"HSlider", load("res://assets/ui/knob_hover.png"))
	t.set_icon(&"grabber_disabled", &"HSlider", load("res://assets/ui/knob.png"))
	# Toggle switch (CheckButton).
	var none := StyleBoxEmpty.new()
	none.content_margin_left = 4
	none.content_margin_right = 4
	none.content_margin_top = 6
	none.content_margin_bottom = 6
	for s in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(s, &"CheckButton", none)
	t.set_stylebox(&"focus", &"CheckButton", _focus_ring(8, 2.0, false))
	var on := load("res://assets/ui/toggle_on.png") as Texture2D
	var off := load("res://assets/ui/toggle_off.png") as Texture2D
	t.set_icon(&"checked", &"CheckButton", on)
	t.set_icon(&"unchecked", &"CheckButton", off)
	t.set_icon(&"checked_disabled", &"CheckButton", on)
	t.set_icon(&"unchecked_disabled", &"CheckButton", off)
	# Don't inherit Button's icon width cap, which would shrink the switch.
	t.set_constant(&"icon_max_width", &"CheckButton", 0)
	t.set_font(&"font", &"CheckButton", roboto)
	t.set_font_size(&"font_size", &"CheckButton", SIZE.body)
	t.set_color(&"font_color", &"CheckButton", CREAM)
	t.set_color(&"font_hover_color", &"CheckButton", Color.WHITE)
	t.set_color(&"font_pressed_color", &"CheckButton", CREAM)
	t.set_color(&"font_hover_pressed_color", &"CheckButton", Color.WHITE)
	t.set_color(&"font_focus_color", &"CheckButton", CREAM)
	# Text field (LineEdit: the online login, adding a friend): a dark inset box with cut
	# corners; focus draws a teal outline over it.
	var field := _box(SLATE_DARK, 6, Color(CREAM, 0.2), 1, 0.4, 6, 0.0, 0, Vector4(14, 10, 14, 10))
	t.set_stylebox(&"normal", &"LineEdit", field)
	t.set_stylebox(&"read_only", &"LineEdit", _box(Color(SLATE_DARK, 0.6), 6, Color(CREAM, 0.1), 1, 0.3, 6,
		0.0, 0, Vector4(14, 10, 14, 10)))
	t.set_stylebox(&"focus", &"LineEdit", _focus_ring(6, 0.0, false))
	t.set_font(&"font", &"LineEdit", roboto)
	t.set_font_size(&"font_size", &"LineEdit", SIZE.body)
	t.set_color(&"font_color", &"LineEdit", CREAM)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(CREAM, 0.38))
	t.set_color(&"font_uneditable_color", &"LineEdit", Color(CREAM, 0.5))
	t.set_color(&"caret_color", &"LineEdit", TEAL_LIGHT)
	t.set_color(&"selection_color", &"LineEdit", Color(TEAL, 0.35))
	t.set_color(&"font_selected_color", &"LineEdit", Color.WHITE)
	t.set_constant(&"minimum_character_width", &"LineEdit", 8)


func _hud(t: Theme) -> void:
	var hm := Vector4(16, 12, 16, 12)
	t.set_type_variation(&"HudPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"HudPanel", _box(Color(SLATE, PANEL_ALPHA), 16, Color(ACCENT, 0.5), 1, 0.35, 9, 0.25, 8, hm, 0.05))
	# A line card in a team colour: a coloured strip down the left edge.
	for pair in [["PlayerCard", PLAYER], ["RivalCard", RIVAL]]:
		t.set_type_variation(pair[0], &"PanelContainer")
		var card := _box(Color(SLATE, PANEL_ALPHA), 18, Color(pair[1], 0.6), 1, 0.35, 9, 0.25, 8,
			Vector4(22, 12, 16, 12), 0.05)
		var strip := _line(pair[1], 0, 18)
		strip.border_width_left = 6
		card.layers.append(strip)
		t.set_stylebox(&"panel", pair[0], card)
	# The scoreboard: a slanted plate with a player-red block at its left end and a rival
	# violet one at its right.
	t.set_type_variation(&"HudPill", &"PanelContainer")
	var pill_base := _slant(StyleBoxFlat.new())
	pill_base.bg_color = Color(SLATE, 0.92)
	pill_base.shadow_color = Color(SHADOW, 0.4)
	pill_base.shadow_size = 12
	pill_base.shadow_offset = Vector2(0, 4)
	var pill_ends := _slant(StyleBoxFlat.new())
	pill_ends.draw_center = false
	pill_ends.border_width_left = 16
	pill_ends.border_color = PLAYER
	var pill_right := _slant(StyleBoxFlat.new())
	pill_right.draw_center = false
	pill_right.border_width_right = 16
	pill_right.border_color = RIVAL
	var pill_edge := _slant(StyleBoxFlat.new())
	pill_edge.draw_center = false
	pill_edge.set_border_width_all(1)
	pill_edge.border_color = Color(CREAM, 0.2)
	t.set_stylebox(&"panel", &"HudPill", _layered([pill_base,
		_slant(_band(Color(1, 1, 1, 0.08), SIDE_TOP, 22)), _slant(_band(Color(SHADOW, 0.35), SIDE_BOTTOM, 12)),
		pill_ends, pill_right, pill_edge], Vector4(42, 2, 42, 2)))
	# Toasts: launch, landing and pack-up prompts, control hints.
	t.set_type_variation(&"ToastPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"ToastPanel", _plate(Color(SLATE, 0.9), TEAL, Color(TEAL, 0.7), 1, Color(SHADOW, 0.3), 8,
		Vector4(24, 8, 24, 8)))
	# Warning plates: the callout under the scoreboard ("LINES CROSSED - PULL!", "SINKING"...).
	t.set_type_variation(&"CalloutPlate", &"PanelContainer")
	t.set_stylebox(&"panel", &"CalloutPlate", _plate(Color(SLATE_DARK, 0.92), ACCENT, ACCENT, 2, Color(ACCENT, 0.45), 16,
		Vector4(30, 4, 30, 4)))
	t.set_type_variation(&"DangerPlate", &"PanelContainer")
	t.set_stylebox(&"panel", &"DangerPlate", _plate(Color(Color("2a0c14"), 0.92), PLAYER, Color("ff6b7d"), 2,
		Color(PLAYER, 0.55), 18, Vector4(30, 4, 30, 4)))
	t.set_type_variation(&"InfoPlate", &"PanelContainer")
	t.set_stylebox(&"panel", &"InfoPlate", _plate(Color(SLATE_DARK, 0.92), TEAL, TEAL_LIGHT, 2, Color(TEAL, 0.4), 14,
		Vector4(30, 4, 30, 4)))
	_label(t, "PlateLabel", bebas, SIZE.heading, CREAM, Color(SHADOW, 0.7), 2)
	# The band behind the big match banners: a wide slanted strip with accent rules.
	t.set_type_variation(&"BannerPlate", &"Panel")
	var band := _slant(StyleBoxFlat.new())
	band.bg_color = Color(SLATE_DARK, 0.66)
	band.border_width_top = 4
	band.border_width_bottom = 4
	band.border_color = ACCENT
	band.shadow_color = Color(SHADOW, 0.35)
	band.shadow_size = 26
	t.set_stylebox(&"panel", &"BannerPlate", _layered([band, _slant(_band(Color(1, 1, 1, 0.06), SIDE_TOP, 40))],
		Vector4(80, 0, 80, 6)))
	# Small team-colour blocks on the scoreboard.
	t.set_type_variation(&"PlayerChip", &"Panel")
	t.set_stylebox(&"panel", &"PlayerChip", _flat(PLAYER, 2, Vector4(-1, -1, -1, -1), true))
	t.set_type_variation(&"RivalChip", &"Panel")
	t.set_stylebox(&"panel", &"RivalChip", _flat(RIVAL, 2, Vector4(-1, -1, -1, -1), true))
	# HUD text.
	_label(t, "HudLabel", roboto, SIZE.small, CREAM, Color(SHADOW, 0.6), 1)
	_label(t, "HudSmall", caption_font, SIZE.caption, Color(CREAM, 0.66))
	_label(t, "HudCaption", roboto_medium, SIZE.body, Color(CREAM, 0.95), Color(SHADOW, 0.85), 1, 5)
	_label(t, "HudNumber", roboto_bold, SIZE.lead, CREAM)
	_label(t, "ScoreLabel", bebas, SIZE.score, CREAM)
	_label(t, "TimerLabel", bebas, SIZE.title, CREAM)
	# Status chips: icon + word in a small pill.
	t.set_type_variation(&"ChipLabel", &"Label")
	t.set_font(&"font", &"ChipLabel", caption_font)
	t.set_font_size(&"font_size", &"ChipLabel", SIZE.caption)
	t.set_color(&"font_color", &"ChipLabel", CREAM)


## The story: the dialogue box (who speaks, in their own colour, and the line), the task plate
## under the scoreboard and the chapter cards (on the BannerPlate band).
func _story(t: Theme) -> void:
	t.set_type_variation(&"DialoguePanel", &"PanelContainer")
	var box := _box(Color(SLATE_DARK, 0.93), 20, Color(SUN_GOLD, 0.55), 1, 0.35, 10, 0.4, 16,
		Vector4(28, 14, 28, 16), 0.05)
	var rule := _line(SUN_GOLD, 0, 20)
	rule.border_width_top = 4
	box.layers.append(rule)
	t.set_stylebox(&"panel", &"DialoguePanel", box)
	_label(t, "DialogueSpeaker", bebas, SIZE.card, GOLD_LIGHT, Color(SHADOW, 0.6), 2)
	# Speaker colours (the player and the rival in their team text colours).
	t.set_color(&"uncle", &"DialogueSpeaker", GOLD_LIGHT)
	t.set_color(&"you", &"DialogueSpeaker", Color("e15c6d"))
	t.set_color(&"little_brother", &"DialogueSpeaker", TEAL_LIGHT)
	t.set_color(&"rival", &"DialogueSpeaker", Color("a283db"))
	_label(t, "DialogueText", roboto_medium, SIZE.lead, CREAM, Color(SHADOW, 0.5), 1)
	t.set_type_variation(&"TaskPlate", &"PanelContainer")
	t.set_stylebox(&"panel", &"TaskPlate", _plate(Color(SLATE_DARK, 0.92), SUN_GOLD, GOLD_LIGHT, 2,
		Color(SUN_GOLD, 0.3), 14, Vector4(30, 6, 30, 6)))
	_label(t, "TaskLabel", bebas, SIZE.card, CREAM, Color(SHADOW, 0.7), 2)
	_label(t, "TaskProgressLabel", bebas, SIZE.card, GOLD_LIGHT, Color(SHADOW, 0.7), 2)
	_label(t, "ChapterNumber", bebas, SIZE.heading, GOLD_LIGHT, Color(SHADOW, 0.7), 3)
	_label(t, "ChapterTitle", shrikhand, SIZE.display, CREAM, Color(SHADOW, 0.6), 5, 12)
	_label(t, "ChapterLine", roboto_medium, SIZE.lead, Color(CREAM, 0.92), Color(SHADOW, 0.6), 2)


## The neighbours' speech bubbles over the rooftops (SpeechBubbles): a cream bubble with a dark
## edge and dark words, so it reads against the sky and the haze. The tail is drawn in code
## in the same colours (SpeechBubble's fill_color and edge_color).
func _social(t: Theme) -> void:
	t.set_type_variation(&"SpeechBubble", &"PanelContainer")
	var bubble := _flat(Color(CREAM, 0.96), 14, Vector4(16, 8, 16, 9))
	bubble.border_color = SLATE_DARK
	bubble.set_border_width_all(2)
	bubble.shadow_color = Color(SHADOW, 0.3)
	bubble.shadow_size = 6
	bubble.shadow_offset = Vector2(0, 3)
	t.set_stylebox(&"panel", &"SpeechBubble", bubble)
	t.set_color(&"fill_color", &"SpeechBubble", Color(CREAM, 0.96))
	t.set_color(&"edge_color", &"SpeechBubble", SLATE_DARK)
	_label(t, "SpeechLabel", roboto_medium, SIZE.body, SLATE_DARK)


## The main menu's festival banner: a wide slanted button, its accent bar and edge in the
## festival's colour (festival_banner.gd tints a copy).
func _festival(t: Theme) -> void:
	t.set_type_variation(&"FestivalBanner", &"Button")
	var m := Vector4(0, 0, 0, 0)
	_set_button(t, "FestivalBanner",
		_slash(Color(SLATE_DARK, 0.9), Color(SUN_GOLD, 0.7), 1, SUN_GOLD, 0.1, Color(SHADOW, 0.3),
			Color(SHADOW, 0.5), 12, 4, m),
		_slash(Color(SLATE, 0.96), GOLD_LIGHT, 2, GOLD_LIGHT, 0.16, Color(SHADOW, 0.3), Color(SUN_GOLD, 0.5), 22, 0, m),
		_slash(SLATE_DARK, SUN_GOLD, 2, SUN_GOLD, 0.04, Color(SHADOW, 0.2), Color(SHADOW, 0.3), 3, 1, m),
		_slash(Color(SLATE_DARK, 0.8), Color(CREAM, 0.1), 1, SUN_GOLD, 0.0, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, m),
		CREAM)
	_label(t, "FestivalName", shrikhand, SIZE.card, CREAM, Color(SHADOW, 0.6), 3, 4)
	_label(t, "FestivalClock", bebas, SIZE.card, GOLD_LIGHT, Color(SHADOW, 0.7), 2)
	_label(t, "FestivalNote", roboto_medium, SIZE.small, Color(CREAM, 0.88), Color(SHADOW, 0.6), 1)


## A slanted plate (toasts, warnings): fill, a solid block at the left end in `block`, a
## top-light, an edge, and a glow (or shadow).
func _plate(fill: Color, block: Color, edge: Color, edge_w: int, glow: Color, glow_size: int,
		margins: Vector4) -> LayeredStyleBox:
	var base := _slant(StyleBoxFlat.new())
	base.bg_color = fill
	base.shadow_color = glow
	base.shadow_size = glow_size
	var end_block := _slant(StyleBoxFlat.new())
	end_block.draw_center = false
	end_block.border_width_left = 10
	end_block.border_color = block
	var e := _slant(StyleBoxFlat.new())
	e.draw_center = false
	e.set_border_width_all(edge_w)
	e.border_color = edge
	return _layered([base, _slant(_band(Color(1, 1, 1, 0.07), SIDE_TOP, 16)), end_block, e], margins)


## Colours for the widgets drawn in code. Each reads its own type here.
func _widgets(t: Theme) -> void:
	# The slant every code-drawn slanted shape uses (percent, StyleBoxFlat skew x 100).
	t.set_constant(&"slant_percent", &"Slash", roundi(SLANT * 100.0))
	# LevelRing: XP progress round a level number, with a soft halo and tick marks.
	t.set_color(&"track_color", &"LevelRing", Color(CREAM, 0.12))
	t.set_color(&"ring_color", &"LevelRing", TEAL)
	t.set_color(&"ring_end_color", &"LevelRing", TEAL_LIGHT)
	t.set_color(&"disc_color", &"LevelRing", Color(SLATE_DARK, 0.92))
	t.set_color(&"number_color", &"LevelRing", CREAM)
	t.set_color(&"glow_color", &"LevelRing", Color(TEAL, 0.32))
	t.set_color(&"tick_color", &"LevelRing", Color(CREAM, 0.22))
	# BadgeIcon: profile badges, kite-shaped medals (gold when earned).
	t.set_color(&"earned_color", &"BadgeIcon", SUN_GOLD)
	t.set_color(&"earned_light", &"BadgeIcon", GOLD_LIGHT)
	t.set_color(&"glow_color", &"BadgeIcon", Color(SUN_GOLD, 0.4))
	t.set_color(&"icon_earned", &"BadgeIcon", SLATE_DARK)
	t.set_color(&"locked_fill", &"BadgeIcon", Color(SLATE_DARK, 0.92))
	t.set_color(&"locked_edge", &"BadgeIcon", Color(CREAM, 0.16))
	t.set_color(&"icon_locked", &"BadgeIcon", Color(CREAM, 0.3))
	t.set_font(&"font", &"LevelRing", bebas)
	t.set_font(&"caption_font", &"LevelRing", caption_font)
	# SegmentBar: tension and reel speed in blocks.
	t.set_color(&"empty_color", &"SegmentBar", Color(CREAM, 0.12))
	t.set_color(&"low_color", &"SegmentBar", TEAL)
	t.set_color(&"mid_color", &"SegmentBar", ACCENT)
	t.set_color(&"high_color", &"SegmentBar", PLAYER)
	t.set_color(&"glow_color", &"SegmentBar", Color("ff3b52", 0.6))
	# TierFrame: the kite shop's rarity frames.
	t.set_color(&"common", &"TierFrame", Color("d9cbb2"))
	t.set_color(&"rare", &"TierFrame", TEAL_LIGHT)
	t.set_color(&"epic", &"TierFrame", ACCENT_HOVER)
	t.set_color(&"legendary", &"TierFrame", SUN_GOLD)
	t.set_color(&"plate_color", &"TierFrame", Color(SLATE_DARK, 0.9))
	t.set_font(&"font", &"TierFrame", caption_font)
	t.set_font_size(&"font_size", &"TierFrame", SIZE.caption)
	# StatusChip: HUD status chips (slanted, a block of the kind's colour at the left end).
	t.set_color(&"fill", &"StatusChip", Color(SLATE_DARK, 0.9))
	t.set_color(&"info", &"StatusChip", TEAL)
	t.set_color(&"warn", &"StatusChip", ACCENT)
	t.set_color(&"danger", &"StatusChip", PLAYER)
	t.set_color(&"rival", &"StatusChip", RIVAL)
	t.set_font(&"font", &"StatusChip", caption_font)
	t.set_font_size(&"font_size", &"StatusChip", SIZE.caption)
	# EffectArrow: the workshop's up and down arrows (colour says better or worse).
	t.set_color(&"better", &"EffectArrow", BETTER)
	t.set_color(&"worse", &"EffectArrow", WORSE)
	t.set_color(&"shadow", &"EffectArrow", Color(SHADOW, 0.5))
	# ButtonFx: the hover sheen on every button.
	t.set_color(&"sheen_color", &"ButtonFx", Color(1, 1, 1, 0.3))
	t.set_color(&"card_sheen_color", &"ButtonFx", Color(1, 0.96, 0.88, 0.2))
	# The brighter sweep when a button or card becomes the chosen one.
	t.set_color(&"select_color", &"ButtonFx", Color(1, 1, 1, 0.55))
	t.set_color(&"card_select_color", &"ButtonFx", Color(1, 0.97, 0.9, 0.5))
	# TitleText: the layered logo.
	t.set_color(&"fill_top", &"TitleText", Color("fff6e4"))
	t.set_color(&"fill_bottom", &"TitleText", GOLD_LIGHT)
	t.set_color(&"outline_inner", &"TitleText", ACCENT)
	t.set_color(&"outline_outer", &"TitleText", Color("2a1420"))
	t.set_color(&"shadow", &"TitleText", Color(SHADOW, 0.55))
	t.set_color(&"glow", &"TitleText", Color(SUN_GOLD, 0.5))
	t.set_font(&"font", &"TitleText", shrikhand)
	t.set_font_size(&"font_size", &"TitleText", SIZE.logo)
	# KeyCap: input keys drawn in the control layouts.
	t.set_color(&"cap_color", &"KeyCap", Color(CREAM, 0.95))
	t.set_color(&"cap_lip", &"KeyCap", Color("b9ab94"))
	t.set_color(&"text_color", &"KeyCap", SLATE_DARK)
	t.set_font(&"font", &"KeyCap", roboto_bold)
	t.set_font_size(&"font_size", &"KeyCap", SIZE.caption)
	# CheckTick: the gear check's round check boxes.
	t.set_color(&"ring_color", &"CheckTick", Color(CREAM, 0.45))
	t.set_color(&"fill_color", &"CheckTick", TEAL)
	t.set_color(&"tick_color", &"CheckTick", SLATE_DARK)
	t.set_color(&"glow_color", &"CheckTick", Color(TEAL_LIGHT, 0.5))
	# PartIcon: the gear check's kite parts (the part bright, the rest of the kite faint).
	t.set_color(&"faint_color", &"PartIcon", Color(CREAM, 0.3))
	t.set_color(&"part_color", &"PartIcon", Color(CREAM, 0.9))
	t.set_color(&"done_color", &"PartIcon", TEAL_LIGHT)
	# Team colours, for code that needs them (HUD, two-player panels).
	t.set_color(&"player_one", &"Team", PLAYER)
	t.set_color(&"player_two", &"Team", RIVAL)
	t.set_color(&"player_one_text", &"Team", Color("e15c6d"))
	t.set_color(&"player_two_text", &"Team", Color("a283db"))
