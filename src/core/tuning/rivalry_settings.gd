@tool
class_name RivalrySettings
extends Resource
## The neighbourhood rivalry board (tuning/rivalry.tres): the areas players pick, the titles by
## overall rank, and the range of the AI neighbourhoods' weekly numbers.

## The neighbourhoods on the board, in English. Players pick one each; the rest are AI.
@export var areas: Array[String] = []
## An area's title by its overall rank on the board (first, second, ...). The last one is used
## for any rank past the end.
@export var titles: Array[String] = []
## The area each player has until they pick one (index into `areas`): Player 1, Player 2.
@export var default_areas := Vector2i(0, 1)

@export_group("AI neighbourhoods")
## Cuts an AI area makes in a whole week (low, high).
@export var ai_cuts := Vector2i(6, 34)
## Wins an AI area makes in a whole week (low, high).
@export var ai_wins := Vector2i(2, 14)
## An AI area's longest flight this week, s (low, high). A fight lasts 120 s.
@export var ai_longest_flight := Vector2(35.0, 110.0)
## An AI area's best recovery this week, s (low, high).
@export var ai_best_recovery := Vector2(9.0, 24.0)
## The chance an AI area has a recovery time at all this week (they don't all chase).
@export_range(0.0, 1.0, 0.01) var ai_recovery_chance := 0.8
## The share of their week's cuts and wins the AI areas already have on Monday morning; it
## grows to all of it by Sunday night, so the board fills up as the week goes on.
@export_range(0.0, 1.0, 0.01) var ai_monday_share := 0.2


## The title for an overall rank (1 = first).
func title_for(rank: int) -> String:
	if titles.is_empty():
		return ""
	return titles[clampi(rank - 1, 0, titles.size() - 1)]
