extends PopupPanel
## The menu, opened by right-clicking Bramble or from the tray icon. It remembers its settings between runs.

signal changed
signal quit_chosen
signal away_chosen
signal startup_chosen(on: bool)
## To add lines of your own for him to say.
signal lines_chosen
## The program in use before the menu is, or is not, a game.
signal game_marked(game: bool)

const CHAOS := ["Calm", "Mildly annoying", "Full menace"]
const TALK := ["Silent", "Quiet", "Normal", "Chatty"]
const INK := Color("2b2321")
const PAPER := Color("f4efd8")
const GREEN := Color("5f8f5a")

var file := "user://settings.cfg"
## 0 is calm, 1 is mildly annoying and 2 is full menace.
var chaos := 1
## Bramble's size, where 1 is normal.
var size_factor := 1.0
var sound := true
## Whether Bramble may look for videos to watch.
var videos := true
## Whether Bramble may listen to music apps and dance.
var dance := true
## How much he says: 0 is nothing, then quiet, normal and chatty.
var talk := 2
## Whether Bramble may remark on what you are doing.
var chatter := false
## A folder of Git projects he may watch, or "".
var projects := ""

var _chaos_name := Label.new()
var _size_name := Label.new()
var _talk_name := Label.new()
var _talk_slider := HSlider.new()
var _chaos_slider := HSlider.new()
var _size_slider := HSlider.new()
var _sound_switch := CheckButton.new()
var _videos_switch := CheckButton.new()
var _dance_switch := CheckButton.new()
var _chatter_switch := CheckButton.new()
var _startup_switch := CheckButton.new()
var _projects_button := Button.new()
var _lines_button := Button.new()
var _game_buttons := HBoxContainer.new()
var _game_question := Label.new()
## The program the question is about, or "" before one has been seen.
var _program := ""
var _away := Button.new()
var _quit := Button.new()
var _hotkey_hint := Label.new()
## Says when a mouse button is held: Godot does not notice clicks in other apps.
var _watcher: Node
var _was_free := false
var _closed_at := -1000


func _ready() -> void:
	_read()
	theme = _make_theme()
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 210
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	_add_slider(rows, "Chaos", _chaos_name, _chaos_slider, 0, 2, 1, chaos)
	_add_slider(rows, "Size", _size_name, _size_slider, 0.75, 1.25, 0.125, size_factor)
	_add_slider(rows, "Talking", _talk_name, _talk_slider, 0, 3, 1, talk)
	_sound_switch.text = "Sound"
	_sound_switch.button_pressed = sound
	rows.add_child(_sound_switch)
	_videos_switch.text = "Watch videos with me"
	_videos_switch.button_pressed = videos
	_videos_switch.visible = OS.get_name() == "Windows"
	rows.add_child(_videos_switch)
	_dance_switch.text = "Dance to music"
	_dance_switch.button_pressed = dance
	_dance_switch.visible = OS.get_name() == "Windows"
	rows.add_child(_dance_switch)
	_lines_button.text = "Add my own lines..."
	rows.add_child(_lines_button)
	_chatter_switch.text = "Comment on what I do"
	_chatter_switch.button_pressed = chatter
	_chatter_switch.visible = OS.get_name() == "Windows"
	rows.add_child(_chatter_switch)
	rows.add_child(_projects_button)
	_game_question.add_theme_font_size_override("font_size", 12)
	_game_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game_question.custom_minimum_size.x = 210
	rows.add_child(_game_question)
	for game: bool in [true, false]:
		var button := Button.new()
		button.text = "Yes" if game else "No"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			game_marked.emit(game)
			hide())
		_game_buttons.add_child(button)
	rows.add_child(_game_buttons)
	_startup_switch.text = "Start with Windows"
	_startup_switch.visible = false
	rows.add_child(_startup_switch)
	_hotkey_hint.add_theme_font_size_override("font_size", 12)
	_hotkey_hint.visible = false
	rows.add_child(_hotkey_hint)
	rows.add_child(_away)
	_quit.text = "Quit"
	rows.add_child(_quit)
	_show_names()
	AudioServer.set_bus_mute(0, not sound)

	_chaos_slider.value_changed.connect(func(value: float) -> void:
		chaos = int(value)
		_apply())
	_size_slider.value_changed.connect(func(value: float) -> void:
		size_factor = value
		_apply())
	_talk_slider.value_changed.connect(func(value: float) -> void:
		talk = int(value)
		_apply())
	_sound_switch.toggled.connect(func(on: bool) -> void:
		sound = on
		_apply())
	_videos_switch.toggled.connect(func(on: bool) -> void:
		videos = on
		_apply())
	_dance_switch.toggled.connect(func(on: bool) -> void:
		dance = on
		_apply())
	_chatter_switch.toggled.connect(func(on: bool) -> void:
		chatter = on
		_apply())
	_lines_button.pressed.connect(func() -> void:
		lines_chosen.emit()
		hide())
	_startup_switch.toggled.connect(startup_chosen.emit)
	_projects_button.pressed.connect(_choose_projects)
	_away.pressed.connect(away_chosen.emit)
	_quit.pressed.connect(quit_chosen.emit)
	popup_hide.connect(func() -> void:
		_closed_at = Time.get_ticks_msec()
		_watcher.watch(false))


