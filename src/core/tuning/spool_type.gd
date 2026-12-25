@tool
class_name SpoolType
extends Resource
## A spool (latai) and the manja wound on it. Chosen in the kite shop, checked in the gear
## check, and carried into the match: it can make the line sharper, add a risk rule, or a
## ratchet that locks the drum. Spools with an XP price only unlock a different way to play,
## never a stronger line than the free ones.

## Saved in the profile. Keep it stable once released.
@export var id := "plain"
@export var display_name := "Plain Cotton"
## Shop text: what it does, in plain words.
@export_multiline var description := ""
## Total XP needed to unlock it. 0 = from the start.
@export_range(0, 100000, 10) var xp_required := 0
## Rarity frame on its shop card (looks only).
@export_enum("Common", "Rare", "Epic", "Legendary") var tier := 0

@export_group("Manja")
## Multiplies the line's manja sharpness: how fast it wears the other line down.
@export_range(0.5, 2.0, 0.01) var sharpness_scale := 1.0
## Glass-coated risk rule: if your line is cut within this many seconds of your kite going
## up, you lose `early_snap_xp` XP at the end of the match (per early cut). 0 = no rule.
@export_range(0.0, 120.0, 1.0) var early_snap_seconds := 0.0
@export_range(0, 200, 1) var early_snap_xp := 0
## Thread colour on the drum before the team colour is wound over it (looks only).
@export var core_color := Color("efe2c4")
## Glints on the wound thread (glass powder).
@export var glitter := false

@export_group("Look")
## The drum, discs and handle (the handle's tips stay red).
@export var wood_color := Color("8a5a3c")
## Two brass bands, one round the rim of each disc (the glass-coated spool).
@export var brass_bands := false

@export_group("Ratchet")
## A brass ratchet on the drum. Toggle it with the `ratchet` action: while it is engaged the
## line can't slip or be let out; reeling in still works.
@export var ratchet := false


func is_unlocked(total_xp: int) -> bool:
	return total_xp >= xp_required
