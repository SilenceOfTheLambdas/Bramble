extends SceneTree
## What every test shares. Each test file has CASES, and a run() that plays the one named by
## "case". Run them with tests/run.ps1, which makes time go in fixed steps, so that a case does
## exactly the same each time and can be compared with a trace of an earlier run.

var case := ""
var pet: Node
var clock := 0.0
## What has played and what he has wanted to do, in order.
var clips: Array[String] = []
var states: Array[String] = []
## The pretend pointer rests here, unless it is stroking him or "pointing" says where it goes.
var spot := Vector2(-900, -900)
var stroking := false
var pointing := Callable()

var _failures: Array[String] = []
var _trace: FileAccess
var _frame := 0
var _said := 0
var _names := {}
var _files: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	case = args[0]
	if args.size() > 1:
		_trace = FileAccess.open(args[1], FileAccess.WRITE)
	seed(hash(case))
	_begin.call_deferred()


func _begin() -> void:
	set_up()
	if pet:
		root.add_child(pet)
		await wait(0.5)
		clips.clear()
		states.clear()
	await run()
	for file in _files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	if pet and DirAccess.dir_exists_absolute(pet._events.folder):
		for left in DirAccess.get_files_at(pet._events.folder):
			DirAccess.remove_absolute(pet._events.folder.path_join(left))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pet._events.folder))
	for failure in _failures:
		print("FAILED: ", failure)
	print("CASE OK" if _failures.is_empty() else "CASE FAILED")
	quit(0 if _failures.is_empty() else 1)


## Makes Bramble. A test can change him here before he starts.
func set_up() -> void:
	pet = load("res://tests/pet.gd").new()
	pet.hoard.file = own_file("hoard")
	pet.menu.file = own_file("settings")
	pet.chatter.own_file = own_file("lines")  # never your real ones
	# An ordinary Wednesday afternoon, whatever the day is really.
	pet.chatter._today = func() -> Dictionary: return {"month": 3, "day": 10, "weekday": 3, "hour": 14}
	pet.menu.talk = 0  # only the tests of talking have him speak
	pet._events.folder = "user://test_events_%d" % OS.get_process_id()


func run() -> void:
	pass


## A file for this run alone, removed at the end.
func own_file(kind: String) -> String:
	var path := "user://test_%s_%d.cfg" % [kind, OS.get_process_id()]
	_files.append(path)
	return path


func _process(delta: float) -> bool:
	clock += delta
	if not pet or not pet.is_node_ready():
		return false
	if pointing.is_valid():
		pet.fake = pointing.call()
	elif stroking:
		pet.fake = body() + Vector2(sin(clock * 14.0) * 22.0, 0)
	elif not pet.stealing.has_pointer:
		pet.fake = spot
	if clips.is_empty() or clips[-1] != pet.clip:
		clips.append(pet.clip)
	if states.is_empty() or states[-1] != pet.state:
		states.append(pet.state)
	if _trace:
		_write_trace()
	return false


# ---- For tests to use.

func check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append("%s (clips %s | states %s)" % [what, " ".join(clips.slice(-14)), " ".join(states.slice(-10))])


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Waits for something to be so, for at most this long. Returns whether it came.
func until(test: Callable, most: float) -> bool:
	var end := clock + most
	while not test.call():
		if clock >= end:
			return false
		await process_frame
	return true


func until_clip(clip: String, most := 20.0) -> bool:
	return await until(func() -> bool: return pet.clip == clip, most)


func until_state(state: String, most := 20.0) -> bool:
	return await until(func() -> bool: return pet.state == state, most)


func area() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(pet.screen)


## Keeps him from finding things to do by himself.
func keep_calm() -> void:
	pet.watching.rest = 1e9
	pet.dancing.rest = 1e9
	pet.pouncing.rest = 1e9
	pet.stealing.rest = 1e9


## Stands him this far from the left of the screen, until told otherwise.
func stand(along := 1000.0, direction := -1) -> void:
	pet.x = area().position.x + along
	pet.direction = direction
	pet.start("idle")
	pet.movement.begin("idle", 0.2)
	pet.state_left = 1e9


