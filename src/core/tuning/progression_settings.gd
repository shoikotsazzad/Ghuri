class_name ProgressionSettings
extends Resource
## XP rewards for a finished match and the level curve (tuning/progression.tres).

@export_group("XP per match")
## For winning a match.
@export_range(0, 2000, 1) var xp_win := 100
## For a draw.
@export_range(0, 2000, 1) var xp_draw := 40
## For finishing a match you lost.
@export_range(0, 2000, 1) var xp_loss := 15
## For each rival kite you cut.
@export_range(0, 1000, 1) var xp_per_cut := 30
## For each second your kite was up during the fight (not cut, not crashed).
@export_range(0.0, 20.0, 0.05) var xp_per_survival_second := 0.5

@export_group("Levels")
## XP needed to go from level 1 to level 2.
@export_range(10, 100000, 10) var first_level_xp := 200
## Each level after that needs this much more XP than the one before.
@export_range(0, 100000, 10) var level_xp_step := 100
## Highest level.
@export_range(1, 999, 1) var max_level := 50


## Total XP needed to reach `level` (level 1 needs none).
func xp_for_level(level: int) -> int:
	var n := clampi(level, 1, max_level) - 1
	return n * first_level_xp + level_xp_step * n * (n - 1) / 2


## The level reached with this much total XP.
func level_for_xp(xp: int) -> int:
	var level := 1
	while level < max_level and xp >= xp_for_level(level + 1):
		level += 1
	return level
