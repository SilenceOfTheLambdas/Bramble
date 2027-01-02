extends "res://tests/case.gd"
## Remarks: when he makes them, and what stops him.

const CASES := ["left", "right", "walking", "clicked", "hotkey", "switched_off", "picked_up", "full", "told_pass", "told_fail",
	"moments", "gaps", "silent", "petted", "woken", "thrown", "treasure", "sent", "sent_asleep", "missed", "quip_gaps", "clock", "greets", "while_watching", "while_dancing", "while_held", "while_hoard", "asleep", "twice", "mutters", "counts", "own_lines", "pc", "yoink", "shaken_off", "got_away", "lines"]


func set_up() -> void:
	super()
	pet.menu.chatter = true
	pet.menu.talk = 2


func run() -> void:
	keep_calm()
	var chatter: Node = pet.chatter
	stand(900.0, 1 if case == "right" else -1)
	if case == "walking":
		walk(900.0)
	match case:
		"left", "right", "walking":
			chatter.notice("game")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "says something")
			check(await until(func() -> bool: return pet.bubble.mouth == 2, 3.0), "moves his mouth")
			check(await until(func() -> bool: return not pet.bubble.visible, 12.0), "and stops")
		"clicked", "hotkey", "switched_off", "picked_up":
			chatter.notice("back")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "says something")
			await wait(0.5)
			chatter._quipped_at = chatter._now  # so that no answer takes its place
			match case:
				"clicked": click()
				"hotkey": pet.leaving.toggle()
				"picked_up": pet.throwing._pick_up()
				"switched_off":
					pet.menu.chatter = false
					pet._on_menu_changed()
			await wait(0.4)
			check(not pet.bubble.visible, "is cut short")
		"full":
			chatter.fills = true
			chatter.middle = area().get_center()
			chatter.notice("back")
			await wait(2.0)
			check(not pet.bubble.visible, "keeps quiet over something full screen")
			chatter.fills = false
			check(await until(func() -> bool: return pet.bubble.visible, 3.0), "and speaks after it")
		"told_pass", "told_fail":  # a word left for him by tell.cmd
			var word := case.trim_prefix("told_")
			FileAccess.open(pet._events.folder.path_join("a.txt"), FileAccess.WRITE).store_string(word)
			check(await until(func() -> bool: return pet.bubble.visible, 8.0), "remarks on it")
			check(pet.hoard.pieces.size() == (1 if word == "pass" else 0), "a pass earns a coin")
			check(DirAccess.get_files_at(pet._events.folder).is_empty(), "the word is removed")
		"moments":
			_check_moments(chatter)
		"gaps":
			chatter.pending = "hop"
			for level: int in [1, 2, 3]:
				var gap: float = [1800.0, 600.0, 180.0][level - 1]
				chatter._spoke_at = chatter._now - gap + 5.0
				check(not chatter.is_due(level), "level %d: too soon" % level)
				chatter._spoke_at = chatter._now - gap - 5.0
				check(chatter.is_due(level), "level %d: due" % level)
			check(not chatter.is_due(0), "silent is never due")
			chatter.pending = ""
		"silent":
			pet.menu.talk = 0
			chatter.notice("game")
			await wait(3.0)
			check(not pet.bubble.visible, "says nothing")
		"petted":
			stroking = true
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "answers being stroked")
		"woken", "sent_asleep":
			sleep()
			await wait(0.6)
			if case == "woken":
				click()
			else:
				pet.leaving.toggle()
			check(await until(func() -> bool: return pet.bubble.visible, 2.0), "answers")
			if case == "sent_asleep":
				check(await until_state("away"), "leaves")
				await wait(0.2)
				check(not pet.bubble.visible, "no bubble left behind")
		"thrown":
			pet.throwing._pick_up()
			check(await until(func() -> bool: return pet.bubble.visible, 2.0), "protests")
			var first: Vector2i = pet.bubble.position
			spot = Vector2(area().position) + Vector2(500, 300)
			await wait(0.5)
			check(pet.bubble.position != first, "the bubble goes with him")
			check(pet.chatter.quip("bumped", 2) != "", "a bump is not kept waiting")
		"treasure":
			fill_pile(3)
			await wait(1.5)
			poke_pile()
			check(await until(func() -> bool: return pet.bubble.visible, 2.0), "objects")
		"sent":
			pet.leaving.toggle()
			check(await until(func() -> bool: return pet.bubble.visible, 2.0), "has a parting word")
			check(await until_state("away"), "leaves")
			await wait(13.0)
			pet.leaving.toggle()
			check(await until(func() -> bool: return pet.bubble.visible, 10.0), "says hello on return")
			check(is_on_screen(), "once he is in sight")
		"missed":
			pet.pouncing.rest = 1e9
			pet.talking.quip("missed")
			check(await until(func() -> bool: return pet.bubble.visible, 2.0), "excuses himself")
		"quip_gaps":
			check(chatter.quip("petted", 0) == "", "silent says nothing")
			check(chatter.quip("petted", 2) != "", "answers")
			check(chatter.quip("grabbed", 2) == "", "not straight after")
			chatter._now += 46.0
			check(chatter.quip("petted", 2) == "", "the same one waits longer")
			check(chatter.quip("grabbed", 2) != "", "another one may")
		"clock":
			# [month, day, weekday, hour, what should be noticed]
			for when: Array in [[3, 10, 3, 14, "mutter"], [3, 10, 3, 8, "morning"], [3, 10, 3, 12, "lunch"], [3, 12, 5, 16, "friday"],
					[3, 13, 6, 11, "weekend"], [12, 25, 4, 15, "christmas"], [1, 1, 5, 8, "newyear"]]:
				chatter._said_at = {}
				chatter.pending = ""
				chatter._today = func() -> Dictionary: return {"month": when[0], "day": when[1], "weekday": when[2], "hour": when[3]}
				chatter._check_the_clock()
				check(chatter.pending == when[4], "%s: noticed '%s'" % [when, chatter.pending])
			chatter._said_at = {"newyear": chatter._now}
			chatter.pending = ""
			chatter._check_the_clock()
			check(chatter.pending == "morning", "a holiday already greeted leaves room for the morning")
			chatter.pending = ""
			chatter._idle = 600
			chatter._check_the_clock()
			check(chatter.pending == "", "not to an empty chair")
		"greets":
			pet.menu.chatter = false
			chatter._today = func() -> Dictionary: return {"month": 3, "day": 10, "weekday": 3, "hour": 8}
			chatter._look = 0.5
			check(await until(func() -> bool: return pet.bubble.visible, 8.0), "says good morning without watching what you do")
		"while_watching", "while_dancing":
			if case == "while_watching":
				pet.watching.on_video_seen(Rect2i(area().position + Vector2i(1300, 200), Vector2i(640, 360)), false)
				pet.start("watch")
				check(await until_state("view"), "sits down to watch")
			else:
				pet.dancing.on_music_heard(100, 0.5)
				pet.start("dance")
				await wait(3.0)
			var doing: String = pet.state
			chatter.pending = ""
			chatter.notice("commit")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "says so at once")
			check(pet.state == doing, "and carries on: %s, was %s" % [pet.state, doing])
		"while_held":
			pet.throwing._pick_up()
			chatter._quipped_at = chatter._now
			await wait(0.2)
			pet.bubble.hush()
			chatter.notice("commit")
			await wait(1.5)
			check(not pet.bubble.visible and chatter.pending == "commit", "waits while he is held")
			pet.throwing.let_go()
			check(await until(func() -> bool: return pet.bubble.visible, 8.0), "and says it after")
		"while_hoard":
			fill_pile(3)
			await wait(1.5)
			chatter.notice("commit")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "says something")
			press_pile(true)
			chatter._quipped_at = chatter._now
			await wait(0.5)
			check(not pet.bubble.visible, "drops it when the treasure is taken hold of")
			press_pile(false)
		"asleep":
			sleep()
			await wait(0.6)
			chatter.notice("commit")
			check(await until(func() -> bool: return pet.bubble.visible, 3.0), "news is said in his sleep")
			check(pet.state == "sleep", "without waking")
		"twice":
			chatter.notice("commit")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "says one")
			check(await until(func() -> bool: return not pet.bubble.is_speaking(), 12.0), "finishes")
			chatter.notice("commit")
			check(await until(func() -> bool: return pet.bubble.visible, 6.0), "and another straight after")
		"mutters":
			chatter.pending = "mutter"
			chatter._now = 100.0
			check(not chatter.is_due(2), "not soon after starting")
			chatter._spoke_at = -1e9
			chatter._now = 1505.0
			check(chatter.is_due(2), "after a long quiet")
			check(not chatter.is_due(1), "later when quiet")
			check(not chatter.is_due(0), "never when silent")
		"counts":
			var seen: Array[String] = []
			for moment: String in ["fail", "fail", "fail", "pass", "pass", "commit", "commit", "commit", "commit", "commit"]:
				chatter.pending = ""
				chatter._said_at = {}
				chatter.notice(moment)
				seen.append(chatter.pending)
			check(seen == ["fail", "fail", "fails", "comeback", "pass", "commit", "commit", "commit", "commit", "commits"], str(seen))
			check("5" in chatter.take(), "says the number")
		"own_lines":
			var file := FileAccess.open(chatter.own_file, FileAccess.WRITE)
			file.store_string("# a note\n\nI smell biscuits.\nback: Welcome, boss.\nNote: remember the gold.\n" + "x".repeat(91) + "\n")
			file.close()
			var said := {}
			for i: int in chatter.LINES["back"].size() + 1:
				chatter.pending = "back"
				said[chatter.take()] = true
			check("Welcome, boss." in said, "uses a line for its moment")
			check(chatter._own["mutter"] == ["I smell biscuits.", "Note: remember the gold."], "plain lines are mutterings: %s" % [chatter._own["mutter"]])
		"pc":
			for what: String in ["low", "plugged", "busy", "disk"]:
				chatter.pending = ""
				pet.hotkey._hear_of_window(PackedStringArray(["pc", what]))
				check(chatter.pending == "pc_" + what, "hears of %s" % what)
		"yoink", "shaken_off", "got_away":
			pet.menu.chaos = 2
			spot = Vector2(area().position) + Vector2(800, 900)
			await process_frame
			chatter._quipped_at = chatter._now  # straight after another answer
			pet.start("steal")
			check(await until(func() -> bool: return _says("chase"), 2.0), "says it is coming")
			if case == "got_away":
				pet.stealing.time_left = 0.2
				check(await until(func() -> bool: return _says("aww"), 10.0), "sorry to have missed")
				return
			check(await until(func() -> bool: return pet.stealing.has_pointer, 14.0), "takes it")
			check(await until(func() -> bool: return _says("yoink"), 1.0), "crows about it")
			if case == "shaken_off":
				pointing = func() -> Vector2: return pet.fake + Vector2(30 if int(clock * 20) % 2 else -30, 0)
				check(await until(func() -> bool: return _says("aww"), 2.0), "sorry to lose it")
				pointing = Callable()
		"lines":
			for moment: String in chatter.LINES:
				var said := {}
				for i: int in chatter.LINES[moment].size():
					chatter.pending = moment
					said[chatter.take()] = true
				check(said.size() == chatter.LINES[moment].size(), "%s: every line is used before one comes again" % moment)


