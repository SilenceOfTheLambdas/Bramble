extends "res://src/system/hotkey.gd"
## Stands in for the Windows helper: hears nothing from the computer, and remembers what it is told.

var said: Array[String] = []


func _ready() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func can_watch() -> bool:
	return true


func watch(on: bool) -> void:
	super(on)
	busy = not on  # the real one answers that no button is held


func tell(words: String) -> void:
	# The names of windows differ from run to run.
	said.append(words.get_slice(" ", 0) if words.begins_with("through") or words.begins_with("hide") else words)
