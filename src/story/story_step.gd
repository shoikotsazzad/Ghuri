class_name StoryStep
extends Resource
## One step of a story chapter: what is said, the task the player must do to go on, and what
## is said when it's done or goes wrong. Lines are "SPEAKER: text" (YOU, UNCLE, LITTLE BROTHER,
## RIVAL). In lines and tasks, {pull}, {reel}, {steer}, {helper} and {menu} become the keys from
## the Input Map, and {target_line}, {start_line}, {wind} and {tail} the numbers of the moment.

## Name the story director looks the step up by.
@export var id := ""
## Said before the task; the game waits while they are up.
@export var lines := PackedStringArray()
## What to do, on the task plate ("Hold {pull} to lift your kite"). Empty: no task.
@export var task := ""
## A step that asks: the options, picked with steer and pull (the last line is the question).
@export var choices := PackedStringArray()
## Said once the task is done; the game waits while they are up.
@export var done_lines := PackedStringArray()
## Remarks during the task that don't stop the game (a step says which one fits).
@export var barks := PackedStringArray()
## Said during play when it goes wrong (a wrong pick, a press too soon, a lost kite), one at
## a time and in turn. A step says which one fits.
@export var retry_lines := PackedStringArray()
