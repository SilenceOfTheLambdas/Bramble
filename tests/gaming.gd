extends "res://tests/case.gd"
## A game on, which like a video is here only a place on the screen: what he says about it,
## and the turns he takes between it, a video and dancing.

const CASES := ["comments", "unnamed", "full_screen", "both", "triple", "own_video", "alone", "turns", "all_three",
	"game_closed", "video_closed", "shooed", "second_screen", "helper_words", "menu_question"]

## [state, what he is looking at] each time he settles to something.
var _did: Array[String] = []


func set_up() -> void:
	super()
	pet.menu.chatter = true
	pet.menu.dance = true


func run() -> void:
	keep_calm()
	stand(1400.0)
	var chatter: Node = pet.chatter
	pet.gaming.turn_lasts = Vector2(9.0, 9.0)
	match case:
		"comments", "unnamed", "full_screen":
			pet.menu.talk = 2
			var title := "" if case == "unnamed" else "Elden Ring"
			game(200, case == "full_screen", title)
			if case == "full_screen":
				chatter.fills = true
				chatter.middle = area().get_center()
			await wait(0.2)
			pet.gaming._think = 0.1
			check(await until(func() -> bool: return pet.bubble.visible, 8.0), "talks about the game")
		"both", "triple", "own_video":
			pet.menu.talk = 2
			if case != "both":
				pet.dancing.on_music_heard(100, 0.5, case == "own_video")
			video(1500)
			game(200)
			await wait(0.2)
			var wanted := "triple" if case == "triple" else "both"
			check(pet.gaming.situation() == wanted, "counts it as %s: %s" % [wanted, pet.gaming.situation()])
			check(wanted in chatter._said_at or chatter.pending == wanted, "remarks on it")
		"alone":
			game(200)
			await wait(6.0)
			check(not pet.gaming.is_taking_turns() and "view" not in states, "a game alone is not sat down to")
		"turns":
			video(1500)
			game(200)
			await _watch_him(3)
			check(_did == ["view video", "view game", "view video"], str(_did))
		"all_three":
			pet.dancing.on_music_heard(100, 0.5)
			video(1500)
			game(200)
			await _watch_him(4)
			check(_did == ["dance", "view video", "dance", "view game"], str(_did))
		"game_closed", "video_closed":
			video(1500)
			game(200)
			await _watch_him(2)
			if case == "game_closed":
				pet.gaming.on_game_gone()
				check(pet.gaming.looking == "video", "has the video to watch again")
				check(await until_clip("idle", 10.0), "gets up from the game")
			else:
				pet.watching.on_video_gone()
				await wait(3.0)
				check(pet.state != "view" and not pet.gaming.is_taking_turns(), "no more turns")
		"shooed":
			video(1500)
			game(200)
			await _watch_him(1)
			click()
			check(await until_clip("idle", 10.0), "gets up")
			await wait(8.0)
			check(pet.state not in ["view", "dance"], "and stays off it a while")
		"second_screen":
			if not has_second_screen():
				return
			video(900)
			var other := DisplayServer.screen_get_usable_rect(1 - pet.screen)
			pet.gaming.on_game_seen(other, true, "Elden Ring")
			await _watch_him(3)
			check(_did == ["view video", "view game", "view video"], str(_did))
			check(pet.screens.screen_at(Vector2(pet.x + 50.0, area().get_center().y)) >= 0, "ends up on a screen")
		"menu_question":
			check(not pet.menu._game_buttons.visible, "no question before a program is seen")
			pet.hotkey._hear_of_window("last Visual Studio Code".split(" "))
			pet.menu._show_names()
			check(pet.menu._game_question.text == "Is Visual Studio Code a game?", pet.menu._game_question.text)
			check(pet.menu._game_buttons.visible and pet.menu._game_question.visible, "asks")
			var heard: Array[String] = []
			pet.hotkey.settled.connect(func(state: String) -> void: heard.append(state))
			pet.hotkey._hear("marked")
			check(heard.is_empty(), "a saved choice says nothing of the hotkey: %s" % [heard])
			pet.hotkey._hear("ready")
			check(heard == ["ready"], "which is still heard")
		"helper_words":
			pet.hotkey._hear_of_window("game 100 50 900 650 1 The Witcher 3".split(" "))
			check(pet.gaming.game == {"at": Rect2i(100, 50, 800, 600), "full": true, "name": "The Witcher 3"}, str(pet.gaming.game))
			pet.hotkey._hear_of_window("game 100 50 900 650 0 ".strip_edges().split(" "))
			check(pet.gaming.game.name == "", "a game may have no name")
			pet.menu.chatter = false
			pet._on_menu_changed()
			check(pet.gaming.game.is_empty(), "forgotten when comments are switched off")


## Notes what he settles to, until he has done so this many times.
func _watch_him(times: int) -> void:
	var last := ""
	var end := clock + 40.0 * times
	while _did.size() < times and clock < end:
		var now := ""
		if pet.state == "view" and pet.clip == "view":
			now = "view " + pet.gaming.looking
		elif pet.state == "dance" and pet.clip in pet.dancing.DANCES + ["cow"]:
			now = "dance"
		if now and now != last:
			_did.append(now)
		if now or pet.state in ["walk", "idle", "go", "visit"]:
			last = now
		await process_frame


func video(along: int) -> void:
	var at := DisplayServer.screen_get_position(pet.screen)
	pet.watching.on_video_seen(Rect2i(at + Vector2i(along, 200), Vector2i(700, 500)), false)


func game(along: int, full := false, title := "Elden Ring") -> void:
	var at := DisplayServer.screen_get_position(pet.screen)
	var covering := Rect2i(at, DisplayServer.screen_get_size(pet.screen))
	pet.gaming.on_game_seen(covering if full else Rect2i(at + Vector2i(along, 200), Vector2i(900, 600)), full, title)
