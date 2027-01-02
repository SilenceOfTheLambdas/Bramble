extends "res://tests/case.gd"
## Watching a video, which here is only a place on the screen.

const CASES := ["reacts", "moved", "stops", "clicked", "hotkey", "full", "goes_full", "full_but_wanted", "second_screen"]


func run() -> void:
	keep_calm()
	stand(1400.0)
	pet.watching.rest = 0.0
	if case in ["full", "full_but_wanted"]:
		video(0, true)
		check(await until_state("away", 8.0), "keeps out of the way")
		check(pet.hoard.away, "and so does the pile")
		if case == "full_but_wanted":
			pet.leaving.toggle()
			await wait(3.0)
			check(pet.state not in ["away", "leave"], "stays when called back")
			return
		await wait(1.0)
		pet.watching.on_video_gone()
		check(pet.state != "away" and not pet.hoard.away, "comes back after it")
		return
	if case == "second_screen":
		if not has_second_screen():
			return
		var other := DisplayServer.screen_get_usable_rect(1 - pet.screen)
		pet.watching.on_video_seen(Rect2i(other.get_center() - Vector2i(450, 300), Vector2i(900, 600)), false)
	else:
		video(900)
	check(await until_clip("view", 40.0), "sits down to watch")
	match case:
		"reacts":
			for clip: String in ["laugh", "fright", "cheer", "peek"]:
				pet.movement.begin(clip)
				check(await until_clip("view", 6.0), "goes on watching after a %s" % clip)
		"moved":
			video(1600)
			check(await until(func() -> bool: return pet.state == "go", 3.0), "moves too")
			check(await until_clip("view", 40.0), "and sits down again")
		"stops":
			pet.watching.on_video_gone()
			check(await until_clip("idle", 10.0), "gets up")
		"clicked":
			click()
			check(await until_clip("idle", 10.0), "gets up")
			check(pet.watching.rest > 30.0, "and does not go straight back")
		"hotkey":
			pet.leaving.toggle()
			check(await until_state("away", 12.0), "goes away")
		"goes_full":
			video(0, true)
			check(await until_state("away", 12.0), "keeps out of the way")
			pet.watching.on_video_gone()
			check(pet.state != "away", "comes back after it")


func video(along: int, full := false) -> void:
	var at := DisplayServer.screen_get_position(pet.screen)
	pet.watching.on_video_seen(Rect2i(at, DisplayServer.screen_get_size(pet.screen)) if full else Rect2i(at + Vector2i(along, 200), Vector2i(900, 600)), full)