## Whether the bubble holds one of the lines for this moment.
func _says(moment: String) -> bool:
	return " ".join(pet.bubble._lines) in pet.chatter.LINES[moment]


func _check_moments(chatter: Node) -> void:
	var noticed := func(seconds: float, idle: int, program: int, game := false) -> String:
		chatter._now += seconds
		chatter.heard(idle, program, game, false, Vector2i.ZERO)
		var moment: String = chatter.pending
		chatter.pending = ""
		return moment
	noticed.call(1.0, 0, 5)
	check(noticed.call(1.0, 0, 7, true) == "game", "a game starts")
	noticed.call(1.0, 0, 5)
	check(noticed.call(1.0, 0, 7, true) == "", "the same game again is not news")
	noticed.call(1.0, 700, 5)
	check(noticed.call(1.0, 0, 5) == "back", "you come back")
	var breaks := 0
	for i in 1500:
		if noticed.call(5.0, 0, 5) == "break":
			breaks += 1
	check(breaks == 1, "one reminder in two hours, not %d" % breaks)
	var hopped := false
	for i in 12:
		hopped = noticed.call(1.0, 0, 20 + i % 3) == "hop" or hopped
	check(hopped, "hopping between windows")
	chatter._today = func() -> Dictionary: return {"month": 3, "day": 10, "weekday": 3, "hour": 2}
	check(noticed.call(1.0, 0, 5) == "late", "it is late")
