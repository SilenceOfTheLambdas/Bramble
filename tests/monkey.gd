extends "res://tests/case.gd"
## Everything happening to him at once, in no sensible order, for a minute and a half.

const CASES := ["one", "two", "three", "four", "five", "six"]

var chance := RandomNumberGenerator.new()


func set_up() -> void:
	super()
	chance.seed = hash(case)
	pet.menu.chaos = chance.randi_range(0, 2)
	pet.menu.chatter = true
	pet.menu.talk = 2
	pet.chatter._hour = func() -> int: return 14


func run() -> void:
	fill_pile(5)
	while clock < 90.0:
		await call(["_click", "_poke", "_poke", "_hotkey", "_point", "_point", "_stroke", "_drag", "_throw", "_video", "_no_video",
			"_full_video", "_music", "_no_music", "_window", "_window_moves", "_window_goes", "_remark", "_settings", "_move_pile", "_full"][chance.randi() % 21])
		await wait(chance.randf_range(0.1, 5.0))
	pet.hotkey.full = false
	pet.hotkey.perches.clear()
	pet.hotkey.window_gone.emit("1")
	pet.watching.on_video_gone()
	pet.dancing.on_music_gone()
	if pet.state in ["away", "leave"]:
		pet.leaving.toggle()
	keep_calm()
	check(await until(func() -> bool: return pet.state in ["idle", "walk"] and is_on_screen(), 60.0), "gets back to normal")


func somewhere() -> Vector2:
	return Vector2(chance.randf_range(area().position.x, area().end.x), chance.randf_range(area().end.y - 700, area().end.y))


func _click() -> void:
	spot = body()
	click()


func _poke() -> void:
	poke_pile()


func _hotkey() -> void:
	pet.leaving.toggle()


func _point() -> void:
	spot = somewhere()


func _stroke() -> void:
	stroking = true
	await wait(chance.randf_range(1.0, 9.0))
	stroking = false


func _drag() -> void:
	spot = body()
	pet.fake = spot
	press(true)
	spot = somewhere()
	await wait(chance.randf_range(0.3, 2.0))
	press(false)


func _throw() -> void:
	spot = body()
	pet.fake = spot
	press(true)
	var speed := Vector2.from_angle(chance.randf() * TAU) * chance.randf_range(1500, 4000)
	var from := clock
	var at := spot
	pointing = func() -> Vector2: return at + speed * (clock - from)
	await wait(0.2)
	press(false)
	pointing = Callable()


func _video() -> void:
	pet.watching.on_video_seen(Rect2i(Vector2i(somewhere()) - Vector2i(450, 300), Vector2i(900, 600)), false)


func _no_video() -> void:
	pet.watching.on_video_gone()


func _full_video() -> void:
	pet.watching.on_video_seen(Rect2i(DisplayServer.screen_get_position(0), DisplayServer.screen_get_size(0)), true)


func _music() -> void:
	pet.dancing.on_music_heard([0, 72, 100, 150][chance.randi() % 4], chance.randf() * 0.5)


func _no_music() -> void:
	pet.dancing.on_music_gone()


func _window() -> void:
	var at := area()
	var left := at.position.x + chance.randi_range(0, 900)
	pet.hotkey.perches.assign([{"window": "1", "left": left, "right": left + 800, "top": at.end.y - chance.randi_range(200, 700),
		"in_use": false, "window_left": left, "window_right": left + 800}])
	if pet.state in ["idle", "walk"] and pet.altitude <= 0.0:
		pet.start("perch")


func _window_moves() -> void:
	if pet.perching._perch:
		pet.hotkey.window_moved.emit("1", pet.perching._perch.left + chance.randi_range(-200, 200), pet.perching._perch.right, pet.perching._perch.top)


func _window_goes() -> void:
	pet.hotkey.perches.clear()
	(pet.hotkey.window_gone if chance.randf() < 0.5 else pet.hotkey.window_covered).emit("1")


func _remark() -> void:
	pet.chatter._spoke_at = -1e9
	pet.talking.on_event(["pass", "fail", "done", "commit"][chance.randi() % 4])


func _settings() -> void:
	pet.menu.chaos = chance.randi_range(0, 2)
	pet.menu.size_factor = [0.75, 1.0, 1.25][chance.randi() % 3]
	pet._on_menu_changed()


func _move_pile() -> void:
	drag_pile(chance.randi_range(-1500, 1500))


func _full() -> void:
	pet.hotkey.full = not pet.hotkey.full