## One folder, either a project or a folder of them. Pressing again forgets it.
func _choose_projects() -> void:
	hide()
	if projects:
		projects = ""
		_apply()
		return
	DisplayServer.file_dialog_show("Choose a project, or a folder of projects", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, PackedStringArray(),
		func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
			if ok and paths:
				projects = paths[0]
				_apply())


func watch_with(watcher: Node) -> void:
	_watcher = watcher


## Closes the menu when something else is clicked.
func _process(_delta: float) -> void:
	if not visible:
		return
	if not _watcher.busy:
		_was_free = true
	elif _was_free and not Rect2i(position, size).has_point(DisplayServer.mouse_get_position()):
		hide()


## Whether the click that is opening the menu has just closed it.
func has_just_closed() -> bool:
	return Time.get_ticks_msec() - _closed_at < 400


## Which program the question about games is about.
func show_program(title: String) -> void:
	_program = title
	_show_names()


func show_startup(on: bool) -> void:
	_startup_switch.visible = true
	_startup_switch.set_pressed_no_signal(on)


func show_hotkey(state: String) -> void:
	_hotkey_hint.visible = true
	if state == "ready":
		_hotkey_hint.text = "Ctrl+Alt+B: send away or call back"
	else:
		_hotkey_hint.text = "Ctrl+Alt+B is taken by another app"


## Opens beside a point on the screen, kept inside the area given.
func open(at: Vector2i, area: Rect2i, is_away := false) -> void:
	_away.text = "Call Bramble back" if is_away else "Send Bramble away"
	reset_size()
	var corner := at - Vector2i(size.x / 2, size.y + 8)
	corner = corner.clamp(area.position, area.end - size)
	popup(Rect2i(corner, size))
	_was_free = false
	_watcher.watch(true)


func _apply() -> void:
	AudioServer.set_bus_mute(0, not sound)
	_show_names()
	var saved := ConfigFile.new()
	saved.set_value("bramble", "chaos", chaos)
	saved.set_value("bramble", "size", size_factor)
	saved.set_value("bramble", "sound", sound)
	saved.set_value("bramble", "talk", talk)
	saved.set_value("bramble", "videos", videos)
	saved.set_value("bramble", "dance", dance)
	saved.set_value("bramble", "chatter", chatter)
	saved.set_value("bramble", "projects", projects)
	saved.save(file)
	changed.emit()


