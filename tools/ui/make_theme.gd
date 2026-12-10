extends SceneTree
## Builds src/ui/theme.tres: the one theme every menu and the HUD share.
##
## Palette: warm orange-red accent, cream text, deep slate-blue panels at about 85%, one teal
## highlight, sun gold for the rarest things. Panels have 14 px corners and buttons 10 px.
## Buttons are raised faces: a fill with a darker lip along the bottom, a soft top-light
## (assets/ui/gloss.png), a thin border and a shadow that turns into a glow on hover. Pressed,
## the face drops onto its lip.
##
## Type: Shrikhand for the logo, screen titles, headings and banners; Bebas Neue for the
## clock, scores, numbers, card titles and callouts; Roboto for body text, and Roboto Bold
## with wide letter spacing for buttons (UiFx writes button text in capitals). Every font
## size comes from the one scale in SIZE.
##
## Widgets drawn in code (LevelRing, SegmentBar, TierFrame, StatusChip, ButtonFx, TitleText)
## read their colours from this theme too, under their own type names.
##
## Run:  Godot --headless --path . --script tools/ui/make_theme.gd
## after python3 tools/ui/make_ui_textures.py (the gloss, toggle and knob textures).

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

const PANEL_ALPHA := 0.85

## The one type scale (px in the 1600 x 900 base viewport). Every label, button and HUD text uses one of these.
const SIZE := {
	"caption": 13,   # small capitals above values, badges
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
var gloss: Texture2D


func _initialize() -> void:
	bebas = load("res://assets/fonts/BebasNeue-Regular.ttf")
	roboto = load("res://assets/fonts/Roboto-Variable.ttf")
	shrikhand = load("res://assets/fonts/Shrikhand-Regular.ttf")
	gloss = load("res://assets/ui/gloss.png")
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


## A rounded panel: fill with an outer shadow, a soft inner shadow and a thin border on top.
func _box(fill: Color, radius: int, border: Color, border_width := 1, inner_alpha := 0.3,
		inner_width := 8, shadow_alpha := 0.28, shadow_size := 10,
		margins := Vector4(16, 12, 16, 12), gloss_alpha := 0.0) -> LayeredStyleBox:
	var base := StyleBoxFlat.new()
	base.bg_color = fill
	base.set_corner_radius_all(radius)
	base.anti_aliasing_size = 1.0
	if shadow_alpha > 0.0:
		base.shadow_color = Color(SHADOW, shadow_alpha)
		base.shadow_size = shadow_size
		base.shadow_offset = Vector2(0, roundf(shadow_size * 0.35))
	var layers: Array[StyleBox] = [base]
	if gloss_alpha > 0.0:
		layers.append(_gloss(gloss_alpha))
	if inner_alpha > 0.0:
		var inner := StyleBoxFlat.new()
		inner.draw_center = false
		inner.set_border_width_all(inner_width)
		inner.border_color = Color(SHADOW, inner_alpha)
		inner.border_blend = true
		inner.set_corner_radius_all(radius)
		inner.anti_aliasing_size = 1.0
		layers.append(inner)
	layers.append(_line(border, border_width, radius))
	return _layered(layers, margins)


## A raised button face: the fill with a darker lip along the bottom edge, a top-light, a
## hairline highlight along the top, a border, and an outer shadow (or a coloured glow).
## `drop` > 0 draws it pressed: the face sits that many pixels lower, onto its lip.
func _face(fill: Color, lip: Color, lip_px: int, gloss_alpha: float, border: Color, border_w: int,
		radius: int, shadow: Color, shadow_size: int, shadow_y: int, margins: Vector4,
		drop := 0) -> LayeredStyleBox:
	var base := StyleBoxFlat.new()
	base.bg_color = fill
	base.set_corner_radius_all(radius)
	base.anti_aliasing_size = 1.0
	base.border_width_bottom = maxi(lip_px - drop, 0)
	base.border_color = lip
	base.expand_margin_top = -drop
	if shadow.a > 0.0:
		base.shadow_color = shadow
		base.shadow_size = shadow_size
		base.shadow_offset = Vector2(0, shadow_y)
	var layers: Array[StyleBox] = [base]
	if gloss_alpha > 0.0:
		var g := _gloss(gloss_alpha)
		g.expand_margin_top = -drop
		g.expand_margin_bottom = -maxi(lip_px - drop, 0)
		layers.append(g)
	var hi := _line(Color(1, 1, 1, 0.22), 0, radius)
	hi.border_width_top = 1
	hi.expand_margin_top = -drop
	layers.append(hi)
	var edge := _line(border, border_w, radius)
	edge.expand_margin_top = -drop
	layers.append(edge)
	return _layered(layers, margins + Vector4(0, drop, 0, lip_px - drop))


func _gloss(alpha: float) -> StyleBoxTexture:
	var g := StyleBoxTexture.new()
	g.texture = gloss
	g.set_texture_margin_all(14)
	g.modulate_color = Color(1, 1, 1, alpha)
	return g


func _line(c: Color, width: int, radius: int) -> StyleBoxFlat:
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_border_width_all(width)
	line.border_color = c
	line.set_corner_radius_all(radius)
	line.anti_aliasing_size = 1.0
	return line


func _layered(layers: Array[StyleBox], margins: Vector4) -> LayeredStyleBox:
	var box := LayeredStyleBox.new()
	box.layers = layers
	box.content_margin_left = margins.x
	box.content_margin_top = margins.y
	box.content_margin_right = margins.z
	box.content_margin_bottom = margins.w
	return box


func _flat(fill: Color, radius: int, margins := Vector4(-1, -1, -1, -1)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.anti_aliasing_size = 1.0
	s.content_margin_left = margins.x
	s.content_margin_top = margins.y
	s.content_margin_right = margins.z
	s.content_margin_bottom = margins.w
	return s


func _focus_ring(radius: int, grow: float) -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = TEAL_LIGHT
	focus.set_corner_radius_all(radius)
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
	# Panel headings that sit on a darker strip (shop sections, gear check).
	_label(t, "SectionLabel", caption_font, SIZE.caption, Color(CREAM, 0.8))


func _set_button(t: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox,
		disabled: StyleBox, font_color: Color, radius := 10) -> void:
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, disabled)
	t.set_stylebox(&"focus", type, _focus_ring(radius + 2, 3.0))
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
	t.set_color(&"icon_normal_color", type, font_color)
	t.set_color(&"icon_hover_color", type, Color.WHITE)
	t.set_color(&"icon_focus_color", type, font_color)
	t.set_color(&"icon_pressed_color", type, Color.WHITE)
	t.set_color(&"icon_hover_pressed_color", type, Color.WHITE)
	t.set_color(&"icon_disabled_color", type, Color(CREAM, 0.3))
	t.set_constant(&"h_separation", type, 14)
	t.set_constant(&"icon_max_width", type, 26)


func _buttons(t: Theme) -> void:
	var m := Vector4(24, 12, 24, 12)
	var no_shadow := Color(0, 0, 0, 0)
	var drop := Color(SHADOW, 0.4)
	# Default button: a slate face with a dark lip and a faint accent edge; on hover it lifts
	# into an orange glow.
	_set_button(t, "Button",
		_face(Color(SLATE_LIGHT, 0.95), SLATE_DARK, 4, 0.10, Color(ACCENT, 0.4), 1, 10, drop, 8, 4, m),
		_face(SLATE_HOVER, SLATE_DARK, 4, 0.14, ACCENT, 2, 10, Color(ACCENT, 0.42), 14, 1, m),
		_face(SLATE_DARK, SLATE_DARK, 4, 0.04, ACCENT, 2, 10, Color(SHADOW, 0.3), 3, 1, m, 3),
		_face(Color(SLATE, 0.6), Color(SLATE_DARK, 0.6), 4, 0.0, Color(CREAM, 0.1), 1, 10, no_shadow, 0, 0, m),
		CREAM)
	# Primary: the one main action on a screen (Start Game, Use, Play Again, Resume, Start).
	t.set_type_variation(&"PrimaryButton", &"Button")
	_set_button(t, "PrimaryButton",
		_face(ACCENT, ACCENT_LIP, 4, 0.26, ACCENT_EDGE, 1, 10, drop, 10, 4, m),
		_face(ACCENT_HOVER, ACCENT_LIP, 4, 0.32, Color("ffc09f"), 2, 10, Color(ACCENT, 0.55), 18, 1, m),
		_face(ACCENT_PRESSED, ACCENT_LIP, 4, 0.12, ACCENT_EDGE, 1, 10, Color(SHADOW, 0.3), 3, 1, m, 3),
		_face(Color(ACCENT, 0.32), Color(ACCENT_LIP, 0.3), 4, 0.0, Color(CREAM, 0.12), 1, 10, no_shadow, 0, 0, m),
		Color.WHITE)
	# Teal: confirming a finished checklist (gear check), "in use".
	t.set_type_variation(&"TealButton", &"Button")
	_set_button(t, "TealButton",
		_face(TEAL, Color("1f7f73"), 4, 0.24, TEAL_LIGHT, 1, 10, drop, 10, 4, m),
		_face(TEAL_LIGHT, Color("1f7f73"), 4, 0.3, Color("b8f2ea"), 2, 10, Color(TEAL, 0.55), 18, 1, m),
		_face(Color("2a9c8e"), Color("1f7f73"), 4, 0.1, TEAL_LIGHT, 1, 10, Color(SHADOW, 0.3), 3, 1, m, 3),
		_face(Color(TEAL, 0.25), Color("1f7f73", 0.3), 4, 0.0, Color(CREAM, 0.12), 1, 10, no_shadow, 0, 0, m),
		SLATE_DARK)
	t.set_color(&"font_hover_color", &"TealButton", SLATE_DARK)
	t.set_color(&"font_pressed_color", &"TealButton", SLATE_DARK)
	t.set_color(&"font_hover_pressed_color", &"TealButton", SLATE_DARK)
	t.set_color(&"icon_hover_color", &"TealButton", SLATE_DARK)
	t.set_color(&"icon_pressed_color", &"TealButton", SLATE_DARK)
	# Card buttons: a whole card is the button (location, kite, mode and gear cards). The card
	# content sits on top with mouse input passed through.
	var cm := Vector4(0, 0, 0, 0)
	var card := _box(Color(SLATE_LIGHT, 0.92), 14, Color(CREAM, 0.14), 1, 0.3, 8, 0.3, 10, cm, 0.07)
	var card_hover := _box(Color(SLATE_HOVER, 0.95), 14, ACCENT, 2, 0.25, 8, 0.0, 0, cm, 0.1)
	var hover_glow := card_hover.layers[0] as StyleBoxFlat
	hover_glow.shadow_color = Color(ACCENT, 0.38)
	hover_glow.shadow_size = 16
	hover_glow.shadow_offset = Vector2(0, 2)
	var card_pressed := _box(Color(SLATE_DARK, 0.95), 14, ACCENT, 2, 0.45, 10, 0.15, 4, cm)
	var card_locked := _box(Color(SLATE, 0.82), 14, Color(CREAM, 0.08), 1, 0.4, 10, 0.2, 6, cm)
	var selected := _box(Color(SLATE_HOVER, 0.97), 14, TEAL, 3, 0.25, 8, 0.0, 0, cm, 0.1)
	var sel_glow := selected.layers[0] as StyleBoxFlat
	sel_glow.shadow_color = Color(TEAL, 0.45)
	sel_glow.shadow_size = 16
	sel_glow.shadow_offset = Vector2.ZERO
	for type in ["CardButton", "CardButtonSelected", "CardButtonLocked"]:
		t.set_type_variation(type, &"Button")
		t.set_stylebox(&"focus", type, _focus_ring(16, 4.0))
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
	var locked_hover := _box(Color(SLATE, 0.88), 14, Color(ACCENT, 0.6), 1, 0.4, 10, 0.2, 6, cm)
	for st in [&"hover", &"pressed", &"hover_pressed"]:
		t.set_stylebox(st, &"CardButtonLocked", locked_hover)
	# Quiet: small secondary actions (Back, Change kite).
	t.set_type_variation(&"QuietButton", &"Button")
	var q := Vector4(14, 8, 14, 8)
	var clear := _box(Color(SLATE, 0.0), 10, Color(CREAM, 0.0), 1, 0.0, 1, 0.0, 0, q)
	_set_button(t, "QuietButton", clear,
		_box(Color(SLATE_HOVER, 0.75), 10, Color(ACCENT, 0.7), 1, 0.0, 1, 0.0, 0, q, 0.08),
		_box(Color(SLATE_DARK, 0.85), 10, ACCENT, 1, 0.3, 6, 0.0, 0, q),
		clear, Color(CREAM, 0.85))
	t.set_font_size(&"font_size", &"QuietButton", SIZE.small)


func _panels(t: Theme) -> void:
	var panel := _box(Color(SLATE, PANEL_ALPHA), 14, Color(ACCENT, 0.55), 1, 0.35, 10, 0.35, 14,
		Vector4(26, 22, 26, 22), 0.04)
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	t.set_stylebox(&"panel", &"Panel", panel)
	# Kite cards and tiles.
	var cm := Vector4(14, 12, 14, 14)
	t.set_type_variation(&"CardPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"CardPanel", _box(Color(SLATE_LIGHT, 0.9), 14, Color(CREAM, 0.12), 1, 0.3, 8, 0.25, 8, cm, 0.06))
	t.set_type_variation(&"CardPanelSelected", &"PanelContainer")
	var sel := _box(Color(SLATE_HOVER, 0.95), 14, TEAL, 3, 0.25, 8, 0.0, 0, cm, 0.08)
	var glow := (sel.layers[0] as StyleBoxFlat)
	glow.shadow_color = Color(TEAL, 0.35)
	glow.shadow_size = 12
	glow.shadow_offset = Vector2.ZERO
	t.set_stylebox(&"panel", &"CardPanelSelected", sel)
	# A player's own panel in two-player setup: the team colour along the edge.
	for pair in [["PlayerOnePanel", PLAYER], ["PlayerTwoPanel", RIVAL]]:
		t.set_type_variation(pair[0], &"PanelContainer")
		var pp := _box(Color(SLATE, PANEL_ALPHA), 14, Color(pair[1], 0.9), 2, 0.35, 10, 0.35, 14,
			Vector4(24, 20, 24, 20), 0.04)
		var top := _line(pair[1], 0, 14)
		top.border_width_top = 6
		pp.layers.append(top)
		t.set_stylebox(&"panel", pair[0], pp)
	# Inset well: a darker area inside a panel (previews, stat blocks).
	t.set_type_variation(&"InsetPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"InsetPanel", _box(Color(SLATE_DARK, 0.62), 12, Color(CREAM, 0.07), 1, 0.45, 10, 0.0, 0,
		Vector4(14, 12, 14, 12)))
	# Stat tile: an inset with an icon, a value and a caption.
	t.set_type_variation(&"TilePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"TilePanel", _box(Color(SLATE_LIGHT, 0.75), 12, Color(CREAM, 0.1), 1, 0.25, 8, 0.2, 6,
		Vector4(14, 12, 16, 12), 0.06))
	# Small rounded badges (lock, "in use", tier).
	t.set_type_variation(&"BadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"BadgePanel", _box(Color(SLATE_DARK, 0.94), 10, Color(ACCENT, 0.8), 1, 0.0, 1, 0.4, 6,
		Vector4(9, 4, 11, 4), 0.1))
	t.set_type_variation(&"TealBadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"TealBadgePanel", _box(Color(TEAL, 0.95), 10, TEAL_LIGHT, 1, 0.0, 1, 0.3, 4,
		Vector4(9, 4, 11, 4), 0.25))
	t.set_type_variation(&"GoldBadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"GoldBadgePanel", _box(Color(SUN_GOLD, 0.95), 10, GOLD_LIGHT, 1, 0.0, 1, 0.3, 4,
		Vector4(9, 4, 11, 4), 0.3))
	# Round level badge (kept for small places; the menus use LevelRing).
	t.set_type_variation(&"LevelCircle", &"PanelContainer")
	t.set_stylebox(&"panel", &"LevelCircle", _box(TEAL, 32, TEAL_LIGHT, 2, 0.3, 7, 0.3, 6, Vector4(0, 0, 0, 0)))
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


