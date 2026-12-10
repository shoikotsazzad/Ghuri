class_name LevelBadge
extends PanelContainer
## Level and XP for the corner of a menu: the level ring, the level and its title, and the XP
## towards the next level. Reads a player's profile record and refreshes when it changes.

## Titles that grow with the level (every few levels a new one).
const TITLES := ["Rooftop Rookie", "Line Runner", "Sky Climber", "Manja Hand", "Cutter",
	"Wind Reader", "Sky Duelist", "Rooftop Champion", "Ustad of the Sky"]

## Show the "XP to next level" note.
@export var show_next := true
## Which player's record (0 = player 1).
@export var player_index := 0

@onready var _ring: LevelRing = %Ring
@onready var _title: Label = %Title
@onready var _name: Label = %Name
@onready var _xp: Label = %Xp


func _ready() -> void:
	Profile.changed.connect(refresh)
	refresh()


static func title_for(level: int) -> String:
	return TITLES[clampi((level - 1) / 3, 0, TITLES.size() - 1)]


func refresh() -> void:
	var rec := Profile.player(player_index)
	var lv := rec.level()
	var prog := rec.level_progress()
	_ring.level = lv
	_ring.progress = float(prog.x) / maxf(prog.y, 1.0)
	_title.text = "LEVEL %d" % lv
	_name.text = title_for(lv)
	if lv >= Profile.PROGRESSION.max_level:
		_xp.text = "%d XP  -  top level" % rec.xp
	elif show_next:
		_xp.text = "%d / %d XP  -  %d to go" % [prog.x, prog.y, prog.y - prog.x]
	else:
		_xp.text = "%d / %d XP" % [prog.x, prog.y]
