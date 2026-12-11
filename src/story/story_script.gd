class_name StoryScript
extends Resource
## Every word of the story: the chapters, in order, and the card at the end.

@export var chapters: Array[StoryChapter] = []
## The card after the last chapter.
@export var end_title := ""
@export var end_line := ""


## Every "SPEAKER: text" line and every task, with where it is (for the text-fit test).
func all_text() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in chapters.size():
		var ch := chapters[c]
		for s in ch.steps:
			for list: String in ["lines", "done_lines", "retry_lines", "barks"]:
				for l: String in s.get(list):
					out.append({"chapter": c + 1, "step": s.id, "kind": "line", "text": l})
			if s.task != "":
				out.append({"chapter": c + 1, "step": s.id, "kind": "task", "text": s.task})
			for o: String in s.choices:
				out.append({"chapter": c + 1, "step": s.id, "kind": "choice", "text": o})
	return out


## "UNCLE: Up here!" -> ["UNCLE", "Up here!"]; a line with no speaker -> ["", text].
static func split_line(l: String) -> PackedStringArray:
	var i := l.find(":")
	if i <= 0 or i > 20 or l.left(i).to_upper() != l.left(i):
		return PackedStringArray(["", l.strip_edges()])
	return PackedStringArray([l.left(i).strip_edges(), l.substr(i + 1).strip_edges()])