func _bar(t: Theme, type: String, fill: Color, radius := 5) -> void:
	t.set_type_variation(type, &"ProgressBar")
	t.set_stylebox(&"background", type, _flat(Color(CREAM, 0.13), radius))
	var f := _flat(fill, radius)
	t.set_stylebox(&"fill", type, f)


func _bars(t: Theme) -> void:
	t.set_stylebox(&"background", &"ProgressBar", _flat(Color(CREAM, 0.13), 5))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(ACCENT, 5))
	t.set_font(&"font", &"ProgressBar", roboto_medium)
	t.set_font_size(&"font_size", &"ProgressBar", SIZE.caption)
	t.set_color(&"font_color", &"ProgressBar", CREAM)
	_bar(t, "XpBar", TEAL, 6)
	_bar(t, "StatBar", ACCENT, 4)
	_bar(t, "TensionBar", ACCENT)
	_bar(t, "PlayerHealthBar", PLAYER)
	_bar(t, "RivalHealthBar", RIVAL)


func _controls(t: Theme) -> void:
	# Slider (volume).
	var track := _flat(Color(CREAM, 0.15), 4, Vector4(0, 3, 0, 3))
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", _flat(TEAL, 4, Vector4(0, 3, 0, 3)))
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", _flat(TEAL_LIGHT, 4, Vector4(0, 3, 0, 3)))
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
	t.set_stylebox(&"focus", &"CheckButton", _focus_ring(8, 2.0))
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