func walk(along := 1000.0, direction := -1) -> void:
	stand(along, direction)
	pet.start("walk")
	pet.movement.begin("walk", 0.2)
	pet.state_left = 1e9
	pet.movement.wants_turn = false


func sleep(along := 1000.0) -> void:
	stand(along)
	pet.start("sleep")
	pet.movement.begin("coiled")
	pet.state_left = 1e9


## Somewhere on him to point at.
func body() -> Vector2:
	return Vector2(root.position) + Vector2(pet.look.margin + pet.look.size.x * 0.45, pet.look.size.y * 0.68)


func press(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	pet._unhandled_input(event)


func click() -> void:
	press(true)
	press(false)


func poke_pile() -> void:
	press_pile(true)
	press_pile(false)


func press_pile(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	pet.hoard.window_input.emit(event)


func fill_pile(pieces: int) -> void:
	for i in pieces:
		pet.hoard.add(pet.hoard.KINDS[i * 5 % 8], Vector2(pet.hoard.position))


## Moves the pile along the floor, as by dragging.
func drag_pile(by: int) -> void:
	var at := [Vector2i(1000, 900)]
	pet.hoard.pointer = func() -> Vector2i: return at[0]
	press_pile(true)
	for i in range(1, 11):
		at[0] = Vector2i(1000 + by * i / 10, 900)
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		pet.hoard.window_input.emit(event)
	press_pile(false)


func is_on_screen() -> bool:
	return pet.x >= area().position.x - 1.0 and pet.x <= area().end.x - pet.look.size.x + 1.0


func has_second_screen() -> bool:
	if DisplayServer.get_screen_count() > 1:
		return true
	print("SKIPPED: needs a second screen")
	return false


# ---- The trace: everything that can be seen, heard or told to the helper, in every frame.

func _write_trace() -> void:
	_frame += 1
	var seen: Array[String] = []
	_look_at(root, seen)
	seen.sort()
	var said: Array = pet.hotkey.said.slice(_said)
	_said = pet.hotkey.said.size()
	_trace.store_line("%d %s %s %.2f %.2f %s %s %s" % [_frame, pet.clip, pet.state, pet.x, pet.altitude, root.position, hash("\n".join(seen)), ",".join(said)])
	if "--all" in OS.get_cmdline_user_args():
		_trace.store_line("  " + "\n  ".join(seen))


func _remembered(node: Node, script: Script) -> Array:
	if script not in _names:
		_names[script] = node.get_property_list().filter(func(property: Dictionary) -> bool:
			return property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.type not in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_DICTIONARY] and property.name != "file"
		).map(func(property: Dictionary) -> String: return property.name)
	return _names[script]


func _look_at(node: Node, seen: Array[String]) -> void:
	if node == pet.menu:
		return
	var script: Script = node.get_script()
	var kind := node.get_class()
	if node is Window:
		seen.append("%s '%s' %s %s %s %s" % [kind, node.title, node.visible, node.position, node.size, node.mouse_passthrough_polygon])
	elif node is Sprite2D:
		seen.append("%s %s %s %s %s %s" % [kind, node.visible, node.texture.resource_path if node.texture else "", node.transform, node.offset, node.flip_h])
	elif node is Label:
		seen.append("%s %s %s %s %s" % [kind, node.visible, node.text, node.position, node.modulate])
	elif node is AudioStreamPlayer:  # the pitch is different each time it plays
		seen.append("%s %s %s" % [kind, node.stream.resource_path, node.pitch_scale])
	elif node is Node2D and node != pet:
		seen.append("%s %s %s %s" % [kind, script.resource_path.get_file() if script else "", node.visible, node.transform])
	# The effects draw themselves from what they remember.
	if script and node is Node2D and node != pet or node.get_parent() is Window and node is Window:
		for property in _remembered(node, script):
			seen.append("%s.%s %s" % [script.resource_path.get_file() if script else kind, property, node.get(property)])
	for child in node.get_children():
		_look_at(child, seen)
