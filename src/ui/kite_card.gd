class_name KiteCard
extends Button
## One item in the kite shop grid, a kite or a spool: its picture in a rarity frame (a glow in
## its own colour behind it), the name, three stat bars, and a badge: the XP a locked one
## needs (a festival kite: the date it returns), "IN USE", or "NEW" for a fresh unlock. Unlocked cards shine now and then. The whole
## card is the button.

## Emitted when the card is clicked (locked cards too: the shop shows what they need).
signal picked(card: KiteCard)

## The kite on this card (null for a spool card).
var kite: KiteType
## The spool on this card (null for a kite card).
var spool: SpoolType
var unlocked := true

@onready var _preview: KitePreview = %Preview
@onready var _spool_preview: SpoolPreview = %SpoolPreview
@onready var _glow: TierFrame = %Glow
@onready var _frame: TierFrame = %Frame
@onready var _name: Label = %Name
@onready var _lock_badge: Control = %LockBadge
@onready var _lock_text: Label = %LockText
@onready var _in_use: Control = %InUse
@onready var _new_tag: Control = %NewTag
@onready var _bars: Array[ProgressBar] = [%Bar0, %Bar1, %Bar2]
@onready var _labels: Array[Label] = [%Stat0, %Stat1, %Stat2]
@onready var _stats: Control = %Stats


func _ready() -> void:
	pressed.connect(func() -> void: picked.emit(self))


## The item's id, display name and XP price (kite or spool).
func item() -> Resource:
	return kite if kite else spool


func setup(k: KiteType, is_unlocked: bool, in_use: bool, is_new := false) -> void:
	kite = k
	spool = null
	_preview.visible = true
	_spool_preview.visible = false
	_preview.silhouette = not is_unlocked
	_preview.kite = k
	_set_stats(["WEIGHT", "WIND", "CUT"], [k.weight, k.wind_response, k.cut_strength])
	_finish(k.display_name, k.xp_required, k.tier, k.body_color, is_unlocked, in_use, is_new)
	if k.festival != "":
		_lock_text.text = "RETURNS %s" % Festivals.return_date(k.festival).to_upper()


func setup_spool(s: SpoolType, is_unlocked: bool, in_use: bool, is_new := false) -> void:
	spool = s
	kite = null
	_preview.visible = false
	_spool_preview.visible = true
	_spool_preview.silhouette = not is_unlocked
	_spool_preview.spool = s
	var risk := clampf(s.early_snap_xp / 20.0, 0.0, 1.0)
	_set_stats(["SHARPNESS", "RISK", "CONTROL"], [clampf((s.sharpness_scale - 0.75) / 0.75, 0.0, 1.0), risk,
		0.9 if s.ratchet else 0.5])
	_finish(s.display_name, s.xp_required, s.tier, s.core_color, is_unlocked, in_use, is_new)


func _set_stats(names: Array, values: Array) -> void:
	for i in 3:
		_labels[i].text = names[i]
		_bars[i].value = values[i]


func _finish(title: String, xp_required: int, tier: int, glow: Color, is_unlocked: bool, in_use: bool,
		is_new: bool) -> void:
	unlocked = is_unlocked
	_name.text = title
	_glow.tier = tier
	_frame.tier = tier
	_glow.glow_color = glow
	_glow.locked = not unlocked
	_frame.locked = not unlocked
	_lock_badge.visible = not unlocked
	_lock_text.text = "%s XP" % _thousands(xp_required)
	_in_use.visible = in_use and unlocked
	_new_tag.visible = is_new and unlocked and not in_use
	_name.modulate.a = 1.0 if unlocked else 0.55
	_stats.modulate.a = 1.0 if unlocked else 0.4
	# Unlocked cards shine now and then (ButtonFx reads this).
	set_meta("shine_every", 5.0 if unlocked else 0.0)
	var fx := UiFx.fx_of(self)
	if fx:
		fx.set_shine_every(5.0 if unlocked else 0.0)
	set_selected(false)


func set_selected(on: bool) -> void:
	if not unlocked:
		theme_type_variation = &"CardButtonLocked"
	else:
		theme_type_variation = &"CardButtonSelected" if on else &"CardButton"


func set_in_use(on: bool) -> void:
	_in_use.visible = on and unlocked
	if on:
		_new_tag.visible = false


func clear_new() -> void:
	_new_tag.visible = false


## A short shake: this item is still locked.
func shake() -> void:
	var tw := create_tween()
	var x := position.x
	for d in [8.0, -7.0, 5.0, -3.0, 0.0]:
		tw.tween_property(self, "position:x", x + d, 0.05)


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
