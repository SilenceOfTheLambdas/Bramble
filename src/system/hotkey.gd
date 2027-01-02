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
## "perches" is up to date.
signal perches_known
## The window being followed is here now, or hidden behind another, or closed.
signal window_moved(window: String, left: int, right: int, top: int)
signal window_covered(window: String)
signal window_gone(window: String)
## A window is playing a video here, or the video stopped.
signal video_seen(at: Rect2i, full_screen: bool)
signal video_gone
## Music is playing at this many beats a minute, or 0 while no beat is heard, with the next
## beat this many seconds away. Or the music stopped.
signal music_heard(bpm: int, next: float, is_video: bool)
signal music_gone
## While asked: how long since anything was typed or clicked, a number for the program in
## use, whether it is a game or fills its screen, and where its middle is.
## A game was closed soon after it was started.
signal game_quit
## While asked: a game's window is here and it is called this, or it can no longer be seen.
signal game_seen(at: Rect2i, full_screen: bool, title: String)
signal game_gone
## The program in use, by name, for the menu to ask whether it is a game.
signal program_named(title: String)
## While asked: "low" battery, the charger "plugged" in, "busy" for a while, or the "disk" nearly full.
signal pc_noticed(what: String)
signal activity(idle: int, program: int, game: bool, fills: bool, middle: Vector2i)

## Stretches of the top edges of windows that can be seen, as of the last look_for_perches().
var perches: Array[Dictionary] = []

## Whether a mouse button is held or something is full screen. Only kept up to date
## between watch(true) and watch(false); otherwise it plays safe.
var busy := true
## Whether something is full screen. Only kept up to date while watch_screen is on.
var full := false
var _watching_screen := false

var _pipe: FileAccess
var _helper := 0
var _heard := ""
var _found: Array[Dictionary] = []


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


func watch_screen(on: bool) -> void:
	if on != _watching_screen:
		_watching_screen = on
		full = false
		tell("screen on" if on else "screen off")


func look_for_perches() -> void:
	tell("perches")


## Keeps an eye on a window, and on its top edge between these distances from its left.
func follow(window: String, from: int, to: int) -> void:
	tell("follow %s %d %d" % [window, from, to])


func unfollow() -> void:
	tell("unfollow")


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
	_heard += _pipe.get_buffer(1024).get_string_from_ascii()
	while "\n" in _heard:
		var word := _heard.get_slice("\n", 0).strip_edges()
		_heard = _heard.substr(_heard.find("\n") + 1)
		_hear(word)


## One line from the helper.
func _hear(word: String) -> void:
	if word == "press":
		pressed.emit()
	elif word in ["busy", "free"]:
		busy = word == "busy"
	elif word in ["full", "clear"]:
		full = _watching_screen and word == "full"
	elif word == "second":
		second.emit()
	elif word == "called":
		called.emit()
	elif word.begins_with("startup-"):
		startup_known.emit(word == "startup-on")
	elif word == "perches":
		perches = _found
		_found = []
		perches_known.emit()
	elif word == "no-music":
		music_gone.emit()
	elif word == "marked":
		pass  # the choice has been saved
	elif word == "no-game":
		game_gone.emit()
	elif word == "no-video":
		video_gone.emit()
	elif " " in word:
		_hear_of_window(word.split(" "))
	elif word:
		settled.emit(word)


func _hear_of_window(parts: PackedStringArray) -> void:
	match parts[0]:
		"game":
			var corner := Vector2i(parts[1].to_int(), parts[2].to_int())
			game_seen.emit(Rect2i(corner, Vector2i(parts[3].to_int(), parts[4].to_int()) - corner), parts[5] == "1", " ".join(parts.slice(6)))
		"last":
			program_named.emit(" ".join(parts.slice(1)))
		"pc":
			pc_noticed.emit(parts[1])
		"gamequit":
			game_quit.emit()
		"activity":
			activity.emit(parts[1].to_int(), parts[2].to_int(), parts[3] == "1", parts[4] == "1", Vector2i(parts[5].to_int(), parts[6].to_int()))
		"music":
			music_heard.emit(parts[1].to_int(), parts[2].to_int() / 1000.0, parts.size() > 3 and parts[3] == "1")
		"perch":
			_found.append({"window": parts[1], "left": parts[2].to_int(), "right": parts[3].to_int(), "top": parts[4].to_int(),
				"in_use": parts[5] == "1", "window_left": parts[6].to_int(), "window_right": parts[7].to_int()})
		"at":
			window_moved.emit(parts[1], parts[2].to_int(), parts[3].to_int(), parts[4].to_int())
		"covered":
			window_covered.emit(parts[1])
		"gone":
			window_gone.emit(parts[1])
		"video":
			var corner := Vector2i(parts[2].to_int(), parts[3].to_int())
			video_seen.emit(Rect2i(corner, Vector2i(parts[4].to_int(), parts[5].to_int()) - corner), parts[6] == "1")


func _exit_tree() -> void:
	if _helper and OS.is_process_running(_helper):
		OS.kill(_helper)
