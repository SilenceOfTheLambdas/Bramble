extends Node
## Talks to the small Windows program in helpers, which does what Godot cannot: hear
## Ctrl+Alt+B in any app, say when the mouse pointer should be left alone, keep Bramble
## off the taskbar, and start it with Windows.

signal pressed
## "state" is "ready", or "taken" when another program already uses the keys.
signal settled(state: String)
## Bramble was already running, so this one should quit.
signal second
## Somebody opened Bramble again.
signal called
signal startup_known(on: bool)

## Whether a mouse button is held or something is full screen. Only kept up to date
## between watch(true) and watch(false); otherwise it plays safe.
var busy := true

var _pipe: FileAccess
var _helper := 0
var _heard := ""


func _ready() -> void:
	var path := _helper_path()
	if OS.get_name() != "Windows" or not FileAccess.file_exists(path):
		return
	var started := OS.execute_with_pipe(path, [str(OS.get_process_id())], false)
	if started.is_empty():
		return
	_pipe = started.stdio
	_helper = started.pid


func can_watch() -> bool:
	return _pipe != null and OS.is_process_running(_helper)


func watch(on: bool) -> void:
	busy = true
	tell("watch" if on else "rest")


func tell(words: String) -> void:
	if can_watch():
		_pipe.store_string(words + "\n")
		_pipe.flush()


## Next to Bramble once packaged, and in the project until then.
func _helper_path() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("hotkey.exe")
	return ProjectSettings.globalize_path("res://helpers/hotkey.exe")


func _process(_delta: float) -> void:
	if not _pipe:
		return
	_heard += _pipe.get_buffer(64).get_string_from_ascii()
	while "\n" in _heard:
		var word := _heard.get_slice("\n", 0).strip_edges()
		_heard = _heard.substr(_heard.find("\n") + 1)
		if word == "press":
			pressed.emit()
		elif word in ["busy", "free"]:
			busy = word == "busy"
		elif word == "second":
			second.emit()
		elif word == "called":
			called.emit()
		elif word.begins_with("startup-"):
			startup_known.emit(word == "startup-on")
		elif word:
			settled.emit(word)


func _exit_tree() -> void:
	if _helper and OS.is_process_running(_helper):
		OS.kill(_helper)
