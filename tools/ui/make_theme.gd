extends SceneTree
## Builds src/ui/theme.tres: the one theme every menu and the HUD share.
##
## Palette: warm orange-red accent, cream text, deep slate-blue panels at about 85%, one teal
## highlight. Panels have 14 px corners and buttons 10 px, each with a soft inner shadow and a
## thin accent border (LayeredStyleBox). Bebas Neue for titles, Roboto for everything else.
##
## Run:  Godot --headless --path . --script tools/ui/make_theme.gd
## The saved theme.tres is what the game loads. Tweak it in the Inspector, or change this
## script and run it again (that overwrites theme.tres).

const OUT := "res://src/ui/theme.tres"

const ACCENT := Color("ef6a3a")
const ACCENT_HOVER := Color("ff7f4f")
const ACCENT_PRESSED := Color("c8512b")
const ACCENT_EDGE := Color("ffa173")
const CREAM := Color("f7ecd8")
const SLATE := Color("1b2638")
const SLATE_LIGHT := Color("26344b")
const SLATE_HOVER := Color("30425f")
const SLATE_DARK := Color("111a28")
const TEAL := Color("36c2b0")
const TEAL_LIGHT := Color("5fd8c8")
const SHADOW := Color("060a12")
## Team colours (kites, score, health): player red, rival violet (docs/art-direction.md).
const PLAYER := Color("d7263d")
const RIVAL := Color("9063ce")

const PANEL_ALPHA := 0.85

var bebas: FontFile
var roboto: FontFile
var roboto_medium: FontVariation
var roboto_bold: FontVariation


func _initialize() -> void:
	bebas = load("res://assets/fonts/BebasNeue-Regular.ttf")
	roboto = load("res://assets/fonts/Roboto-Variable.ttf")
	roboto_medium = _weight(500)
	roboto_bold = _weight(700)
	var t := Theme.new()
	t.default_font = roboto
	t.default_font_size = 20
	_labels(t)
	_buttons(t)
	_panels(t)
	_bars(t)
	_controls(t)
	_hud(t)
	var err := ResourceSaver.save(t, OUT)
	print("[make_theme] saved ", OUT, " -> ", error_string(err))
	quit()


