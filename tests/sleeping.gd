extends "res://tests/case.gd"
## The whole bedtime routine, and being woken from it.

const CASES := ["bed", "woken", "woken_early", "stroked_awake", "told_awake"]


func run() -> void:
	keep_calm()
	stand()
	match case:
		"bed":
			pet._start("potter")
			check(await until_clip("circle", 25.0), "circles on the spot")
			check(await until_clip("settle"), "settles down")
			check(await until_clip("coiled"), "sleeps")
			check(await until(func() -> bool: return pet._clip == "idle" or pet._clip == "walk", 45.0), "gets up by himself")
		"woken":
			sleep()
			await wait(2.0)
			click()
			check(await until_clip("idle", 6.0), "gets up")
		"woken_early":
			pet._start("potter")
			await until_clip("circle", 25.0)
			await wait(0.5)
			click()
			check(await until_clip("idle", 6.0), "stops circling")
			check("coiled" not in clips, "does not go to sleep")
		"stroked_awake", "told_awake":  # this once crashed the packaged program
			pet._menu.chaos = 2
			pet._menu.chatter = true
			for turn in 5:
				pet._chatter._spoke_at = -1e9
				pet._chatter._said_at = {}
				sleep()
				await wait(0.6)
				if case == "told_awake":
					pet._chatter.notice("back")
				click()
				stroking = true
				await wait(3.0)
				check(("pet" if case == "stroked_awake" else "talk") in states, "turn %d: enjoys it once he is up, or speaks" % turn)
				stroking = false
				await wait(1.2)