func _hud(t: Theme) -> void:
	var hm := Vector4(16, 12, 16, 12)
	t.set_type_variation(&"HudPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"HudPanel", _box(Color(SLATE, PANEL_ALPHA), 14, Color(ACCENT, 0.5), 1, 0.35, 9, 0.25, 8, hm, 0.04))
	# A line card in a team colour: a coloured strip down the left edge.
	for pair in [["PlayerCard", PLAYER], ["RivalCard", RIVAL]]:
		t.set_type_variation(pair[0], &"PanelContainer")
		var card := _box(Color(SLATE, PANEL_ALPHA), 14, Color(pair[1], 0.55), 1, 0.35, 9, 0.25, 8,
			Vector4(20, 12, 16, 12), 0.04)
		var strip := _line(pair[1], 0, 14)
		strip.border_width_left = 5
		card.layers.append(strip)
		t.set_stylebox(&"panel", pair[0], card)
	# The scoreboard pill: player red curls round the left end, rival violet the right.
	t.set_type_variation(&"HudPill", &"PanelContainer")
	var pill := _box(Color(SLATE, 0.9), 30, Color(CREAM, 0.16), 1, 0.35, 9, 0.35, 10,
		Vector4(30, 2, 30, 2), 0.06)
	var left := _line(PLAYER, 0, 30)
	left.border_width_left = 6
	var right := _line(RIVAL, 0, 30)
	right.border_width_right = 6
	pill.layers.append(left)
	pill.layers.append(right)
	t.set_stylebox(&"panel", &"HudPill", pill)
	t.set_type_variation(&"ToastPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"ToastPanel", _box(Color(SLATE, PANEL_ALPHA), 20, Color(TEAL, 0.7), 1, 0.3, 8, 0.25, 8,
		Vector4(16, 8, 20, 8), 0.05))
	# Small team-colour dot used on the scoreboard.
	t.set_type_variation(&"PlayerChip", &"Panel")
	t.set_stylebox(&"panel", &"PlayerChip", _flat(PLAYER, 6))
	t.set_type_variation(&"RivalChip", &"Panel")
	t.set_stylebox(&"panel", &"RivalChip", _flat(RIVAL, 6))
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