func _weight(w: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = roboto
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return v


## A rounded box: fill with an outer shadow, a soft inner shadow and a thin border on top.
func _box(fill: Color, radius: int, border: Color, border_width := 1, inner_alpha := 0.3,
		inner_width := 8, shadow_alpha := 0.28, shadow_size := 10,
		margins := Vector4(16, 12, 16, 12)) -> LayeredStyleBox:
	var base := StyleBoxFlat.new()
	base.bg_color = fill
	base.set_corner_radius_all(radius)
	base.anti_aliasing_size = 1.0
	if shadow_alpha > 0.0:
		base.shadow_color = Color(SHADOW, shadow_alpha)
		base.shadow_size = shadow_size
		base.shadow_offset = Vector2(0, roundf(shadow_size * 0.35))
	var inner := StyleBoxFlat.new()
	inner.draw_center = false
	inner.set_border_width_all(inner_width)
	inner.border_color = Color(SHADOW, inner_alpha)
	inner.border_blend = true
	inner.set_corner_radius_all(radius)
	inner.anti_aliasing_size = 1.0
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_border_width_all(border_width)
	line.border_color = border
	line.set_corner_radius_all(radius)
	line.anti_aliasing_size = 1.0
	var box := LayeredStyleBox.new()
	var layers: Array[StyleBox] = [base, inner, line]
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
	# Bebas Neue: titles only.
	_label(t, "TitleLabel", bebas, 72, CREAM, Color(SHADOW, 0.5), 4, 2)
	_label(t, "HeadingLabel", bebas, 44, CREAM, drop, 2)
	_label(t, "CardTitleLabel", bebas, 30, CREAM)
	_label(t, "BannerLabel", bebas, 120, CREAM, Color(SHADOW, 0.55), 6, 14)
	_label(t, "CalloutLabel", bebas, 44, ACCENT, Color(SHADOW, 0.7), 3, 8)
	# Roboto: everything else.
	_label(t, "BodyLabel", roboto, 19, CREAM)
	_label(t, "DimLabel", roboto, 16, Color(CREAM, 0.72))
	_label(t, "CaptionLabel", roboto_medium, 13, Color(CREAM, 0.62))
	_label(t, "ValueLabel", roboto_bold, 24, CREAM)
	_label(t, "AccentLabel", roboto_bold, 18, ACCENT)
	_label(t, "TealLabel", roboto_bold, 18, TEAL)


func _button_states(t: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox,
		disabled: StyleBox, font_color: Color) -> void:
	t.set_stylebox(&"normal", type, normal)
	t.set_stylebox(&"hover", type, hover)
	t.set_stylebox(&"pressed", type, pressed)
	t.set_stylebox(&"hover_pressed", type, pressed)
	t.set_stylebox(&"disabled", type, disabled)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = TEAL
	focus.set_corner_radius_all(12)
	focus.set_expand_margin_all(3.0)
	focus.anti_aliasing_size = 1.0
	t.set_stylebox(&"focus", type, focus)
	t.set_font(&"font", type, roboto_medium)
	t.set_font_size(&"font_size", type, 22)
	t.set_color(&"font_color", type, font_color)
	t.set_color(&"font_hover_color", type, Color.WHITE)
	t.set_color(&"font_focus_color", type, font_color)
	t.set_color(&"font_pressed_color", type, Color.WHITE)
	t.set_color(&"font_hover_pressed_color", type, Color.WHITE)
	t.set_color(&"font_disabled_color", type, Color(CREAM, 0.38))
	t.set_color(&"icon_normal_color", type, font_color)
	t.set_color(&"icon_hover_color", type, Color.WHITE)
	t.set_color(&"icon_focus_color", type, font_color)
	t.set_color(&"icon_pressed_color", type, Color.WHITE)
	t.set_color(&"icon_hover_pressed_color", type, Color.WHITE)
	t.set_color(&"icon_disabled_color", type, Color(CREAM, 0.3))
	t.set_constant(&"h_separation", type, 14)
	t.set_constant(&"icon_max_width", type, 26)


func _buttons(t: Theme) -> void:
	var m := Vector4(22, 12, 22, 12)
	# Default button: slate, thin accent edge; lights up orange-red on hover.
	_button_states(t, "Button",
		_box(Color(SLATE_LIGHT, 0.92), 10, Color(ACCENT, 0.45), 1, 0.25, 6, 0.25, 6, m),
		_box(SLATE_HOVER, 10, ACCENT, 2, 0.2, 6, 0.3, 8, m),
		_box(SLATE_DARK, 10, ACCENT, 2, 0.5, 9, 0.15, 3, m),
		_box(Color(SLATE, 0.6), 10, Color(CREAM, 0.1), 1, 0.2, 6, 0.0, 0, m),
		CREAM)
	# Primary: the one main action on a screen (Start Game, Use, Play Again, Resume).
	t.set_type_variation(&"PrimaryButton", &"Button")
	_button_states(t, "PrimaryButton",
		_box(ACCENT, 10, ACCENT_EDGE, 1, 0.28, 7, 0.3, 8, m),
		_box(ACCENT_HOVER, 10, Color("ffc09f"), 2, 0.2, 6, 0.35, 10, m),
		_box(ACCENT_PRESSED, 10, ACCENT_EDGE, 1, 0.45, 9, 0.15, 3, m),
		_box(Color(ACCENT, 0.35), 10, Color(CREAM, 0.12), 1, 0.2, 6, 0.0, 0, m),
		Color.WHITE)
	# Card buttons: a whole card is the button (location and kite cards). The card content
	# sits on top with mouse input passed through.
	var cm := Vector4(0, 0, 0, 0)
	var card_focus := StyleBoxFlat.new()
	card_focus.draw_center = false
	card_focus.set_border_width_all(2)
	card_focus.border_color = TEAL
	card_focus.set_corner_radius_all(16)
	card_focus.set_expand_margin_all(4.0)
	card_focus.anti_aliasing_size = 1.0
	for type in ["CardButton", "CardButtonSelected"]:
		t.set_type_variation(type, &"Button")
		t.set_stylebox(&"focus", type, card_focus)
	var card := _box(Color(SLATE_LIGHT, 0.9), 14, Color(CREAM, 0.12), 1, 0.3, 8, 0.25, 8, cm)
	var card_hover := _box(Color(SLATE_HOVER, 0.94), 14, ACCENT, 2, 0.25, 8, 0.32, 10, cm)
	var card_pressed := _box(Color(SLATE_DARK, 0.94), 14, ACCENT, 2, 0.45, 10, 0.15, 4, cm)
	var card_locked := _box(Color(SLATE, 0.78), 14, Color(CREAM, 0.08), 1, 0.4, 10, 0.18, 6, cm)
	var selected := _box(Color(SLATE_HOVER, 0.96), 14, TEAL, 3, 0.25, 8, 0.0, 0, cm)
	var sel_glow := selected.layers[0] as StyleBoxFlat
	sel_glow.shadow_color = Color(TEAL, 0.4)
	sel_glow.shadow_size = 14
	sel_glow.shadow_offset = Vector2.ZERO
	for st in [&"normal", &"disabled"]:
		t.set_stylebox(st, &"CardButton", card if st == &"normal" else card_locked)
	t.set_stylebox(&"hover", &"CardButton", card_hover)
	t.set_stylebox(&"pressed", &"CardButton", card_pressed)
	t.set_stylebox(&"hover_pressed", &"CardButton", card_pressed)
	for st in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		t.set_stylebox(st, &"CardButtonSelected", selected)
	t.set_type_variation(&"CardButtonLocked", &"Button")
	t.set_stylebox(&"focus", &"CardButtonLocked", card_focus)
	for st in [&"normal", &"disabled"]:
		t.set_stylebox(st, &"CardButtonLocked", card_locked)
	var locked_hover := _box(Color(SLATE, 0.85), 14, Color(ACCENT, 0.6), 1, 0.4, 10, 0.2, 6, cm)
	for st in [&"hover", &"pressed", &"hover_pressed"]:
		t.set_stylebox(st, &"CardButtonLocked", locked_hover)
	# Quiet: small secondary actions (Back, Change).
	t.set_type_variation(&"QuietButton", &"Button")
	var q := Vector4(14, 8, 14, 8)
	var clear := _box(Color(SLATE, 0.0), 10, Color(CREAM, 0.0), 1, 0.0, 1, 0.0, 0, q)
	_button_states(t, "QuietButton", clear,
		_box(Color(SLATE_HOVER, 0.7), 10, Color(ACCENT, 0.7), 1, 0.15, 5, 0.0, 0, q),
		_box(Color(SLATE_DARK, 0.8), 10, ACCENT, 1, 0.3, 6, 0.0, 0, q),
		clear, Color(CREAM, 0.85))
	t.set_font_size(&"font_size", &"QuietButton", 18)


func _panels(t: Theme) -> void:
	var panel := _box(Color(SLATE, PANEL_ALPHA), 14, Color(ACCENT, 0.55), 1, 0.35, 10, 0.3, 12,
		Vector4(24, 20, 24, 20))
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	t.set_stylebox(&"panel", &"Panel", panel)
	# Kite cards.
	var cm := Vector4(14, 12, 14, 14)
	t.set_type_variation(&"CardPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"CardPanel", _box(Color(SLATE_LIGHT, 0.9), 14, Color(CREAM, 0.12), 1, 0.3, 8, 0.25, 8, cm))
	t.set_type_variation(&"CardPanelHover", &"PanelContainer")
	t.set_stylebox(&"panel", &"CardPanelHover", _box(Color(SLATE_HOVER, 0.92), 14, ACCENT, 2, 0.25, 8, 0.3, 10, cm))
	t.set_type_variation(&"CardPanelSelected", &"PanelContainer")
	var sel := _box(Color(SLATE_HOVER, 0.95), 14, TEAL, 3, 0.25, 8, 0.0, 0, cm)
	var glow := (sel.layers[0] as StyleBoxFlat)
	glow.shadow_color = Color(TEAL, 0.35)
	glow.shadow_size = 12
	glow.shadow_offset = Vector2.ZERO
	t.set_stylebox(&"panel", &"CardPanelSelected", sel)
	t.set_type_variation(&"CardPanelLocked", &"PanelContainer")
	t.set_stylebox(&"panel", &"CardPanelLocked", _box(Color(SLATE, 0.8), 14, Color(CREAM, 0.08), 1, 0.4, 10, 0.2, 6, cm))
	# Inset well: a darker area inside a panel (previews, stat blocks).
	t.set_type_variation(&"InsetPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"InsetPanel", _box(Color(SLATE_DARK, 0.6), 12, Color(CREAM, 0.06), 1, 0.45, 10, 0.0, 0,
		Vector4(14, 12, 14, 12)))
	# Small rounded badge (lock, "in use").
	t.set_type_variation(&"BadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"BadgePanel", _box(Color(SLATE_DARK, 0.92), 10, Color(ACCENT, 0.7), 1, 0.2, 4, 0.3, 4,
		Vector4(9, 4, 10, 4)))
	t.set_type_variation(&"TealBadgePanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"TealBadgePanel", _box(Color(TEAL, 0.9), 10, TEAL_LIGHT, 1, 0.2, 4, 0.3, 4,
		Vector4(9, 4, 10, 4)))
	# Round level badge.
	t.set_type_variation(&"LevelCircle", &"PanelContainer")
	t.set_stylebox(&"panel", &"LevelCircle", _box(TEAL, 32, TEAL_LIGHT, 2, 0.3, 7, 0.3, 6, Vector4(0, 0, 0, 0)))
	_label(t, "LevelNumberLabel", bebas, 36, SLATE_DARK)
	# Full-screen dim behind the pause menu and the result screen.
	t.set_type_variation(&"DimPanel", &"Panel")
	t.set_stylebox(&"panel", &"DimPanel", _flat(Color(SHADOW, 0.55), 0))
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
	t.set_font_size(&"font_size", &"TooltipLabel", 16)


