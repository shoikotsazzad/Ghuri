class_name KiteCard
extends Button
## One kite in the kite shop grid: a picture, the name, three stat bars, and a lock badge
## with the XP it needs (or an "In use" badge). The whole card is the button.

## Emitted when the card is clicked (locked cards too: the shop shows what they need).
signal picked(card: KiteCard)

var kite: KiteType
var unlocked := true

@onready var _preview: KitePreview = %Preview
@onready var _name: Label = %Name
@onready var _lock_badge: Control = %LockBadge
@onready var _lock_text: Label = %LockText
@onready var _in_use: Control = %InUse
@onready var _bars: Array[ProgressBar] = [%Weight, %Wind, %Cut]
@onready var _stats: Control = %Stats


func _ready() -> void:
	pressed.connect(func() -> void: picked.emit(self))


func setup(k: KiteType, is_unlocked: bool, in_use: bool) -> void:
	kite = k
	unlocked = is_unlocked
	_preview.silhouette = not unlocked
	_preview.kite = k
	_name.text = k.display_name
	_bars[0].value = k.weight
	_bars[1].value = k.wind_response
	_bars[2].value = k.cut_strength
	_lock_badge.visible = not unlocked
	_lock_text.text = "%s XP" % _thousands(k.xp_required)
	_in_use.visible = in_use and unlocked
	_name.modulate.a = 1.0 if unlocked else 0.55
	_stats.modulate.a = 1.0 if unlocked else 0.4
	set_selected(false)


func set_selected(on: bool) -> void:
	if not unlocked:
		theme_type_variation = &"CardButtonLocked"
	else:
		theme_type_variation = &"CardButtonSelected" if on else &"CardButton"


func set_in_use(on: bool) -> void:
	_in_use.visible = on and unlocked


## A short shake: this kite is still locked.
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