## Colours for the widgets drawn in code. Each reads its own type here.
func _widgets(t: Theme) -> void:
	# LevelRing: XP progress round a level number.
	t.set_color(&"track_color", &"LevelRing", Color(CREAM, 0.12))
	t.set_color(&"ring_color", &"LevelRing", TEAL)
	t.set_color(&"ring_end_color", &"LevelRing", TEAL_LIGHT)
	t.set_color(&"disc_color", &"LevelRing", Color(SLATE_DARK, 0.92))
	t.set_color(&"number_color", &"LevelRing", CREAM)
	t.set_font(&"font", &"LevelRing", bebas)
	t.set_font(&"caption_font", &"LevelRing", caption_font)
	# SegmentBar: tension and reel speed in blocks.
	t.set_color(&"empty_color", &"SegmentBar", Color(CREAM, 0.12))
	t.set_color(&"low_color", &"SegmentBar", TEAL)
	t.set_color(&"mid_color", &"SegmentBar", ACCENT)
	t.set_color(&"high_color", &"SegmentBar", PLAYER)
	t.set_color(&"glow_color", &"SegmentBar", Color(PLAYER, 0.55))
	# TierFrame: the kite shop's rarity frames.
	t.set_color(&"common", &"TierFrame", Color("d9cbb2"))
	t.set_color(&"rare", &"TierFrame", TEAL_LIGHT)
	t.set_color(&"epic", &"TierFrame", ACCENT_HOVER)
	t.set_color(&"legendary", &"TierFrame", SUN_GOLD)
	t.set_color(&"plate_color", &"TierFrame", Color(SLATE_DARK, 0.9))
	t.set_font(&"font", &"TierFrame", caption_font)
	t.set_font_size(&"font_size", &"TierFrame", SIZE.caption)
	# StatusChip: HUD status pills.
	t.set_color(&"fill", &"StatusChip", Color(SLATE_DARK, 0.88))
	t.set_color(&"info", &"StatusChip", TEAL)
	t.set_color(&"warn", &"StatusChip", ACCENT)
	t.set_color(&"danger", &"StatusChip", PLAYER)
	t.set_color(&"rival", &"StatusChip", RIVAL)
	t.set_font(&"font", &"StatusChip", caption_font)
	t.set_font_size(&"font_size", &"StatusChip", SIZE.caption)
	# ButtonFx: the hover sheen on every button.
	t.set_color(&"sheen_color", &"ButtonFx", Color(1, 1, 1, 0.3))
	t.set_color(&"card_sheen_color", &"ButtonFx", Color(1, 0.96, 0.88, 0.2))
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
	# Team colours, for code that needs them (HUD, two-player panels).
	t.set_color(&"player_one", &"Team", PLAYER)
	t.set_color(&"player_two", &"Team", RIVAL)
	t.set_color(&"player_one_text", &"Team", Color("e15c6d"))
	t.set_color(&"player_two_text", &"Team", Color("a283db"))
