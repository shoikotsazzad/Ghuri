class_name LevelBadge
extends PanelContainer
## Level and XP: a round level badge, the XP bar and the XP still needed for the next level.
## Reads the Profile and refreshes when it changes.

## Show the "XP to next level" line under the bar.
@export var show_next := true

@onready var _level: Label = %Level
@onready var _title: Label = %Title
@onready var _bar: ProgressBar = %Bar
@onready var _xp: Label = %Xp


func _ready() -> void:
	Profile.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var lv := Profile.level()
	var prog := Profile.level_progress()
	_level.text = str(lv)
	_title.text = "LEVEL %d" % lv
	_bar.max_value = maxf(prog.y, 1.0)
	_bar.value = prog.x
	if lv >= Profile.PROGRESSION.max_level:
		_xp.text = "%d XP  -  top level" % Profile.xp
	elif show_next:
		_xp.text = "%d / %d XP  -  %d to level %d" % [prog.x, prog.y, prog.y - prog.x, lv + 1]
	else:
		_xp.text = "%d / %d XP" % [prog.x, prog.y]
