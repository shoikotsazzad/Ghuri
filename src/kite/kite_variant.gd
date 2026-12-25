@tool
class_name KiteVariant
extends Resource
## One colourway of a kite (tuning/kites.tres). Each regular kite has three, picked in the
## workshop's paper row. Which colours a kite's marks use depends on its model (KiteModel):
## the Twin Eyes' eyes, the Green Corners' corners, the Festival Star's stars, the Night Hawk's
## lines and the Four Colours' quarters. Paper is looks only.

## Its name in the workshop ("Red and yellow").
@export var display_name := ""
## Main paper (below the bow).
@export var body_color := Color("d7263d")
## The top cap above the bow.
@export var top_color := Color("f6c431")
## The paper flap, the ribbons and bows, the Festival Star's tassels.
@export var tail_color := Color("f6c431")
## The small corner patches. Transparent: a shade darker than the paper under them.
@export var patch_color := Color(0, 0, 0, 0)
## The model's mark: the Twin Eyes' eyes, the Green Corners' big corners, the Festival Star's
## stars, the Night Hawk's spine line.
@export var mark_color := Color(0, 0, 0, 0)
## The second mark: the Green Corners' corner band, the Night Hawk's bow line.
@export var mark2_color := Color(0, 0, 0, 0)
## The Four Colours only: top left, top right, bottom left, bottom right (as the flyer sees it).
@export var quarters := PackedColorArray()