func _bar(t: Theme, type: String, fill: Color, radius := 5) -> void:
	t.set_type_variation(type, &"ProgressBar")
	t.set_stylebox(&"background", type, _flat(Color(CREAM, 0.13), radius))
	t.set_stylebox(&"fill", type, _flat(fill, radius))


func _bars(t: Theme) -> void:
	t.set_stylebox(&"background", &"ProgressBar", _flat(Color(CREAM, 0.13), 5))
	t.set_stylebox(&"fill", &"ProgressBar", _flat(ACCENT, 5))
	t.set_font(&"font", &"ProgressBar", roboto_medium)
	t.set_font_size(&"font_size", &"ProgressBar", 13)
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
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = TEAL
	focus.set_corner_radius_all(8)
	focus.set_expand_margin_all(2.0)
	t.set_stylebox(&"focus", &"CheckButton", focus)
	var on := load("res://assets/ui/toggle_on.png") as Texture2D
	var off := load("res://assets/ui/toggle_off.png") as Texture2D
	t.set_icon(&"checked", &"CheckButton", on)
	t.set_icon(&"unchecked", &"CheckButton", off)
	t.set_icon(&"checked_disabled", &"CheckButton", on)
	t.set_icon(&"unchecked_disabled", &"CheckButton", off)
	# Don't inherit Button's icon width cap, which would shrink the switch.
	t.set_constant(&"icon_max_width", &"CheckButton", 0)
	t.set_font(&"font", &"CheckButton", roboto)
	t.set_font_size(&"font_size", &"CheckButton", 19)
	t.set_color(&"font_color", &"CheckButton", CREAM)
	t.set_color(&"font_hover_color", &"CheckButton", Color.WHITE)
	t.set_color(&"font_pressed_color", &"CheckButton", CREAM)
	t.set_color(&"font_hover_pressed_color", &"CheckButton", Color.WHITE)
	t.set_color(&"font_focus_color", &"CheckButton", CREAM)


