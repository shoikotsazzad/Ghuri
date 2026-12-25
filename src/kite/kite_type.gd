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
## Flight physics: the kite's own handling file. The Classic Fighter uses tuning/kite.tres (the
## reference), every other kite tuning/kite_<id>.tres (docs/handling-table.md; the festival
## kites' files hold the provisional values).
@export var kite_settings: KiteSettings
## Total XP needed to unlock it. 0 = unlocked from the start.
@export_range(0, 100000, 10) var xp_required := 0
## Rarity frame on its shop card (looks only).
@export_enum("Common", "Rare", "Epic", "Legendary") var tier := 0

## A festival's kite: the festival's id (tuning/festivals.tres). It is unlocked for everyone
## while that festival is on, needs no XP, and is locked for the rest of the year.
@export var festival := ""

@export_group("Assembly")
## How it's put together, for the gear check ("spine and bow tied in, paper tight").
@export var assembly := "spine and bow tied in, paper tight"
## Its own tail, for the gear check. Empty: the tail is matched to the wind.
@export var tail_note := ""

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


## The festival going on now ("": none). Set by the Festivals autoload.
static var open_festival := ""

# Set by the kite workshop on the copy it makes (WorkshopCatalog.apply); a shop kite keeps
# these defaults.
## The workshop build on this kite ({} on a shop kite).
var built := {}
## Multiplies the line's manja sharpness (the build's cut strength).
var cut_scale := 1.0
## The tail drawn (WorkshopPart.Tail: flap, ribbons, bow chain).
var tail_style := 0
## Spine and bow colour, and thickness as a multiple of the Classic's.
var stick_color := Color(0.33, 0.22, 0.12)
var stick_width := 1.0


func is_unlocked(total_xp: int) -> bool:
	if festival != "":
		return festival == open_festival
	return total_xp >= xp_required


## Paper colours [body, top, tail]: the usual ones, or the second colourway.
func colours(second := false) -> Array[Color]:
	if second:
		return [second_body_color, second_top_color, second_tail_color]
	return [body_color, top_color, tail_color]
