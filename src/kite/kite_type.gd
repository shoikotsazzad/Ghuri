@tool
class_name KiteType
extends Resource
## One kite the player can choose: its name, paper colours, the XP that unlocks it, the
## physics it flies with and the stats shown on its card in the kite shop.

## Saved in the profile to remember the choice. Keep it stable once released.
@export var id := "classic"
## Name on the card (English).
@export var display_name := "Classic Fighter"
## One or two lines for the large preview.
@export_multiline var description := ""
## Flight physics. Every kite uses tuning/kite.tres until it gets its own in Sprint 3C.
@export var kite_settings: KiteSettings
## Total XP needed to unlock it. 0 = unlocked from the start.
@export_range(0, 100000, 10) var xp_required := 0
## Rarity frame on its shop card (looks only).
@export_enum("Common", "Rare", "Epic", "Legendary") var tier := 0

@export_group("Paper colours")
## Main paper (lower body).
@export var body_color := Color("d7263d")
## Top cap above the bow.
@export var top_color := Color("f6c431")
## Tail flap.
@export var tail_color := Color("f6c431")

@export_group("Second colourway")
## Player 2's colours for this kite in a two-player match, so two kites of the same kind
## never look alike (the Classic Fighter's second colourway is red with a black flap).
@export var second_body_color := Color("d7263d")
@export var second_top_color := Color("d7263d")
@export var second_tail_color := Color("1b1b22")

@export_group("Card stats")
## Shown on the card, 0..1: how heavy it feels. Heavier = steadier, slower to turn.
@export_range(0.0, 1.0, 0.01) var weight := 0.5
## Shown on the card, 0..1: how quickly it answers the wind and your pulls.
@export_range(0.0, 1.0, 0.01) var wind_response := 0.5
## Shown on the card, 0..1: how hard it bites when the lines cross.
@export_range(0.0, 1.0, 0.01) var cut_strength := 0.5


func is_unlocked(total_xp: int) -> bool:
	return total_xp >= xp_required


## Paper colours [body, top, tail]: the usual ones, or the second colourway.
func colours(second := false) -> Array[Color]:
	if second:
		return [second_body_color, second_top_color, second_tail_color]
	return [body_color, top_color, tail_color]