func _hud(t: Theme) -> void:
	var hm := Vector4(16, 12, 16, 12)
	t.set_type_variation(&"HudPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"HudPanel", _box(Color(SLATE, PANEL_ALPHA), 14, Color(ACCENT, 0.5), 1, 0.35, 9, 0.25, 8, hm))
	t.set_type_variation(&"HudPill", &"PanelContainer")
	t.set_stylebox(&"panel", &"HudPill", _box(Color(SLATE, PANEL_ALPHA), 30, Color(ACCENT, 0.6), 1, 0.35, 9, 0.25, 8,
		Vector4(26, 2, 26, 2)))
	t.set_type_variation(&"ToastPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"ToastPanel", _box(Color(SLATE, PANEL_ALPHA), 20, Color(TEAL, 0.7), 1, 0.3, 8, 0.25, 8,
		Vector4(16, 8, 20, 8)))
	# Small team-colour dot used on the scoreboard.
	t.set_type_variation(&"PlayerChip", &"Panel")
	t.set_stylebox(&"panel", &"PlayerChip", _flat(PLAYER, 6))
	t.set_type_variation(&"RivalChip", &"Panel")
	t.set_stylebox(&"panel", &"RivalChip", _flat(RIVAL, 6))
	# HUD text.
	_label(t, "HudLabel", roboto, 17, CREAM, Color(SHADOW, 0.6), 1)
	_label(t, "HudSmall", roboto_medium, 12, Color(CREAM, 0.66))
	_label(t, "HudCaption", roboto, 16, Color(CREAM, 0.95), Color(SHADOW, 0.85), 1, 4)
	_label(t, "HudNumber", roboto_bold, 24, CREAM)
	_label(t, "ScoreLabel", bebas, 40, CREAM)
	_label(t, "TimerLabel", bebas, 48, CREAM)
