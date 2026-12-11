class_name StoryChapter
extends Resource
## A story chapter: its title card and its steps, in order.

## On the title card under "CHAPTER n".
@export var title := ""
## One line on the title card and in the chapter list.
@export var tagline := ""
@export var steps: Array[StoryStep] = []


## The step with this id (an empty step when there is none, so a missing step only loses
## its words).
func step(id: String) -> StoryStep:
	for s in steps:
		if s.id == id:
			return s
	push_warning("[Story] chapter '%s' has no step '%s'" % [title, id])
	return StoryStep.new()