func _read() -> void:
	var saved := ConfigFile.new()
	if saved.load(file) != OK:
		return
	chaos = clampi(int(saved.get_value("bramble", "chaos", chaos)), 0, 2)
	size_factor = clampf(float(saved.get_value("bramble", "size", size_factor)), 0.75, 1.25)
	talk = clampi(int(saved.get_value("bramble", "talk", talk)), 0, 3)
	sound = bool(saved.get_value("bramble", "sound", sound))
	videos = bool(saved.get_value("bramble", "videos", videos))
	dance = bool(saved.get_value("bramble", "dance", dance))
	chatter = bool(saved.get_value("bramble", "chatter", chatter))
	projects = str(saved.get_value("bramble", "projects", projects))


func _show_names() -> void:
	_projects_button.visible = chatter
	_projects_button.text = "Stop watching my projects" if projects else "Watch my projects..."
	_game_buttons.visible = chatter and _program != "" and OS.get_name() == "Windows"
	_game_question.visible = _game_buttons.visible
	_game_question.text = "Is %s a game?" % _program
	_chaos_name.text = CHAOS[chaos]
	_talk_name.text = TALK[talk]
	_lines_button.visible = talk > 0
	_size_name.text = "%d%%" % roundi(size_factor * 100.0)


func _add_slider(rows: Container, title_text: String, value_name: Label, slider: HSlider, low: float, high: float, step: float, value: float) -> void:
	var line := HBoxContainer.new()
	var title_label := Label.new()
	title_label.text = title_text
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title_label)
	line.add_child(value_name)
	rows.add_child(line)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.tick_count = roundi((high - low) / step) + 1
	slider.ticks_on_borders = true
	slider.custom_minimum_size.y = 22
	rows.add_child(slider)


func _box(fill: Color, border: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = INK
	box.set_border_width_all(border)
	box.set_content_margin_all(margin)
	return box


func _make_theme() -> Theme:
	var look := Theme.new()
	look.default_font_size = 14
	look.set_stylebox("panel", "PopupPanel", _box(PAPER, 2, 12))
	for type: String in ["Label", "Button", "CheckButton"]:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			look.set_color(state, type, INK)
	var groove := _box(Color("cfc9ae"), 1, 0)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	look.set_stylebox("slider", "HSlider", groove)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		look.set_stylebox(state, "HSlider", _box(GREEN, 1, 0))
	look.set_stylebox("normal", "Button", _box(Color("e6dfc0"), 2, 5))
	look.set_stylebox("hover", "Button", _box(Color("d9a08c"), 2, 5))
	look.set_stylebox("pressed", "Button", _box(Color("c97f68"), 2, 5))
	for type: String in ["Button", "CheckButton", "HSlider"]:
		look.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		look.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	# Ready-made icons are white, for dark themes, so draw our own.
	look.set_icon("grabber", "HSlider", _svg(16, '<circle cx="8" cy="8" r="6.5" fill="#5f8f5a" stroke="#2b2321" stroke-width="2"/>'))
	look.set_icon("grabber_highlight", "HSlider", _svg(16, '<circle cx="8" cy="8" r="6.5" fill="#7db377" stroke="#2b2321" stroke-width="2"/>'))
	look.set_icon("tick", "HSlider", _svg(2, '<rect width="2" height="2" fill="#2b2321"/>'))
	look.set_icon("checked", "CheckButton", _svg(34, '<rect x="1" y="9" width="32" height="16" rx="8" fill="#5f8f5a" stroke="#2b2321" stroke-width="2"/><circle cx="25" cy="17" r="5" fill="#f4efd8" stroke="#2b2321" stroke-width="2"/>'))
	look.set_icon("unchecked", "CheckButton", _svg(34, '<rect x="1" y="9" width="32" height="16" rx="8" fill="#cfc9ae" stroke="#2b2321" stroke-width="2"/><circle cx="9" cy="17" r="5" fill="#f4efd8" stroke="#2b2321" stroke-width="2"/>'))
	return look


func _svg(side: int, shapes: String) -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [side, side, shapes])
	return ImageTexture.create_from_image(image)
