extends "res://tests/case.gd"
## The scene as it is really run, with the real helper, and the menu.

const CASES := ["scene", "menu"]


func set_up() -> void:
	if case == "menu":
		super()


func run() -> void:
	if case == "menu":
		keep_calm()
		stand()
		var menu: Window = pet._menu
		pet._open_menu(Vector2i(area().get_center()))
		await wait(0.3)
		for i in 5:  # it closes by itself if you click something else meanwhile
			if menu.visible:
				break
			pet._open_menu(Vector2i(area().get_center()))
			await wait(0.3)
		check(menu.visible, "opens")
		check(area().encloses(Rect2i(menu.position, menu.size)), "fits on the screen")
		menu._chaos_slider.value = 2
		menu._size_slider.value = 1.25
		check(menu.chaos == 2 and is_equal_approx(menu.size_factor, 1.25), "its sliders work")
		menu._away.pressed.emit()
		check(pet._state == "leave" and not menu.visible, "sends him away")
		check(await until_state("away", 8.0), "he goes")
		pet._open_menu(Vector2i(area().get_center()))
		await wait(0.1)
		check(menu._away.text == "Call Bramble back", "offers to call him back")
		pet._hotkey.called.emit()
		check(pet._state != "away", "opening the program again does too")
		var saved := ConfigFile.new()
		check(saved.load(menu.file) == OK and saved.get_value("bramble", "chaos") == 2, "remembers the settings")
		return
	var real: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	real._hoard.file = own_file("hoard")
	real._menu.file = own_file("settings")
	root.add_child(real)
	await wait(5.0)
	check(real._sprite.texture != null, "he is drawn")
	check(OS.get_name() != "Windows" or real._hotkey.can_watch(), "the helper is running")
